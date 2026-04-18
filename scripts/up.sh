#!/bin/sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CONFIG_FILE="${AGENT_GATEWAY_TUNNELS_FILE:-$ROOT_DIR/tunnels.conf}"
SOCKET_DIR="${AGENT_GATEWAY_TUNNEL_SOCKET_DIR:-/tmp/agent-gateway-tunnels}"

mkdir -p "$SOCKET_DIR"

start_tunnel() {
  service_name=$1
  ssh_target=$2
  local_port=$3
  remote_host=$4
  remote_port=$5
  socket_path="$SOCKET_DIR/$service_name.sock"

  if ssh -S "$socket_path" -O check "$ssh_target" >/dev/null 2>&1; then
    echo "Tunnel already running for $service_name"
    return
  fi

  echo "Starting tunnel for $service_name on localhost:$local_port"
  ssh \
    -fN \
    -M \
    -S "$socket_path" \
    -o ExitOnForwardFailure=yes \
    -L "$local_port:$remote_host:$remote_port" \
    "$ssh_target"
}

start_tunnels() {
  if [ ! -f "$CONFIG_FILE" ]; then
    return
  fi
  while IFS=' ' read -r service_name ssh_target local_port remote_host remote_port; do
    case "${service_name:-}" in
      "" | \#*)
        continue
        ;;
    esac

    if [ -z "${ssh_target:-}" ] || [ -z "${local_port:-}" ] || [ -z "${remote_host:-}" ] || [ -z "${remote_port:-}" ]; then
      echo "Invalid tunnel config line for service '$service_name'" >&2
      exit 1
    fi

    start_tunnel "$service_name" "$ssh_target" "$local_port" "$remote_host" "$remote_port"
  done < "$CONFIG_FILE"
}

start_tunnels

echo "Starting Kong gateway"
docker compose up -d
