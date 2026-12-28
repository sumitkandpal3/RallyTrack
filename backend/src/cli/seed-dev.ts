/** Fills an empty development database with sample data. Refuses to run in production. */
import { randomBytes, randomUUID } from 'node:crypto';
import sharp from 'sharp';
import { config } from '../config.ts';
import { db } from '../db.ts';
import type { SubmissionFlag, SubmissionStatus } from '../generated/prisma/enums.ts';
import { statusFor } from '../lib/evidence.ts';
import { hashPassword } from '../lib/password.ts';
import { processPhoto } from '../lib/photo.ts';
import { parseRegistration } from '../lib/registration.ts';
import { prepareStorage, saveImage } from '../lib/storage.ts';

if (config.NODE_ENV === 'production') throw new Error('Sample data is for development only.');
if (await db.user.count()) {
  console.error('The database already has users; nothing was changed.');
  process.exit(1);
}

const password = process.env.SEED_PASSWORD ?? randomBytes(6).toString('base64url');
const passwordHash = await hashPassword(password);
await prepareStorage();

const admin = await db.user.create({
  data: { name: 'Anita Verma', username: 'admin', passwordHash, role: 'ADMIN' },
});

const people = [];
for (const [name, nameHi, username, person] of [
  ['Haldwani', 'हल्द्वानी', 'haldwani', 'Ramesh Joshi'],
  ['Ramnagar', 'रामनगर', 'ramnagar', 'Sunita Bisht'],
  ['Kaladhungi', 'कालाढूंगी', 'kaladhungi', 'Mohan Pant'],
  ['Lalkuan', 'लालकुआँ', 'lalkuan', 'Kavita Arya'],
] as const) {
  const mandal = await db.mandal.create({ data: { name, nameHi } });
  people.push(
    await db.user.create({
      data: { name: person, username, passwordHash, role: 'MANDAL_PRESIDENT', mandalId: mandal.id },
    }),
  );
}

const day = (offset: number) => new Date(new Date(Date.now() + offset * 86_400_000).toISOString().slice(0, 10));
const mandals = { create: people.map((p) => ({ mandalId: p.mandalId as string })) };
const active = await db.campaign.create({
  data: { name: 'Jan Sabha Haldwani', date: day(7), venue: 'Ramlila Ground, Haldwani', status: 'ACTIVE', mandals },
});
await db.campaign.create({
  data: { name: 'Vikas Yatra', date: day(30), venue: 'Ramnagar Stadium', status: 'UPCOMING' },
});

const types = new Map((await db.vehicleType.findMany()).map((t) => [t.code, t]));

