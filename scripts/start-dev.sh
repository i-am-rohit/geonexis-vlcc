#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ROOT}/config/api.env"

if [[ ! -f "${ENV_FILE}" ]]; then
  cp "${ROOT}/config/api.env.example" "${ENV_FILE}"
fi

"${ROOT}/scripts/sync-api-config.sh"

# shellcheck disable=SC1090
source "${ENV_FILE}"

API_PORT="${GEONEXIS_API_PORT:-8000}"
WEB_PORT="${GEONEXIS_WEB_PORT:-3000}"

cleanup() {
  [[ -n "${BACKEND_PID:-}" ]] && kill "${BACKEND_PID}" 2>/dev/null || true
  [[ -n "${WEB_PID:-}" ]] && kill "${WEB_PID}" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

echo "Starting Geonexis backend on :${API_PORT}..."
cd "${ROOT}/backend"
source .venv/bin/activate
uvicorn app.main:app --reload --host 0.0.0.0 --port "${API_PORT}" &
BACKEND_PID=$!

echo "Starting Geonexis web on :${WEB_PORT}..."
cd "${ROOT}/web"
if [[ ! -d node_modules ]]; then
  npm install
fi
npm run dev -- --port "${WEB_PORT}" &
WEB_PID=$!

echo ""
echo "Geonexis dev stack running (one shared backend):"
echo "  API:  http://127.0.0.1:${API_PORT}/api/v1/health"
echo "  Web:  http://localhost:${WEB_PORT}"
echo "  iOS:  Simulator → http://127.0.0.1:${API_PORT}"
echo "        iPhone    → http://${GEONEXIS_API_HOST_LAN}:${API_PORT}"
echo ""
echo "Press Ctrl+C to stop."

wait
