#!/usr/bin/env bash
# Builds and starts, or updates, RallyTrack. Touches only the "rallytrack" project.
# Arguments go to "docker compose", for example:  deploy.sh --profile standalone
source "$(dirname "$0")/common.sh"
[[ -f .env ]] || die "Create .env from .env.example first."

compose "$@" --profile tools build
compose up -d --wait db

# An update can change the database, so keep a copy from just before it.
if [[ -n "$(compose exec -T db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT to_regclass('"'users'"')"')" ]]; then
  infrastructure/scripts/backup-db.sh
fi

compose run --rm migrate
compose "$@" up -d --wait
echo "RallyTrack is running and healthy."
