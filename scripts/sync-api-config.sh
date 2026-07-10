#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ROOT}/config/api.env"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "Missing ${ENV_FILE}. Copy config/api.env.example first."
  exit 1
fi

# shellcheck disable=SC1090
source "${ENV_FILE}"

LAN_HOST="${GEONEXIS_API_HOST_LAN:?GEONEXIS_API_HOST_LAN missing}"
API_PORT="${GEONEXIS_API_PORT:-8000}"
API_HOST="${GEONEXIS_API_HOST:-127.0.0.1}"
WEB_PORT="${GEONEXIS_WEB_PORT:-3000}"

# iOS physical device host
perl -0pi -e "s/static let lanHost = \"[^\"]*\"/static let lanHost = \"${LAN_HOST}\"/" \
  "${ROOT}/ios/Networking/APIEndpoints.swift"

# Web local env (optional override; dev uses Vite proxy by default)
cat > "${ROOT}/web/.env.local" <<EOF
GEONEXIS_API_HOST=${API_HOST}
GEONEXIS_API_PORT=${API_PORT}
GEONEXIS_WEB_PORT=${WEB_PORT}
VITE_API_PROXY_TARGET=http://${API_HOST}:${API_PORT}
EOF

# LAN fallbacks when Bonjour is slow or blocked. Updated by scripts/sync-api-config.sh.
perl -0pi -e 's/static let fallbackHosts = \\[[^\\]]*\\]/static let fallbackHosts = [\n        \"'"${LAN_HOST}"'\",\n    ]/' \
  "${ROOT}/ios/Networking/APIEndpoints.swift" 2>/dev/null || true

# Keep fallbackHosts in sync even if array format changes
if ! grep -q "\"${LAN_HOST}\"" "${ROOT}/ios/Networking/APIEndpoints.swift"; then
  perl -0pi -e 's/(static let fallbackHosts = \\[)/$1\n        \"'"${LAN_HOST}"'\",/' \
    "${ROOT}/ios/Networking/APIEndpoints.swift"
fi

echo "Synced API config:"
echo "  iOS device  → http://${LAN_HOST}:${API_PORT}"
echo "  iOS sim     → http://127.0.0.1:${API_PORT}"
echo "  Web dev     → http://localhost:${WEB_PORT} (proxies /api → http://${API_HOST}:${API_PORT})"
echo ""
echo "Update backend/.env manually if needed:"
echo "  TRUSTED_HOSTS=localhost,127.0.0.1,${LAN_HOST}"
echo "  CORS_ORIGINS=[\"http://localhost:${WEB_PORT}\",\"http://127.0.0.1:${WEB_PORT}\",\"http://${LAN_HOST}:${WEB_PORT}\"]"
