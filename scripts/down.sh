#!/bin/sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CONFIG_FILE="${AGENT_GATEWAY_TUNNELS_FILE:-$ROOT_DIR/tunnels.conf}"
SOCKET_DIR="${AGENT_GATEWAY_TUNNEL_SOCKET_DIR:-/tmp/agent-gateway-tunnels}"

stop_tunnels() {
  if [ ! -f "$CONFIG_FILE" ]; then
    return
  fi

  while IFS=' ' read -r service_name ssh_target _local_port _remote_host _remote_port; do
    case "${service_name:-}" in
      "" | \#*)
        continue
        ;;
    esac

    socket_path="$SOCKET_DIR/$service_name.sock"
    if ssh -S "$socket_path" -O check "$ssh_target" >/dev/null 2>&1; then
      echo "Stopping tunnel for $service_name"
      ssh -S "$socket_path" -O exit "$ssh_target" >/dev/null
    fi
  done < "$CONFIG_FILE"
}

echo "Stopping Kong gateway"
docker compose down

stop_tunnels
