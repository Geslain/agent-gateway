# Agent Gateway

`agent-gateway` is a local API gateway for AI agents. It lets agents call local URLs such as `http://localhost:8000/n8n/*` or `http://localhost:8000/nocodb/*` while Kong injects the real authentication headers before forwarding to the upstream API.

The goal is simple: agents should never need direct access to API keys in repository files or shell environments.

## Architecture

```text
Agent (Cursor / Claude Code / Codex CLI)
              |
              v
     http://localhost:8000/<service>/*
              |
              v
        Kong Gateway (local, DB-less)
              |
              v
         External upstream API
```

Examples:

- `/n8n/*` proxies to `${N8N_BASE_URL}` and injects `X-N8N-API-KEY`
- `/nocodb/*` proxies to `${NOCODB_BASE_URL}` and injects `xc-token`

## What This Solves

Instead of putting secrets directly in project `.env` files that agents can read, you keep the real credentials in the runtime environment used by Kong. The agent only sees local gateway URLs.

Request flow:

1. An agent sends a request to `http://localhost:8000/<service>/...`
2. Kong matches the route.
3. Kong strips the local prefix such as `/n8n` or `/nocodb`.
4. Kong forwards the request to the upstream API.
5. Kong injects the service-specific auth header internally.
6. The upstream response is returned unchanged.

## Project Structure

```text
agent-gateway/
  docker-compose.yml
  kong/
    kong.yml.template
    docker-entrypoint-wrapper.sh
    render-template.lua
  scripts/
    up.sh
    down.sh
  tunnels.conf.example
  README.md
  .env.example
```

## Supported Services

### n8n

- Local route: `http://localhost:8000/n8n/*`
- Upstream: `${N8N_BASE_URL}`
- Injected header: `X-N8N-API-KEY: ${N8N_API_KEY}`

Example:

```text
POST http://localhost:8000/n8n/workflows
-> POST ${N8N_BASE_URL}/workflows
```

### Cloudflare

- Local route: `http://localhost:8000/cloudflare/*`
- Upstream: `https://api.cloudflare.com/client/v4`
- Injected header: `Authorization: Bearer ${CLOUDFLARE_API_TOKEN}`

### authentik

- Local route: `http://localhost:8000/authentik/*`
- Upstream: `${AUTHENTIK_BASE_URL}`
- Injected header: `Authorization: Bearer ${AUTHENTIK_TOKEN}`

### NocoDB

- Local route: `http://localhost:8000/nocodb/*`
- Upstream: `${NOCODB_BASE_URL}`
- Injected header: `xc-token: ${NOCODB_API_TOKEN}`

### Groq

- Local route: `http://localhost:8000/groq/*`
- Upstream: `https://api.groq.com/openai/v1`
- Injected header: `Authorization: Bearer ${GROQ_API_KEY}`

## Setup

1. Copy the example environment file:

```bash
cp .env.example .env
```

2. Edit `.env` and set real values:

```dotenv
N8N_BASE_URL=http://localhost:5678/api/v1
N8N_API_KEY=your-real-n8n-key
NOCODB_BASE_URL=http://localhost:8081
NOCODB_API_TOKEN=your-real-nocodb-token
AUTHENTIK_BASE_URL=https://auth.imacoder.fr/api/v3
AUTHENTIK_TOKEN=your-real-authentik-token
CLOUDFLARE_API_TOKEN=your-real-cloudflare-token
GROQ_API_KEY=your-real-groq-key
```

3. Copy and adjust the local tunnel config if you need tunnels for cluster-internal APIs:

```bash
cp tunnels.conf.example tunnels.conf
```

4. Start tunnels and Kong together:

```bash
./scripts/up.sh
```

5. Check that Kong is running:

```bash
curl http://localhost:8001/status
```

## How To Start The Gateway

Run everything:

```bash
./scripts/up.sh
```

Stop everything:

```bash
./scripts/down.sh
```

View logs:

```bash
docker compose logs -f kong
```

Your local `tunnels.conf` defines one tunnel per service:

- `http://localhost:5678` -> `n8n`
- `http://localhost:8081` -> `NocoDB`

