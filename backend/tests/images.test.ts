import { randomUUID } from 'node:crypto';
import { existsSync, readdirSync, utimesSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';
import { beforeAll, describe, expect, it } from 'vitest';
import { db } from '../src/db.ts';
import { cleanUp } from '../src/jobs/cleanup.ts';
import { admin, as, campaign, capture, photo, president, type Session, submitted, upload, uploaded } from './support/world.ts';

let boss: Session;
let a: Session;
let b: Session;
let id: string;
const folder = (campaignId: string) => path.join(process.env.UPLOAD_DIR as string, 'campaigns', campaignId);

beforeAll(async () => {
  boss = await admin();
  a = await president();
  b = await president();
  id = await campaign([a, b]);
});

describe('uploading', () => {
  it('removes GPS and other metadata, applies rotation and limits the size', async () => {
    const original = await sharp(await photo(2600, 1200))
      .withExif({ IFD0: { Make: 'SecretPhone' }, IFD3: { GPSLatitudeRef: 'N', GPSLatitude: '29/1 13/1 0/1' } })
      .withMetadata({ orientation: 6 })
      .jpeg({ quality: 40 })
      .toBuffer();
    expect((await sharp(original).metadata()).exif).toBeDefined();
    const res = await upload(a, id, original).expect(201);
    const file = await as(boss).get(`/images/${res.body.data.id}`).expect(200);
    const meta = await sharp(file.body).metadata();
    expect(meta).toMatchObject({ format: 'jpeg', height: 2048 });
    expect(meta.exif).toBeUndefined();
    expect(meta.orientation).toBeUndefined();
    expect(file.body.includes('SecretPhone')).toBe(false);
  });

  it('refuses files that are not photographs, whatever they claim to be', async () => {
    const svg = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="900" height="900"/>');
    const truncated = (await photo()).subarray(0, 5000);
    for (const bad of [Buffer.from('<?php echo 1;'), svg, truncated, Buffer.alloc(0)]) {
      const res = await upload(a, id, bad);
      expect(res.status).toBe(415);
      expect(res.body.error.code).toBe('INVALID_IMAGE');
    }
    const asHtml = await as(a)
      .post(`/campaigns/${id}/images`)
      .set('Idempotency-Key', randomUUID())
      .field(capture())
      .attach('photo', await photo(), { filename: 'a.html', contentType: 'text/html' });
    expect(asHtml.status).toBe(415);
  });

  it('refuses photographs that are too small or too large', async () => {
    expect((await upload(a, id, await photo(400, 300))).body.error.code).toBe('IMAGE_TOO_SMALL');
    const res = await upload(a, id, Buffer.concat([await photo(), Buffer.alloc(2 * 1024 * 1024)]));
    expect(res.status).toBe(413);
  });

  it('ignores the client file name', async () => {
    const res = await as(a)
      .post(`/campaigns/${id}/images`)
      .set('Idempotency-Key', randomUUID())
      .field(capture())
      .attach('photo', await photo(), { filename: '../../../evil.jpg', contentType: 'image/jpeg' })
      .expect(201);
    expect(readdirSync(folder(id))).toContain(`${res.body.data.id}.jpg`);
  });

  it('stores one photograph when an upload is repeated at the same moment', async () => {
    const [data, key, own] = [await photo(), randomUUID(), await campaign([a])];
    const all = await Promise.all(Array.from({ length: 5 }, () => upload(a, own, data, key)));
    expect(new Set(all.map((r) => r.body.data.id)).size).toBe(1);
    expect(readdirSync(folder(own))).toHaveLength(2);
  });
});

describe('opening', () => {
  it('serves a photograph only to its owner and the administrator', async () => {
    const entry = await submitted(a, id, 'UK04IA0001');
    const url = `/images/${entry.photo.id}`;
    await as(null).get(url).expect(401);
    await as(b).get(url).expect(404);
    await as(a).get(url).expect(200);
    const res = await as(boss).get(`${url}?size=thumb`).expect(200);
    expect(res.headers['content-type']).toBe('image/jpeg');
    expect(res.headers['cache-control']).toContain('no-store');
    expect((await sharp(res.body).metadata()).width).toBeLessThanOrEqual(360);
  });

  it('has no public folder', async () => {
    const entry = await submitted(a, id, 'UK04IA0002');
    for (const url of [`/uploads/${entry.photo.id}.jpg`, `/images/..%2F..%2F${entry.photo.id}`]) {
      expect((await as(boss).get(url)).status).toBeGreaterThanOrEqual(400);
    }
  });
});

describe('cleaning up', () => {
  it('removes only old, unused files', async () => {
    const own = await campaign([a]);
    const used = await submitted(a, own, 'UK04IB0001');
    const [abandoned, recent] = [await uploaded(a, own), await uploaded(a, own)];
    const old = new Date(Date.now() - 48 * 3_600_000);
    await db.vehicleImage.updateMany({ where: { id: { in: [abandoned, used.photo.id] } }, data: { createdAt: old } });
    const stray = [`${randomUUID()}.jpg`, `${used.photo.id}.jpg.${randomUUID()}.part`];
    for (const name of stray) writeFileSync(path.join(folder(own), name), 'x');
    for (const name of [...stray, `${used.photo.id}.jpg`]) utimesSync(path.join(folder(own), name), old, old);

    expect(await cleanUp()).toMatchObject({ orphans: 1, strayFiles: 2 });
    expect(readdirSync(folder(own)).sort()).toEqual(
      [used.photo.id, recent].flatMap((i) => [`${i}.jpg`, `${i}.thumb.jpg`]).sort(),
    );
    await as(a).get(`/images/${used.photo.id}`).expect(200);
  });
});

describe('data retention', () => {
  it('deletes photographs or a whole campaign only once it is completed', async () => {
    const own = await campaign([a]);
    const entry = await submitted(a, own, 'UK04IC0001');
    const { name } = await db.campaign.findUniqueOrThrow({ where: { id: own } });
    const remove = (confirm: string) =>
      as(boss).delete(`/campaigns/${own}?confirmName=${encodeURIComponent(confirm)}`);
    await as(boss).delete(`/campaigns/${own}/photos`).expect(409);
    await remove(name).expect(409);

    await as(boss).patch(`/campaigns/${own}`).send({ status: 'COMPLETED' }).expect(200);
    await as(boss).delete(`/campaigns/${own}/photos`).expect(200);
    expect(existsSync(folder(own))).toBe(false);
    await as(boss).get(`/images/${entry.photo.id}`).expect(410);
    const kept = await as(boss).get(`/submissions/${entry.id}`).expect(200);
    expect(kept.body.data.photo.available).toBe(false);

    await remove('something else').expect(422);
    await remove(name).expect(200);
    await as(boss).get(`/submissions/${entry.id}`).expect(404);
  });
});
