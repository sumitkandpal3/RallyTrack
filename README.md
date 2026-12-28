# RallyTrack

Campaign vehicle records: mandal members photograph and register vehicles. There is no
approval step. Everything is stored on your own server.

| Folder | Contents |
|---|---|
| [mobile/](mobile/) | Flutter app for Android and iOS, in Hindi and English |
| [backend/](backend/) | REST API: Node.js, Express, TypeScript, Prisma, PostgreSQL |
| [infrastructure/](infrastructure/) | Nginx, deployment, backup and restore |
| [docker-compose.yml](docker-compose.yml) | Production |
| [docker-compose.dev.yml](docker-compose.dev.yml) | Development databases |

Guides: [deployment and backups](infrastructure/DEPLOYMENT.md) · [app builds](mobile/README.md)

## Rules worth knowing

**Home page.** For the campaign named at the top. Administrators see the number of registered
vehicles, the mandals with a pie chart of their vehicles, and the members with one bar each. A
vehicle stays with the mandal it was registered for, even if its member moves to another one.
Members see only how many vehicles they registered themselves; the server sends them nothing
about anyone else.

**Duplicates.** A vehicle can be registered once per campaign, across all mandals. A second
attempt is refused with a message. Spaces, hyphens and leading zeros do not matter: `UK4AB12`
equals `UK04 AB 0012`. A database lock and a unique index make this hold even when mandals
submit at the same moment. Other campaigns are independent.

**Corrections.** Members can correct their own entries while the campaign is active.
Administrators can correct a number or vehicle type, or remove an entry. A removed entry is
hidden, no longer counts, and frees its number; its record stays in the database (status
`REJECTED`) until the campaign is deleted. Every change is kept in a history.

**Notes for the administrator.** An entry shows a note when its photograph file was used
twice, its number format is unusual, or it has more than twice the expected passengers. It is
registered either way.

**Number plates.** The app reads the vehicle number from the photograph on the phone itself,
without a connection, and fills it in. The member checks it and can correct it; the number
as submitted is the one checked for duplicates. If nothing can be read, it is typed as before.

**Where and when a photograph was taken.** The app reads the phone's position once, right
after a photograph is taken. It never follows the phone or runs in the background. The
capture time comes from the phone, the submission time from the server, and they are stored
separately. Times are shown in India's time zone.

| Warning | When |
|---|---|
| No location | Permission refused, location off, or no signal |
| Simulated location | Android or iOS says an app or software supplied it |
| Unreliable location | Wider than 100 m, or read over 5 minutes from the capture |
| Time gap | Submitted over 30 minutes after the capture, or the phone's clock is ahead |

Warnings are only notes, and the last two are common with weak signal or when an entry is sent
later. *Vehicles → Check place or time* lists every entry with one of these warnings. The
limits are in [evidence.ts](backend/src/lib/evidence.ts). A phone's clock and position can
be falsified without the system noticing: they support a decision and prove nothing.

Only administrators and the person who took a photograph can see its location, and only by
opening the entry. Lists never contain coordinates.

**Members.** A mandal can have any number of members, each with their own account. The database
and API still call this role `MANDAL_PRESIDENT`, its first name. New mandals and members can also
be added from the campaign form, which then assigns the mandal to that campaign when it is saved.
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
detection exist only in the migration files, and must never be dropped.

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
