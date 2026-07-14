#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ROOT}/config/api.env"
LOG="/tmp/geonexis-uvicorn.log"
PID_FILE="/tmp/geonexis-uvicorn.pid"
cd "${ROOT}/backend"

# Stop anything on :8000
if command -v lsof >/dev/null 2>&1; then
  if lsof -ti:8000 >/dev/null 2>&1; then
    lsof -ti:8000 | xargs kill -9 || true
    sleep 1
  fi
fi
pkill -f "uvicorn app.main:app" 2>/dev/null || true
pkill -f "python -m uvicorn app.main:app" 2>/dev/null || true
sleep 1

# Launch in a new session so Cursor/agent shell exits don't kill the API.
export GEONEXIS_BACKEND_ROOT="${ROOT}/backend"
export GEONEXIS_UVICORN_LOG="${LOG}"
export GEONEXIS_UVICORN_PID="${PID_FILE}"
"${ROOT}/backend/.venv/bin/python" - <<'PY'
import os
import subprocess
from pathlib import Path

root = Path(os.environ["GEONEXIS_BACKEND_ROOT"])
venv_python = root / ".venv" / "bin" / "python"
log = Path(os.environ["GEONEXIS_UVICORN_LOG"])
pid_file = Path(os.environ["GEONEXIS_UVICORN_PID"])

env = os.environ.copy()
env["PATH"] = f"{root / '.venv' / 'bin'}:{env.get('PATH', '')}"

with log.open("ab", buffering=0) as log_fh:
    proc = subprocess.Popen(
        [str(venv_python), "-m", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"],
        cwd=str(root),
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=log_fh,
        stderr=subprocess.STDOUT,
        start_new_session=True,
        close_fds=True,
    )

pid_file.write_text(str(proc.pid) + "\n")
print(proc.pid)
PY

sleep 3

if ! curl -sf --max-time 3 http://127.0.0.1:8000/health >/tmp/geonexis-health.json; then
  echo "Backend failed to start. Log:"
  tail -40 "${LOG}" || true
  exit 1
fi

echo "Backend OK (pid $(tr -d '[:space:]' < "${PID_FILE}"))"
cat /tmp/geonexis-health.json
echo

LAN_IP=""
if [[ -f "${ENV_FILE}" ]]; then
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  LAN_IP="${GEONEXIS_API_HOST_LAN:-}"
fi
if [[ -z "${LAN_IP}" ]]; then
  for iface in en0 en1 en2 bridge0; do
    LAN_IP="$(ipconfig getifaddr "${iface}" 2>/dev/null || true)"
    if [[ -n "${LAN_IP}" && "${LAN_IP}" != 127.* ]]; then
      break
    fi
  done
fi

if [[ -n "${LAN_IP}" && "${LAN_IP}" != 127.* ]]; then
  if curl -sf --max-time 3 "http://${LAN_IP}:8000/health" >/dev/null; then
    echo "LAN reachable: http://${LAN_IP}:8000"
  else
    echo "WARNING: localhost OK but LAN ${LAN_IP}:8000 not reachable"
  fi
fi
