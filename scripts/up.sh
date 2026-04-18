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

start_tunnels() {
  if [ -z "${SSH_TUNNEL_TARGET:-}" ] || [ -z "${SSH_TUNNEL_FORWARDS:-}" ]; then
    return
  fi

  if ssh -S "$SSH_TUNNEL_CONTROL_SOCKET" -O check "$SSH_TUNNEL_TARGET" >/dev/null 2>&1; then
    echo "SSH tunnels already running"
    return
  fi

  set -- -fN -M -S "$SSH_TUNNEL_CONTROL_SOCKET" -o ExitOnForwardFailure=yes
  for forward in $SSH_TUNNEL_FORWARDS; do
    set -- "$@" -L "$forward"
  done
  set -- "$@" "$SSH_TUNNEL_TARGET"

  echo "Starting SSH tunnels via $SSH_TUNNEL_TARGET"
  ssh "$@"
}

start_tunnels

echo "Starting Kong gateway"
docker compose up -d
