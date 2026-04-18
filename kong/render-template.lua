local input_path = assert(arg[1], "missing input template path")
local output_path = assert(arg[2], "missing output path")

local input = assert(io.open(input_path, "rb"))
local template = input:read("*a")
input:close()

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
  if value == nil then
    if not seen_missing[name] then
      seen_missing[name] = true
      missing[#missing + 1] = name
    end
    return ""
  end
  return normalize_localhost_url(value)
end)

if #missing > 0 then
  io.stderr:write(
    "Missing required environment variables: " .. table.concat(missing, ", ") .. "\n"
  )
  os.exit(1)
end

local output = assert(io.open(output_path, "wb"))
output:write(rendered)
output:close()
