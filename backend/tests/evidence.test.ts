import { randomUUID } from 'node:crypto';
import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import {
  admin,
  ago,
  as,
  campaign,
  capture,
  decide,
  NO_LOCATION,
  photo,
  president,
  type Session,
  submitted,
  upload,
  uploaded,
} from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
let id: string;

beforeAll(async () => {
  boss = await admin();
  a = await president();
  b = await president();
  id = await campaign([a, b]);
});

let plate = 1000;
const entry = async (changes: Record<string, string | undefined> = {}) =>
  submitted(a, id, `UK04E${++plate}`, { imageId: await uploaded(a, id, changes) });

describe('recording where and when', () => {
  it('keeps the phone details apart from the server time', async () => {
    const before = Date.now();
    const [capturedAt, locatedAt] = [ago(12), ago(11)];
    const { id: entryId, status, flags } = await entry({ capturedAt, locatedAt, address: 'Nainital Road, Haldwani' });
    expect({ status, flags }).toEqual({ status: 'PENDING', flags: [] });

    const { photo: seen } = (await as(boss).get(`/submissions/${entryId}`).expect(200)).body.data;
    expect(seen).toMatchObject({
      capturedAt,
      location: {
        latitude: 29.2183,
        longitude: 79.513,
        accuracyM: 8.5,
        locatedAt,
        mocked: false,
        address: 'Nainital Road, Haldwani',
      },
    });
    const submittedAt = new Date(seen.submittedAt).getTime();
    expect(submittedAt).toBeGreaterThanOrEqual(before);
    expect(submittedAt).toBeLessThanOrEqual(Date.now());
  });

  it('understands a time sent with an offset', async () => {
    const taken = new Date(Date.now() - 5 * 60_000);
    const ist = `${new Date(taken.getTime() + 330 * 60_000).toISOString().slice(0, -1)}+05:30`;
    const { photo: seen } = await entry({ capturedAt: ist, locatedAt: ist });
    expect(seen).toMatchObject({ capturedAt: taken.toISOString() });
  });

  it('refuses incomplete or impossible details', async () => {
    const data = await photo();
    for (const bad of [
      { capturedAt: undefined },
      { capturedAt: 'yesterday' },
      { latitude: undefined },
      { latitude: '' },
      { latitude: '91' },
      { longitude: '-180.5' },
      { accuracy: '-1' },
      { accuracy: 'NaN' },
      { mocked: 'maybe' },
      { ...NO_LOCATION, address: 'Somewhere' },
    ]) {
      const res = await upload(a, id, data, randomUUID(), capture(bad));
      expect(res.status, JSON.stringify(bad)).toBe(422);
    }
  });

  it('takes the submission time from its own clock, whatever the phone sends', async () => {
    const sent = await upload(a, id, await photo(), randomUUID(), capture({ submittedAt: ago(9999) })).expect(201);
    const { photo: seen } = await submitted(a, id, `UK04E${++plate}`, { imageId: sent.body.data.id });
    expect(Date.now() - new Date((seen as unknown as { submittedAt: string }).submittedAt).getTime()).toBeLessThan(60_000);
  });
});

