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

API_PORT="${GEONEXIS_API_PORT:-8000}"
API_HOST="${GEONEXIS_API_HOST:-127.0.0.1}"
WEB_PORT="${GEONEXIS_WEB_PORT:-3000}"

detect_lan_ips() {
  local ips=()
  local ip=""
  for iface in en0 en1 en2 bridge0; do
    ip="$(ipconfig getifaddr "${iface}" 2>/dev/null || true)"
    if [[ -n "${ip}" && "${ip}" != 127.* ]]; then
      local seen=0
      for existing in "${ips[@]:-}"; do
        [[ "${existing}" == "${ip}" ]] && seen=1 && break
      done
      [[ "${seen}" -eq 0 ]] && ips+=("${ip}")
    fi
  done
  if [[ ${#ips[@]} -eq 0 ]]; then
    ips+=("127.0.0.1")
  fi
  printf '%s\n' "${ips[@]}"
}

DETECTED_IPS=()
while IFS= read -r ip; do
  [[ -n "${ip}" ]] && DETECTED_IPS+=("${ip}")
done < <(detect_lan_ips)
LAN_HOST="${GEONEXIS_API_HOST_LAN:-}"

if [[ -z "${LAN_HOST}" || "${LAN_HOST}" == "192.168.1.9" ]]; then
  LAN_HOST="${DETECTED_IPS[0]}"
fi

# Refresh primary LAN IP when Mac moved networks (e.g. Wi‑Fi ↔ hotspot).
if [[ " ${DETECTED_IPS[*]} " != *" ${LAN_HOST} "* ]]; then
  LAN_HOST="${DETECTED_IPS[0]}"
  if grep -q '^GEONEXIS_API_HOST_LAN=' "${ENV_FILE}"; then
    sed -i '' "s/^GEONEXIS_API_HOST_LAN=.*/GEONEXIS_API_HOST_LAN=${LAN_HOST}/" "${ENV_FILE}"
  else
    echo "GEONEXIS_API_HOST_LAN=${LAN_HOST}" >> "${ENV_FILE}"
  fi
  echo "Updated GEONEXIS_API_HOST_LAN → ${LAN_HOST}"
fi

FALLBACK_SWIFT=""
for ip in "${DETECTED_IPS[@]}"; do
  FALLBACK_SWIFT="${FALLBACK_SWIFT}
        \"${ip}\","
done

perl -0pi -e 's/static let lanHost = \"[^\"]*\"/static let lanHost = \"'"${LAN_HOST}"'\"/' \
  "${ROOT}/ios/Networking/APIEndpoints.swift"

perl -0pi -e 's/static let fallbackHosts = \\[[\\s\\S]*?\\]/static let fallbackHosts = ['"${FALLBACK_SWIFT}"'
    ]/s' \
  "${ROOT}/ios/Networking/APIEndpoints.swift"

cat > "${ROOT}/web/.env.local" <<EOF
GEONEXIS_API_HOST=${API_HOST}
GEONEXIS_API_PORT=${API_PORT}
GEONEXIS_WEB_PORT=${WEB_PORT}
VITE_API_PROXY_TARGET=http://${API_HOST}:${API_PORT}
EOF

echo "Synced API config:"
echo "  Detected IPs: ${DETECTED_IPS[*]}"
echo "  iOS device  → http://${LAN_HOST}:${API_PORT}"
echo "  iOS sim     → http://127.0.0.1:${API_PORT}"
echo "  Web dev     → http://localhost:${WEB_PORT} (proxies /api → http://${API_HOST}:${API_PORT})"
echo ""
echo "Update backend/.env manually if needed:"
echo "  TRUSTED_HOSTS=localhost,127.0.0.1,$(IFS=,; echo "${DETECTED_IPS[*]}")"
echo "  CORS_ORIGINS=[\"http://localhost:${WEB_PORT}\",\"http://127.0.0.1:${WEB_PORT}\",\"http://${LAN_HOST}:${WEB_PORT}\"]"