/** A plain drawing of a vehicle with a readable plate; no real vehicle or person. */
const drawing = (plate: string, colour: string) =>
  sharp(
    Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="1200">
      <rect width="1600" height="1200" fill="#cfd8e3"/><rect y="860" width="1600" height="340" fill="#7d8590"/>
      <path d="M430 420h740l110 230H320z" fill="${colour}"/><path d="M480 460h640l70 180H410z" fill="#1d2733"/>
      <rect x="260" y="640" width="1080" height="260" rx="40" fill="${colour}"/>
      <circle cx="350" cy="730" r="45" fill="#fff4c2"/><circle cx="1250" cy="730" r="45" fill="#fff4c2"/>
      <rect x="330" y="890" width="150" height="110" rx="20" fill="#111"/>
      <rect x="1120" y="890" width="150" height="110" rx="20" fill="#111"/>
      <rect x="540" y="770" width="520" height="110" rx="10" fill="#fff" stroke="#111" stroke-width="6"/>
      <text x="800" y="850" font-family="Arial" font-size="72" font-weight="700" text-anchor="middle">${plate}</text>
    </svg>`),
  )
    .jpeg()
    .toBuffer();

/** How the sample photograph was taken, when it was not an ordinary one. */
const unusual: Record<string, { flags: SubmissionFlag[]; minutesEarlier?: number; accuracyM?: number; noLocation?: true }> = {
  UK04EF9012: { flags: ['LOCATION_UNRELIABLE', 'CAPTURE_TIME_GAP'], minutesEarlier: 95, accuracyM: 1400 },
  UK04JK6677: { flags: ['LOCATION_MISSING'], noLocation: true },
};
const places = [
  { latitude: 29.2183, longitude: 79.513, address: 'Nainital Road, Haldwani, Uttarakhand 263139' },
  { latitude: 29.3949, longitude: 79.1265, address: 'Ranikhet Road, Ramnagar, Uttarakhand 244715' },
  { latitude: 29.2836, longitude: 79.3461, address: 'Kaladhungi, Uttarakhand 263140' },
  { latitude: 29.0696, longitude: 79.5195, address: 'Lalkuan, Uttarakhand 262402' },
];

const entries: [number, string, string, number | null, SubmissionStatus, SubmissionFlag[]][] = [
  [0, 'UK04AB1234', 'BOLERO', 7, 'APPROVED', []],
  [0, 'UK04CD5678', 'BOLERO', null, 'APPROVED', []],
  [0, 'UK04EF9012', 'SCORPIO', 6, 'PENDING', []],
  [0, 'UK04PA3344', 'BUS', 45, 'APPROVED', []],
  [1, 'UK19AB2211', 'INNOVA', null, 'APPROVED', []],
  [1, 'UK04AB1234', 'BOLERO', 7, 'FLAGGED', ['DUPLICATE_REGISTRATION']],
  [1, 'UK19TA7788', 'TEMPO_TRAVELLER', 14, 'PENDING', []],
  [2, 'UK04GH4455', 'BOLERO', null, 'REJECTED', []],
  [2, 'UK04JK6677', 'SCORPIO', 5, 'NEEDS_CORRECTION', []],
  [2, 'UK04LM8899', 'HATCHBACK_SEDAN', 4, 'APPROVED', []],
];
const colours = ['#f4f4f4', '#8a2f2f', '#2f4a8a', '#d9a441', '#4d6b57'];
const notes: Partial<Record<SubmissionStatus, string>> = {
  REJECTED: 'The photograph shows a different vehicle.',
  NEEDS_CORRECTION: 'The number plate is not readable. Take the photograph again.',
};

for (const [i, [person, number, typeCode, reportedPassengers, status, entryFlags]] of entries.entries()) {
  const odd = unusual[number];
  const flags = [...entryFlags, ...(odd?.flags ?? [])];
  const owner = people[person];
  const type = types.get(typeCode);
  const registration = parseRegistration(number);
  if (!owner?.mandalId || !type || !registration) throw new Error(`Bad sample entry ${number}`);

  const photo = await processPhoto(await drawing(number, colours[i % colours.length] ?? '#fff'));
  const imageId = randomUUID();
  await saveImage(active.id, imageId, photo);
  const createdAt = new Date(Date.now() - (entries.length - i) * 17 * 60_000);
  const first = statusFor(flags);
  const capturedAt = new Date(createdAt.getTime() - (odd?.minutesEarlier ?? 2) * 60_000);
  const place = places[person];
  const reviewed = status !== first;
  await db.vehicleSubmission.create({
    data: {
      campaignId: active.id,
      mandalId: owner.mandalId,
      submittedById: owner.id,
      vehicleTypeId: type.id,
      registrationNumber: registration.number,
      registrationKey: registration.key,
      reportedPassengers,
      expectedOccupancy: type.expectedOccupancy,
      status,
      flags,
      reviewNote: notes[status],
      version: reviewed ? 2 : 1,
      idempotencyKey: randomUUID(),
      requestHash: '0'.repeat(64),
      createdAt,
      images: {
        create: {
          id: imageId,
          campaignId: active.id,
          uploadedById: owner.id,
          mimeType: 'image/jpeg',
          sizeBytes: photo.full.length,
          width: photo.width,
          height: photo.height,
          sha256: photo.sha256,
          idempotencyKey: randomUUID(),
          createdAt,
          submittedAt: createdAt,
          capturedAt,
          ...(place && !odd?.noLocation
            ? {
                ...place,
                accuracyM: odd?.accuracyM ?? 6 + i,
                locatedAt: new Date(capturedAt.getTime() + 4000),
                isMocked: false,
              }
            : {}),
        },
      },
      auditLogs: {
        create: [
          { actorId: owner.id, action: 'SUBMITTED', toStatus: first, createdAt },
          ...(reviewed
            ? [
                {
                  actorId: admin.id,
                  action: status === 'NEEDS_CORRECTION' ? ('CORRECTION_REQUESTED' as const) : (status as 'APPROVED' | 'REJECTED'),
                  fromStatus: first,
                  toStatus: status,
                  note: notes[status],
                  createdAt: new Date(createdAt.getTime() + 5 * 60_000),
                },
              ]
            : []),
        ],
      },
    },
  });
}

console.log(`Sample data created. Password for every account: ${password}`);
console.log('Administrator: admin');
console.log(`Mandal presidents: ${people.map((p) => p.username).join(', ')}`);
await db.$disconnect();
