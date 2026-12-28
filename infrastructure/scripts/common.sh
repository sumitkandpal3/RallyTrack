# Sourced by the other scripts. Loads .env without executing it.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

die() { echo "Error: $*" >&2; exit 1; }

setting() { # setting NAME DEFAULT: the environment wins, then .env, then the default
  local value="${!1:-}"
  if [[ -z "$value" && -f .env ]]; then
    value="$(sed -n "s/^$1=//p" .env | tail -n 1)"
  fi
  printf '%s' "${value:-$2}"
}

compose() { docker compose "$@"; }

backup_settings() {
  BACKUP_DIR="$(setting BACKUP_DIR ./backups)"
  PASSPHRASE_FILE="$(setting BACKUP_PASSPHRASE_FILE '')"
  [[ -s "$PASSPHRASE_FILE" && -r "$PASSPHRASE_FILE" ]] ||
    die "BACKUP_PASSPHRASE_FILE must name a readable file with the backup passphrase."
}

encrypt() { openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -salt -pass "file:$PASSPHRASE_FILE"; }
decrypt() { openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -pass "file:$PASSPHRASE_FILE" -in "$1"; }

checksum() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }

verify_backup() {
  [[ -f "$1" ]] || die "No such file: $1"
  [[ -f "$1.sha256" ]] || die "Missing checksum file: $1.sha256"
  [[ "$(checksum < "$1" | cut -d' ' -f1)" == "$(cut -d' ' -f1 "$1.sha256")" ]] ||
    die "The checksum does not match: this backup is damaged."
}

confirm_restore() {
  echo "$1"
  read -r -p 'Type "restore" to continue: ' answer
  [[ "$answer" == restore ]] || die "Cancelled. Nothing was changed."
}
