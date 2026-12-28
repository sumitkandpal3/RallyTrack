import { beforeAll, describe, expect, it } from 'vitest';
import { admin, as, campaign, member, type Session, submit, typeId, unique } from './support/world.ts';

let boss: Session;
beforeAll(async () => {
  boss = await admin();
});
const mandal = async () => (await as(boss).post('/mandals').send({ name: unique('New ') }).expect(201)).body.data.id;
const person = (mandalId: string, extra: object = {}) => ({
  name: 'Person', username: unique('person'), password: 'long enough', mandalId, ...extra,
});

describe('mandals and members', () => {
  it('keeps mandal names unique', async () => {
    await as(boss).post('/mandals').send({ name: 'Haldwani', nameHi: 'हल्द्वानी' }).expect(201);
    const res = await as(boss).post('/mandals').send({ name: 'Haldwani' }).expect(409);
    expect(res.body.error.code).toBe('MANDAL_EXISTS');
  });

  it('explains which account detail is already taken', async () => {
    const [one, two] = [await mandal(), await mandal()];
    const first = person(one, { mobile: '+91 91234 56789' });
    const created = await as(boss).post('/users').send(first).expect(201);
    expect(created.body.data.mobile).toBe('9123456789');
    const code = async (body: object) => (await as(boss).post('/users').send(body).expect(409)).body.error.code;
    expect(await code(person(two, { username: first.username }))).toBe('USERNAME_TAKEN');
    expect(await code(person(two, { mobile: '9123456789' }))).toBe('MOBILE_TAKEN');
  });

  it('puts no limit on the members of a mandal and counts the active ones', async () => {
    const name = unique('Crowded ');
    const { id } = (await as(boss).post('/mandals').send({ name }).expect(201)).body.data;
    const count = async () =>
      (await as(boss).get(`/mandals?search=${encodeURIComponent(name)}`).expect(200)).body.data[0].memberCount;
    expect(await count()).toBe(0);
    const people = [];
    for (let i = 0; i < 5; i++) people.push((await as(boss).post('/users').send(person(id)).expect(201)).body.data);
    expect(await count()).toBe(5);
    await as(boss).patch(`/users/${people[0].id}`).send({ isActive: false }).expect(200);
    expect(await count()).toBe(4);
    await as(boss).patch(`/users/${people[0].id}`).send({ isActive: true }).expect(200);
    expect(await count()).toBe(5);
  });

  it('cannot be used to create an administrator', async () => {
    const res = await as(boss).post('/users').send(person(await mandal(), { role: 'ADMIN' })).expect(201);
    const login = await as(null).post('/auth/login').send({ identifier: res.body.data.username, password: 'long enough' });
    expect(login.body.data.user.role).toBe('MANDAL_PRESIDENT');
  });

  it('stops submissions from a deactivated mandal', async () => {
    const p = await member();
    const id = await campaign([p]);
    await as(boss).patch(`/mandals/${p.mandalId}`).send({ isActive: false }).expect(200);
    const res = await submit(p, id, 'UK04MA0001', { imageId: '00000000-0000-4000-8000-000000000000' });
    expect(res.body.error.code).toBe('CAMPAIGN_NOT_OPEN');
  });
});

describe('campaigns', () => {
  it('creates, assigns, edits and clears fields', async () => {
    const [one, two] = [await mandal(), await mandal()];
    const body = { name: 'Rally', date: '2027-02-10', venue: 'Ground', description: 'Text', mandalIds: [one, one] };
    const { data } = (await as(boss).post('/campaigns').send(body).expect(201)).body;
    expect(data).toMatchObject({ date: '2027-02-10', status: 'UPCOMING', mandalCount: 1 });
    const res = await as(boss).patch(`/campaigns/${data.id}`).send({ mandalIds: [two], description: '' }).expect(200);
    expect(res.body.data).toMatchObject({ description: null, name: 'Rally', mandals: [{ id: two }] });
    await as(boss).post('/campaigns').send({ ...body, date: '2027-02-30' }).expect(422);
  });
});

describe('vehicle types', () => {
  it('starts with the nine standard types', async () => {
    const { body } = await as(boss).get('/vehicle-types').expect(200);
    expect(body.data).toHaveLength(9);
    expect(body.data[0]).toMatchObject({ code: 'BOLERO', expectedOccupancy: 6 });
  });

  it('hides a deactivated type from members and refuses it in new entries', async () => {
    const p = await member();
    const id = await campaign([p]);
    const type = await typeId('INNOVA');
    await as(boss).patch(`/vehicle-types/${type}`).send({ isActive: false }).expect(200);
    const { body } = await as(p).get('/vehicle-types').expect(200);
    expect(body.data.some((t: { id: string }) => t.id === type)).toBe(false);
    const res = await submit(p, id, 'UK04MB0001', { type: 'INNOVA' });
    expect(res.body.error.code).toBe('VEHICLE_TYPE_NOT_AVAILABLE');
  });
});

describe('the API as a whole', () => {
  it('answers malformed requests in the standard error format', async () => {
    const bad = await as(null).post('/auth/login').set('Content-Type', 'application/json').send('{oops');
    expect(bad.status).toBe(400);
    expect(bad.body.error).toMatchObject({ code: 'BAD_REQUEST', requestId: expect.any(String) });
    expect((await as(null).get('/nothing-here')).body.error.code).toBe('NOT_FOUND');
    await as(boss).get('/submissions/not-a-uuid').expect(422);
    await as(boss).get("/submissions?search=' OR 1=1 --").expect(200);
  });
});