describe('warnings', () => {
  it.each([
    ['no location', NO_LOCATION, 'FLAGGED', ['LOCATION_MISSING']],
    ['a location supplied by an app', { mocked: 'true' }, 'FLAGGED', ['MOCK_LOCATION']],
    ['poor accuracy', { accuracy: '100.5' }, 'PENDING', ['LOCATION_UNRELIABLE']],
    ['unknown accuracy', { accuracy: '0' }, 'PENDING', ['LOCATION_UNRELIABLE']],
    ['accuracy at the limit', { accuracy: '100' }, 'PENDING', []],
    ['an old reading', { locatedAt: ago(10) }, 'PENDING', ['LOCATION_UNRELIABLE']],
    ['late submission', { capturedAt: ago(45), locatedAt: ago(45) }, 'PENDING', ['CAPTURE_TIME_GAP']],
    ['a clock set ahead', { capturedAt: ago(-10), locatedAt: ago(-10) }, 'PENDING', ['CAPTURE_TIME_GAP']],
  ])('marks %s', async (_name, changes, status, flags) => {
    expect(await entry(changes)).toMatchObject({ status, flags });
  });

  it('lets the administrator approve an entry in spite of a warning', async () => {
    expect((await decide(boss, await entry(NO_LOCATION), 'approve')).status).toBe(200);
  });

  it('keeps the warnings of the photograph when only the text is corrected', async () => {
    const late = await entry({ capturedAt: ago(45), locatedAt: ago(45), mocked: 'true' });
    const res = await as(a).patch(`/submissions/${late.id}`).send({ version: late.version, remarks: 'Checked' });
    expect(res.body.data).toMatchObject({ status: 'FLAGGED', flags: ['MOCK_LOCATION', 'CAPTURE_TIME_GAP'] });
  });

  it('does not add a time gap because a correction comes later', async () => {
    const good = await entry();
    const [captured, stored] = [new Date(Date.now() - 86_400_000), new Date(Date.now() - 86_340_000)];
    await db.vehicleImage.update({
      where: { id: good.photo.id },
      data: { capturedAt: captured, locatedAt: captured, submittedAt: stored },
    });
    const res = await as(a).patch(`/submissions/${good.id}`).send({ version: good.version, remarks: 'Next day' });
    expect(res.body.data).toMatchObject({ status: 'PENDING', flags: [] });
  });

  it('judges a retaken photograph on its own details', async () => {
    const bad = await entry(NO_LOCATION);
    const imageId = await uploaded(a, id, { latitude: '29.3000' });
    const res = await as(a).patch(`/submissions/${bad.id}`).send({ version: bad.version, imageId }).expect(200);
    expect(res.body.data).toMatchObject({ status: 'PENDING', flags: [], photo: { id: imageId } });
    expect(res.body.data.photo.location.latitude).toBe(29.3);
  });

  it('leaves photographs from before this was recorded alone', async () => {
    const old = await entry();
    await db.vehicleImage.update({
      where: { id: old.photo.id },
      data: { capturedAt: null, latitude: null, longitude: null, accuracyM: null, locatedAt: null, isMocked: null },
    });
    const res = await as(a).patch(`/submissions/${old.id}`).send({ version: old.version, remarks: 'Old' }).expect(200);
    expect(res.body.data).toMatchObject({ flags: [], photo: { capturedAt: null, location: null } });
  });
});

describe('who can see it', () => {
  it('shows the location only to the administrator and the person who took the photograph', async () => {
    const { id: entryId } = await entry();
    await as(null).get(`/submissions/${entryId}`).expect(401);
    await as(b).get(`/submissions/${entryId}`).expect(404);
    expect((await as(a).get(`/submissions/${entryId}`).expect(200)).body.data.photo.location).not.toBeNull();
  });

  it('never puts coordinates in a list', async () => {
    await entry();
    const list = await as(boss).get(`/submissions?campaignId=${id}`).expect(200);
    expect(list.body.data.length).toBeGreaterThan(0);
    expect(list.text).not.toMatch(/latitude|longitude|capturedAt/);
  });

  it('lists only the entries with a photograph warning', async () => {
    const own = await campaign([a]);
    const imageId = await uploaded(a, own, { accuracy: '900' });
    await submitted(a, own, 'UK04EW0001', { imageId });
    await submitted(a, own, 'UK04EW0002');
    await submitted(a, own, 'UK04EW0003', { passengers: 140 });
    const res = await as(boss).get(`/submissions?campaignId=${own}&photoWarning=true`).expect(200);
    expect(res.body.data.map((s: { registrationNumber: string }) => s.registrationNumber)).toEqual(['UK04EW0001']);
    expect(res.body.meta.total).toBe(1);
  });
});
