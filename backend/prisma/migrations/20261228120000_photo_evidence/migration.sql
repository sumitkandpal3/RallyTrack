-- Where and when each vehicle photograph was taken, as reported by the phone,
-- next to the server's own record of when it was submitted.

-- AlterEnum
ALTER TYPE "SubmissionFlag" ADD VALUE 'LOCATION_MISSING';
ALTER TYPE "SubmissionFlag" ADD VALUE 'LOCATION_UNRELIABLE';
ALTER TYPE "SubmissionFlag" ADD VALUE 'MOCK_LOCATION';
ALTER TYPE "SubmissionFlag" ADD VALUE 'CAPTURE_TIME_GAP';

-- AlterTable
ALTER TABLE "vehicle_images"
  ADD COLUMN "captured_at" TIMESTAMPTZ(3),
  ADD COLUMN "submitted_at" TIMESTAMPTZ(3),
  ADD COLUMN "latitude" DOUBLE PRECISION,
  ADD COLUMN "longitude" DOUBLE PRECISION,
  ADD COLUMN "accuracy_m" DOUBLE PRECISION,
  ADD COLUMN "located_at" TIMESTAMPTZ(3),
  ADD COLUMN "is_mocked" BOOLEAN,
  ADD COLUMN "address" VARCHAR(300);

-- Photographs from before this change have no capture details to recover, but
-- the server did record when they arrived.
UPDATE "vehicle_images" SET "submitted_at" = "created_at" WHERE "submission_id" IS NOT NULL;

ALTER TABLE "vehicle_images"
  ADD CONSTRAINT "ck_image_location_complete" CHECK (
    num_nulls("latitude", "longitude", "accuracy_m", "located_at", "is_mocked") IN (0, 5)
    AND ("address" IS NULL OR "latitude" IS NOT NULL)
  ),
  ADD CONSTRAINT "ck_image_location_range" CHECK (
    "latitude" BETWEEN -90 AND 90 AND "longitude" BETWEEN -180 AND 180 AND "accuracy_m" >= 0
  ),
  ADD CONSTRAINT "ck_image_submitted_at" CHECK ("submission_id" IS NULL OR "submitted_at" IS NOT NULL);
