# AGENTS.md

These instructions apply to the whole repository.

## Agent Mission

Maintain this repo as a local Kong gateway that lets agents call upstream APIs
through `http://localhost:8000/<service>/*` without exposing real credentials to
the agent environment or to Git.

When changing this project, optimize for:

- no committed secrets
- predictable local routes
- small, reviewable diffs
- runtime configuration through environment variables

## Non-Negotiable Security Rules

- Treat `.env`, `tunnels.conf`, rendered Kong files, private keys, tokens,
  webhook secrets, and private network targets as sensitive.
- Commit placeholders and variable names only, never real values.
- Keep secrets injected by Kong at runtime through `request-transformer`
  plugins.
- Keep `kong/kong.yml.template` generic: use `${VARIABLE_NAME}` placeholders.
- Keep `.env.example` safe: use obvious placeholder values such as
  `replace-with-your-token`.
- Do not add commands, examples, logs, or comments that print real credentials.
- Do not enable verbose body/header logging unless the change explicitly reviews
  the secret exposure risk.

## Before Editing

1. Run `git status --short` and identify user changes.
2. Read the relevant files before modifying them.
3. Preserve unrelated user edits.
4. If touching gateway behavior, inspect:
   - `kong/kong.yml.template`
   - `kong/render-template.lua`
   - `.env.example`
   - `README.md` when documentation may need updating

## How To Add A Gateway Service

When adding or changing a service, keep these files in sync:

1. Add public placeholders to `.env.example`.
2. Add safe fallback values to `kong/render-template.lua`.
3. Add or update the `service`, `route`, and plugins in
   `kong/kong.yml.template`.
4. Use local route prefixes that match the service name, for example
   `/telegram` or `/n8n/webhook`.
5. Keep upstream auth headers inside Kong config, not in agent-facing examples.
6. Update `README.md` if the supported services or test commands changed.

## Validation Checklist

Before committing, run the checks that apply:

```bash
git diff --check
env -i /opt/homebrew/bin/lua kong/render-template.lua kong/kong.yml.template /private/tmp/agent-gateway-kong-rendered.yml
ruby -e 'require "yaml"; YAML.load_file("/private/tmp/agent-gateway-kong-rendered.yml"); puts "yaml ok"'
```

If local `.env` exists, also run:

```bash
docker compose config
```

Secret scan before commit:

```bash
rg -n --hidden --glob '!/.git/**' --glob '!node_modules/**' --glob '!vendor/**' -i '(password|passwd|secret|token|api[_-]?key|authorization|bearer|private[_-]?key)'
```

Expected matches are placeholders, environment variable names, and security
documentation. Investigate anything that looks like a real value.

## Commit And Push Rules

- Stage only files that belong to the requested change.
- Review `git diff --cached` before committing.
- Leave local-only files untracked unless the user explicitly asks to commit
  them and their contents are safe.
- If a commit already exists locally and has not been pushed, prefer amending it
  for small follow-up fixes that belong to the same change.
- Push only after the staged diff has passed the security review.

## Current Project Conventions

- Kong runs in DB-less mode from `docker-compose.yml`.
- Kong listens locally on proxy port `8000` and admin port `8001`.
- `kong/docker-entrypoint-wrapper.sh` renders the template before startup.
- `render-template.lua` rewrites host-local upstream URLs to
  `host.docker.internal` for container access.
- Missing secrets should render as explicit `missing-*` placeholders so the
  gateway can boot while services are added incrementally.
