#!/bin/sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DEFAULT_CONFIG="$ROOT_DIR/tunnels.conf.example"
CONFIG_FILE="${AGENT_GATEWAY_TUNNELS_FILE:-$ROOT_DIR/tunnels.conf}"

if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
elif [ -f "$DEFAULT_CONFIG" ]; then
  # shellcheck disable=SC1090
  . "$DEFAULT_CONFIG"
fi

echo "Stopping Kong gateway"
docker compose down

if [ -n "${SSH_TUNNEL_TARGET:-}" ] && [ -n "${SSH_TUNNEL_CONTROL_SOCKET:-}" ]; then
  if ssh -S "$SSH_TUNNEL_CONTROL_SOCKET" -O check "$SSH_TUNNEL_TARGET" >/dev/null 2>&1; then
    echo "Stopping SSH tunnels"
    ssh -S "$SSH_TUNNEL_CONTROL_SOCKET" -O exit "$SSH_TUNNEL_TARGET" >/dev/null
  fi
fi
