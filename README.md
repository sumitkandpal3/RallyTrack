# RallyTrack

Campaign vehicle records: mandal presidents photograph and register vehicles, an
administrator verifies them. Everything is stored on your own server.

| Folder | Contents |
|---|---|
| [mobile/](mobile/) | Flutter app for Android and iOS, in Hindi and English |
| [backend/](backend/) | REST API: Node.js, Express, TypeScript, Prisma, PostgreSQL |
| [infrastructure/](infrastructure/) | Nginx, deployment, backup and restore |
| [docker-compose.yml](docker-compose.yml) | Production |
| [docker-compose.dev.yml](docker-compose.dev.yml) | Development databases |

Guides: [deployment and backups](infrastructure/DEPLOYMENT.md) · [app builds](mobile/README.md)

## Rules worth knowing

**Duplicates.** A vehicle number is compared across all mandals of a campaign, on the
server. Spaces, hyphens and leading zeros do not matter: `UK4AB12` equals `UK04 AB 0012`.
The first entry stays *Pending*, later ones become *Flagged* and are kept for review.
A database lock and two unique indexes make this hold even when mandals submit at the same
moment. A rejected entry no longer blocks the number. Other campaigns are independent.

**What else flags an entry.** The same photograph file used twice in a campaign, an unusual
number format, or more than twice the expected passengers. A flag asks for attention; it
proves nothing by itself.

**Where and when a photograph was taken.** The app reads the phone's position once, right
after a photograph is taken. It never follows the phone or runs in the background. The
capture time comes from the phone, the submission time from the server, and they are stored
separately. Times are shown in India's time zone.

| Warning | When | Status of the entry |
|---|---|---|
| No location | Permission refused, location off, or no signal | Flagged |
| Simulated location | Android or iOS says an app or software supplied it | Flagged |
| Unreliable location | Wider than 100 m, or read over 5 minutes from the capture | Stays Pending |
| Time gap | Submitted over 30 minutes after the capture, or the phone's clock is ahead | Stays Pending |

The last two are common with weak signal or when an entry is sent later, so they are only
shown. *Vehicles → Check place or time* lists every entry with one of these warnings. The
limits are in [evidence.ts](backend/src/lib/evidence.ts). A phone's clock and position can
be falsified without the system noticing: they support a decision and prove nothing.

Only administrators and the person who took a photograph can see its location, and only by
opening the entry. Lists never contain coordinates.

**Statuses.** Pending, Flagged, Needs correction, Approved, Rejected. Every change is kept
in a history the administrator can read. Presidents can edit an entry until it is reviewed.

**Attendance** counts approved vehicles only, and keeps three figures apart:

| Figure | Meaning |
|---|---|
| Reported | Entered by mandal presidents |
| Estimated | The reported count, or the vehicle type's expected occupancy when there is none |
| Confirmed | Typed in by an administrator after the event; never calculated |

Photographs and duplicate checks help verification. They do not prove who attended.

**Changing a vehicle type's expected occupancy** updates campaigns that are not completed.
Completed campaigns keep their figures.

**One active president per mandal.** Deactivate the old account before creating a new one.
Administrator accounts exist only through the server's command line.

**Data retention.** Once a campaign is completed, its administrator page can delete the
photographs, or the whole campaign. Deleting only the photographs keeps each entry's
capture time and location; deleting the campaign removes them too.

## Development

Needs Node.js 22.12 or newer, Docker, and Flutter 3.44 or newer.

```sh
docker compose -f docker-compose.dev.yml up -d --wait

cd backend
npm ci
cp .env.example .env            # set JWT_ACCESS_SECRET: openssl rand -hex 32
npm run db:generate
node --env-file=.env node_modules/.bin/prisma migrate deploy
npm run seed:dev                # sample data; prints the logins and a random password
npm run dev                     # http://localhost:4000, docs at /api/v1/docs/

cd ../mobile
flutter pub get
flutter run --dart-define-from-file=config/dev.json
```

`config/dev.json` points at `10.0.2.2`, which is this computer as seen from the Android
emulator. For the iOS Simulator use `localhost`.

### Tests

```sh
cd backend && npm run typecheck && npm test     # uses the in-memory test-db service
cd mobile  && flutter analyze && flutter test
```

### Changing the database

Edit `backend/prisma/schema.prisma`, then create a migration with
`node --env-file=.env node_modules/.bin/prisma migrate dev --name <what-changed>`.
Read the generated SQL before committing it: the partial unique indexes behind duplicate
detection exist only in the first migration, and must never be dropped.

## API

All paths start with `/api/v1`. The full reference is generated from the code: Swagger at
`/api/v1/docs/` and OpenAPI at `/api/v1/openapi.json`, when `ENABLE_API_DOCS=true`.

```jsonc
{ "data": { } }                                                  // success
{ "data": [ ], "meta": { "total": 42, "page": 1, "pageSize": 20 } }  // lists
{ "error": { "code": "CAMPAIGN_NOT_OPEN", "message": "…", "requestId": "…" } }
```

Photograph uploads and vehicle submissions need an `Idempotency-Key` header (a UUID).
Repeating a request with the same key returns the first result instead of a second entry.

A photograph upload also needs `capturedAt`. `latitude`, `longitude`, `accuracy`, `locatedAt`
and `mocked` are sent together or not at all; `address` is optional. App versions from before
this was added cannot upload, so update the server and the app together.
