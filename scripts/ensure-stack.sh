#!/usr/bin/env bash
# Bring up API + web for Mac browser and iPhone (hotspot/Wi‑Fi).
# Usage: ./scripts/ensure-stack.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ROOT}/config/api.env"
WEB_LOG="/tmp/geonexis-vite.log"
WEB_PID_FILE="/tmp/geonexis-vite.pid"

echo "==> Syncing API host/IP for iPhone + web..."
"${ROOT}/scripts/sync-api-config.sh"

# shellcheck disable=SC1090
source "${ENV_FILE}"
API_PORT="${GEONEXIS_API_PORT:-8000}"
WEB_PORT="${GEONEXIS_WEB_PORT:-3000}"
LAN_HOST="${GEONEXIS_API_HOST_LAN:-127.0.0.1}"

echo ""
echo "==> Ensuring backend on :${API_PORT}..."
"${ROOT}/scripts/restart-backend.sh"

echo ""
echo "==> Ensuring web on :${WEB_PORT}..."
if curl -sf --max-time 2 "http://127.0.0.1:${WEB_PORT}/" >/dev/null 2>&1; then
  echo "Web already running on :${WEB_PORT}"
else
  if command -v lsof >/dev/null 2>&1 && lsof -ti:"${WEB_PORT}" >/dev/null 2>&1; then
    lsof -ti:"${WEB_PORT}" | xargs kill -9 || true
    sleep 1
  fi
  cd "${ROOT}/web"
  if [[ ! -d node_modules ]]; then
    npm install
  fi
  export GEONEXIS_WEB_ROOT="${ROOT}/web"
  export GEONEXIS_WEB_PORT_ENV="${WEB_PORT}"
  export GEONEXIS_VITE_LOG="${WEB_LOG}"
  export GEONEXIS_VITE_PID="${WEB_PID_FILE}"
  python3 - <<'PY'
import os
import subprocess
from pathlib import Path

root = Path(os.environ["GEONEXIS_WEB_ROOT"])
port = os.environ["GEONEXIS_WEB_PORT_ENV"]
log = Path(os.environ["GEONEXIS_VITE_LOG"])
pid_file = Path(os.environ["GEONEXIS_VITE_PID"])

with log.open("ab", buffering=0) as log_fh:
    proc = subprocess.Popen(
        ["npm", "run", "dev", "--", "--host", "127.0.0.1", "--port", port],
        cwd=str(root),
        stdin=subprocess.DEVNULL,
        stdout=log_fh,
        stderr=subprocess.STDOUT,
        start_new_session=True,
        close_fds=True,
    )
pid_file.write_text(str(proc.pid) + "\n")
print(proc.pid)
PY
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    if curl -sf --max-time 2 "http://127.0.0.1:${WEB_PORT}/" >/dev/null 2>&1; then
      break
    fi
    sleep 1
  done
  if curl -sf --max-time 2 "http://127.0.0.1:${WEB_PORT}/" >/dev/null 2>&1; then
    echo "Web OK (pid $(tr -d '[:space:]' < "${WEB_PID_FILE}"))"
  else
    echo "Web failed to start. Log:"
    tail -40 "${WEB_LOG}" || true
    exit 1
  fi
fi

echo ""
echo "==> Checking Ollama (insights)..."
if curl -sf --max-time 2 http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
  echo "Ollama OK"
else
  if command -v ollama >/dev/null 2>&1; then
    echo "Starting Ollama..."
    (nohup ollama serve >/tmp/geonexis-ollama.log 2>&1 & disown) || true
    sleep 2
    if curl -sf --max-time 2 http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
      echo "Ollama OK"
    else
      echo "WARNING: Ollama not reachable — Insights may fail until you run: ollama serve"
    fi
  else
    echo "WARNING: ollama not installed — Insights may fail"
  fi
fi

echo ""
echo "==> Smoke checks..."
curl -sf --max-time 3 "http://127.0.0.1:${API_PORT}/health" >/dev/null
echo "  localhost API OK"

if curl -sf --max-time 3 "http://${LAN_HOST}:${API_PORT}/health" >/dev/null; then
  echo "  LAN API OK (${LAN_HOST})"
else
  echo "  WARNING: LAN ${LAN_HOST}:${API_PORT} not reachable from Mac"
fi

LOGIN_BODY='{"email":"admin@geonexis.local","password":"Admin@123"}'
if curl -sf --max-time 8 -X POST "http://127.0.0.1:${API_PORT}/api/v1/auth/login" \
  -H "Content-Type: application/json" -d "${LOGIN_BODY}" | grep -q access_token; then
  echo "  API login OK"
else
  echo "  ERROR: API login failed"
  exit 1
fi

if curl -sf --max-time 8 -X POST "http://127.0.0.1:${WEB_PORT}/api/v1/auth/login" \
  -H "Content-Type: application/json" -d "${LOGIN_BODY}" | grep -q access_token; then
  echo "  Web proxy login OK"
else
  echo "  ERROR: Web proxy login failed (Vite → backend)"
  exit 1
fi

echo ""
echo "Stack ready:"
echo "  Web:     http://localhost:${WEB_PORT}"
echo "  API:     http://127.0.0.1:${API_PORT}"
echo "  iPhone:  http://${LAN_HOST}:${API_PORT}  (rebuild iOS after IP sync)"
echo ""
echo "If iPhone still times out: same hotspot as Mac, Local Network ON, rebuild app."
echo "If services die later: run ./scripts/ensure-stack.sh again."