## How To Test The n8n Route

If your `N8N_BASE_URL` is set correctly and the API key is valid:

```bash
curl http://localhost:8000/n8n/workflows
```

What should happen:

- Kong receives `/n8n/workflows`
- Kong strips `/n8n`
- Kong forwards to `${N8N_BASE_URL}/workflows`
- Kong injects `X-N8N-API-KEY`
- The n8n response is returned to the caller

You can also test a POST request transparently:

```bash
curl -X POST http://localhost:8000/n8n/workflows \
  -H 'Content-Type: application/json' \
  -d '{"name":"example"}'
```

## How To Test The NocoDB Route

With the SSH tunnel running and a valid `NOCODB_API_TOKEN`:

```bash
curl http://localhost:8000/nocodb/api/v1/db/meta/projects
```

## How To Test The authentik Route

With a valid `AUTHENTIK_TOKEN`:

```bash
curl http://localhost:8000/authentik/core/users/me/
```

## How To Test The Groq Route

With a valid `GROQ_API_KEY`:

```bash
curl http://localhost:8000/groq/models
```

## Security Notes

- Secrets are not stored in `kong/kong.yml.template`
- Agents call only local gateway URLs
- Auth headers are injected by Kong, not by the agent
- Response payloads are not rewritten by the gateway
- Request methods, query strings, and bodies pass through unchanged
- The startup script can establish SSH tunnels before Kong starts

## Logging Notes

Kong is configured with standard container access/error logs. That keeps request-body logging disabled and avoids placing secrets in repository files. Do not enable verbose request/response logging plugins unless you explicitly review their secret exposure risk.

## Adding A New Service Later

To add another upstream API:

1. Add any required secret or base URL variable to `.env.example`
2. Add a new `service` entry in `kong/kong.yml.template`
3. Add a `route` with a local prefix such as `/stripe` or `/openai`
4. Add a `request-transformer` plugin that injects the upstream auth header
5. Restart the stack with `./scripts/up.sh`

Template:

```yaml
- name: my-service
  url: ${MY_SERVICE_BASE_URL}
  routes:
    - name: my-service-route
      paths:
        - /my-service
      strip_path: true
      preserve_host: false
      methods:
        - GET
        - POST
        - PUT
        - PATCH
        - DELETE
        - HEAD
        - OPTIONS
  plugins:
    - name: request-transformer
      config:
        replace:
          headers:
            - Authorization:Bearer ${MY_SERVICE_TOKEN}
```

Examples:

- Stripe: local `/stripe/*` -> upstream `https://api.stripe.com`
- OpenAI: local `/openai/*` -> upstream `https://api.openai.com`
- Slack: local `/slack/*` -> upstream `https://slack.com/api`

## Notes About Secrets

- Keep the real `.env` file local and out of version control
- Do not print tokens in shell history or scripts
- Do not pass auth headers from the agent side unless a specific upstream requires an additional non-secret header

## Runtime Template Rendering

Kong does not interpolate `${VAR}` inside the DB-less declarative file automatically. This project renders `kong/kong.yml.template` into `/tmp/kong.yml` inside the container just before Kong starts.

That means:

- the repository keeps only the generic template
- real values come from `.env` at container startup
- the rendered config exists only inside the container filesystem
- `localhost`, `127.0.0.1`, and `[::1]` upstream URLs are rewritten automatically to `host.docker.internal` inside the container so host-local services keep working without Docker-specific URLs in `.env`
- missing secrets fall back to explicit placeholder values so Kong can still boot while you add services incrementally

## Tunnel Config

The helper scripts load `tunnels.conf`. This file is ignored by Git because it can contain private network topology. Keep only `tunnels.conf.example` in the repository.

Each non-comment line defines one tunnel:

```text
service ssh_target local_port remote_host remote_port
```

Example:

```text
# service ssh_target local_port remote_host remote_port
n8n your-ssh-host 5678 10.0.0.10 80
nocodb your-ssh-host 8081 10.0.0.11 8080
```

That gives you a clean place to add services one by one without editing shell logic.
