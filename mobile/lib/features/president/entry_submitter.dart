import '../../core/api_client.dart';
import '../../core/api_failure.dart';
import '../../data/draft_store.dart';
import '../../data/models.dart';

typedef Progress = void Function(double? uploaded);

/// Sends a vehicle in two steps: the photograph, then the short form. Each step
/// is remembered, so trying again continues where the last attempt stopped.
class EntrySubmitter {
  const EntrySubmitter(this._api, this._drafts);

  final ApiClient _api;
  final DraftStore _drafts;

  Future<Submission> create(Draft draft, Progress onProgress) async {
    Future<Submission> attempt() async {
      final imageId = await _upload(draft, onProgress);
      onProgress(null);
      final json = await _api.post('/submissions', {
        'campaignId': draft.campaignId,
        'imageId': imageId,
        'registrationNumber': draft.registration,
        'vehicleTypeId': draft.vehicleTypeId,
        'reportedPassengers': int.tryParse(draft.passengers),
        'remarks': draft.remarks,
      }, idempotencyKey: draft.submitKey);
      return Submission.fromJson(json as Json);
    }

    final submission = await _withFreshUpload(draft, attempt, () => _drafts.save(draft));
    await _drafts.clear();
    return submission;
  }

  /// Corrections send only a new photograph, if one was taken.
  Future<Submission> correct(Submission original, Draft draft, Progress onProgress) async {
    Future<Submission> attempt() async {
      final imageId = draft.photoFile == null ? null : await _upload(draft, onProgress, save: false);
      onProgress(null);
      final json = await _api.patch('/submissions/${original.id}', {
        'version': original.version,
        'registrationNumber': draft.registration,
        'vehicleTypeId': draft.vehicleTypeId,
        'reportedPassengers': int.tryParse(draft.passengers),
        'remarks': draft.remarks,
        'imageId': ?imageId,
      });
      return Submission.fromJson(json as Json);
    }

    final submission = await _withFreshUpload(draft, attempt, () async {});
    await _drafts.deletePhoto(draft.photoFile);
    return submission;
  }

  /// The server deletes uploads that stay unused for a day. A draft older than
  /// that still has its photograph on the phone, so send it once more.
  Future<Submission> _withFreshUpload(
    Draft draft,
    Future<Submission> Function() attempt,
    Future<void> Function() save,
  ) async {
    try {
      return await attempt();
    } on ApiFailure catch (e) {
      if (e.code != 'PHOTO_NOT_AVAILABLE') rethrow;
      draft.forgetUpload();
      await save();
      return attempt();
    }
  }

  Future<String> _upload(Draft draft, Progress onProgress, {bool save = true}) async {
    if (draft.imageId case final done?) return done;
    onProgress(0);
    final file = await _drafts.photo(draft.photoFile!);
    if (draft.capturedAt == null || !file.existsSync()) throw const ApiFailure('PHOTO_REQUIRED');
    final image = await _api.uploadPhoto(
      '/campaigns/${draft.campaignId}/images',
      file.path,
      idempotencyKey: draft.photoKey,
      fields: draft.captureFields,
      onProgress: (sent, total) => onProgress(total > 0 ? sent / total : 0),
    );
    draft.imageId = image['id'] as String;
    if (save) await _drafts.save(draft);
    return draft.imageId!;
  }
}
