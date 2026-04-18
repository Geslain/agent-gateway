#!/bin/sh
set -eu

lua /opt/agent-gateway/kong/render-template.lua \
  /opt/agent-gateway/kong/kong.yml.template \
  /tmp/kong.yml

exec /docker-entrypoint.sh "$@"
