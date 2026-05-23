local input_path = assert(arg[1], "missing input template path")
local output_path = assert(arg[2], "missing output path")

local input = assert(io.open(input_path, "rb"))
local template = input:read("*a")
input:close()

local defaults = {
  AUTHENTIK_BASE_URL = "https://auth.imacoder.fr/api/v3",
  N8N_BASE_URL = "http://localhost:5678/api/v1",
  N8N_WEBHOOK_BASE_URL = "http://localhost:5678/webhook",
  NOCODB_BASE_URL = "http://localhost:8081",
  CLOUDFLARE_API_TOKEN = "missing-cloudflare-api-token",
  AUTHENTIK_TOKEN = "missing-authentik-token",
  N8N_API_KEY = "missing-n8n-api-key",
  TELEGRAM_BOT_TOKEN = "missing-telegram-bot-token",
  TELEGRAM_WEBHOOK_SECRET = "missing-telegram-webhook-secret",
  NOCODB_API_TOKEN = "missing-nocodb-api-token",
  GROQ_API_KEY = "missing-groq-api-key",
}

local missing = {}
local seen_missing = {}

local function normalize_localhost_url(value)
  local updated = value
  updated = updated:gsub("^http://localhost([:/?].*)$", "http://host.docker.internal%1")
  updated = updated:gsub("^https://localhost([:/?].*)$", "https://host.docker.internal%1")
  updated = updated:gsub("^http://127%.0%.0%.1([:/?].*)$", "http://host.docker.internal%1")
  updated = updated:gsub("^https://127%.0%.0%.1([:/?].*)$", "https://host.docker.internal%1")
  updated = updated:gsub("^http://%[::1%]([:/?].*)$", "http://host.docker.internal%1")
  updated = updated:gsub("^https://%[::1%]([:/?].*)$", "https://host.docker.internal%1")
  updated = updated:gsub("^http://localhost$", "http://host.docker.internal")
  updated = updated:gsub("^https://localhost$", "https://host.docker.internal")
  updated = updated:gsub("^http://127%.0%.0%.1$", "http://host.docker.internal")
  updated = updated:gsub("^https://127%.0%.0%.1$", "https://host.docker.internal")
  updated = updated:gsub("^http://%[::1%]$", "http://host.docker.internal")
  updated = updated:gsub("^https://%[::1%]$", "https://host.docker.internal")
  return updated
end

local rendered = template:gsub("%${([A-Z0-9_]+)}", function(name)
  local value = os.getenv(name)
  if value == nil or value == "" then
    value = defaults[name]
  end

  if value == nil then
    if not seen_missing[name] then
      seen_missing[name] = true
      missing[#missing + 1] = name
    end
    return ""
  end

  if name:match("_BASE_URL$") then
    return normalize_localhost_url(value)
  end

  return value
end)

if #missing > 0 then
  io.stderr:write(
    "Warning: missing environment variables rendered as empty strings: "
      .. table.concat(missing, ", ")
      .. "\n"
  )
end

local output = assert(io.open(output_path, "wb"))
output:write(rendered)
output:close()
