#!/usr/bin/env bash
# Shows what is already on this server, so RallyTrack can avoid it.
# Read-only: it changes nothing. Run before the first deployment.
set -uo pipefail
port="${1:-4180}"
domain="${2:-}"
section() { printf '\n== %s ==\n' "$1"; }

section 'System'
uname -srm; { . /etc/os-release && echo "$PRETTY_NAME"; } 2>/dev/null
df -h / | tail -1; free -h 2>/dev/null | sed -n 2p

section 'Listening ports'
sudo -n ss -tlnp 2>/dev/null || ss -tln

section 'Docker'
docker --version && docker compose version
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
docker volume ls --format '{{.Name}}' | sed 's/^/volume: /'

section 'Web server'
for s in nginx apache2 httpd caddy; do systemctl is-active --quiet "$s" 2>/dev/null && echo "running: $s"; done
sudo -n nginx -T 2>/dev/null | grep -E '^# configuration file|server_name|listen |proxy_pass' ||
  echo '(could not read the Nginx configuration without a sudo password)'

section 'Result'
problems=0
if ss -tln | awk '{print $4}' | grep -qE "[:.]$port$"; then
  echo "CONFLICT: port $port is in use. Choose another API_PORT."; problems=1
fi
if docker ps -a --format '{{.Label "com.docker.compose.project"}}' | grep -qx rallytrack; then
  echo 'NOTE: a "rallytrack" Compose project already exists here.'; problems=1
fi
if ss -tln | awk '{print $4}' | grep -qE '[:.](80|443)$'; then
  echo 'Ports 80/443 are taken: use the existing web server. Do NOT use --profile standalone.'
else
  echo 'Ports 80 and 443 are free: --profile standalone is possible.'
fi
if [[ -n "$domain" ]]; then
  echo "$domain resolves to: $(getent hosts "$domain" | awk '{print $1}' | paste -sd' ' -)"
  if sudo -n nginx -T 2>/dev/null | grep -qE "server_name[^;]*\b${domain//./\\.}\b"; then
    echo "CONFLICT: Nginx already serves $domain."; problems=1
  fi
fi
[[ $problems == 0 ]] && echo "No conflict found for port $port."
exit $problems
