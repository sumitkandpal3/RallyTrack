# Deployment and backups

Run every command from the project folder on the server. RallyTrack is its own Docker
Compose project with its own database, networks and volumes. It does not share anything
with other applications.

You need: Docker with Compose, a domain name pointing to the server, and about 1.5 GB of
free memory while building.

## 1. Look before you install

```sh
bash infrastructure/scripts/preflight.sh 4180 rallytrack-api.brokoders.com
```

This only reads. It lists ports, containers and web server sites, and reports conflicts.
If the port is taken, choose another for `API_PORT`.

## 2. Configure

```sh
cp .env.example .env && chmod 600 .env      # then fill it in
sudo install -d -m 700 -o "$USER" /etc/rallytrack
(umask 077; openssl rand -base64 48 > /etc/rallytrack/backup-passphrase)
```

**Save a copy of the backup passphrase away from this server.** Without it, backups cannot
be opened.

## 3. Start

```sh
bash infrastructure/scripts/deploy.sh
curl http://127.0.0.1:4180/health           # {"status":"ok"}
docker compose exec api node dist/cli/create-admin.js --username leader --name "Full Name"
```

The last command asks for the password. Running it again for the same username resets
that administrator's password.

## 4. HTTPS

**The server already runs Nginx** (usual): follow the steps at the top of
[existing-server.conf.example](nginx/existing-server.conf.example). It adds one site and
leaves the others alone. Always run `sudo nginx -t` before reloading.

With another web server (Apache, Caddy, Traefik), forward `/api/` and `/health` of your
domain to `127.0.0.1:4180`, allow 9 MB request bodies, and *replace* the
`X-Forwarded-For` header with the client address.

**Nothing uses ports 80 and 443**: use the bundled Nginx.

```sh
sudo apt install certbot
sudo certbot certonly --standalone -d rallytrack-api.brokoders.com
mkdir -p infrastructure/certs
sudo cp -L /etc/letsencrypt/live/rallytrack-api.brokoders.com/{fullchain,privkey}.pem infrastructure/certs/
# set API_DOMAIN in .env, then
bash infrastructure/scripts/deploy.sh --profile standalone
```

Certificates last 90 days, and the standalone method needs port 80 for a moment. Save this
as `/etc/letsencrypt/renewal-hooks/deploy/rallytrack` (executable), with your folder:

```sh
#!/bin/sh
cd /opt/rallytrack || exit 1
cp -L "$RENEWED_LINEAGE"/fullchain.pem "$RENEWED_LINEAGE"/privkey.pem infrastructure/certs/
```

and renew with hooks that pause Nginx:

```sh
sudo certbot renew \
  --pre-hook  'cd /opt/rallytrack && docker compose --profile standalone stop nginx' \
  --post-hook 'cd /opt/rallytrack && docker compose --profile standalone start nginx'
```

Certbot remembers the hooks for later automatic renewals.

## 5. Update

```sh
git pull        # or copy the new files over
bash infrastructure/scripts/deploy.sh       # add --profile standalone if you use it
```

It builds first, backs up the database, applies migrations, then replaces the API. Data
lives in the volumes `rallytrack_db-data` and `rallytrack_uploads`, which survive restarts,
rebuilds and updates. **Never run `docker compose down -v`: `-v` deletes them.**

## Backups

Schedule the nightly job with `crontab -e`:

```cron
30 2 * * * cd /opt/rallytrack && bash infrastructure/scripts/backup-all.sh >> backups/backup.log 2>&1
```

It writes encrypted copies of the database and photographs, sends them to `BACKUP_REMOTE`,
and removes local copies older than `BACKUP_KEEP_DAYS`. Set `BACKUP_REMOTE` to an rsync
target on **another machine**, with an SSH key; otherwise losing the server loses the
backups too. Old copies on that machine are not removed automatically. Every run copies all
photographs, so allow several times their total size.

### Restore

```sh
bash infrastructure/scripts/restore-db.sh     backups/db-….dump.enc
bash infrastructure/scripts/restore-images.sh backups/images-….tar.enc
```

Both check the file first and ask you to type `restore`. The database is replaced in a
single transaction, so a failed restore leaves the current data as it was.

**On a new server:** repeat steps 1 to 3 without creating an administrator, put the saved
passphrase in `/etc/rallytrack/backup-passphrase`, copy the backup files with their
`.sha256` files over, and restore both. Practise this once before the first campaign.

## Everyday commands

```sh
docker compose ps                    # state and health
docker compose logs -f --tail 100 api
docker compose exec db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

Logs rotate at 10 MB, five files per service. They contain no passwords, tokens or vehicle
numbers.
