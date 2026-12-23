-- Accès sûr aux variables du jeu : une variable absente ou refusée ne provoque jamais d'erreur.
local _, ns = ...
local CVars = {}
ns.CVars = CVars

function CVars.Get(name)
  local ok, value = pcall(C_CVar.GetCVar, name)
  if ok and value ~= nil then return tostring(value) end
end

function CVars.GetNumber(name)
  return tonumber(CVars.Get(name))
end

function CVars.CanWrite(name)
  if CVars.Get(name) == nil then return false end
  local ok, _, _, _, _, locked, _, readOnly = pcall(C_CVar.GetCVarInfo, name)
  return ok and not locked and not readOnly
end

local function Same(a, b)
  if a == b then return true end
  local x, y = tonumber(a), tonumber(b)
  return x ~= nil and y ~= nil and math.abs(x - y) < 0.001
end

-- Écrit puis relit : seule la relecture prouve que le jeu a accepté la valeur.
function CVars.Set(name, value)
  value = tostring(value)
  local current = CVars.Get(name)
  if current == nil then return false end
  if Same(current, value) then return true end
  if not CVars.CanWrite(name) then return false end
  pcall(C_CVar.SetCVar, name, value)
  return Same(CVars.Get(name), value)
end

-- Applique une table { [cvar] = valeur }. Renvoie la table des valeurs refusées, ou nil.
function CVars.Apply(values)
  local failed
  for name, value in pairs(values) do
    if CVars.Get(name) ~= nil and not CVars.Set(name, value) then
      failed = failed or {}
      failed[name] = value
    end
  end
  return failed
end

-- Toutes les variables que l'addon peut modifier.
function CVars.Managed()
  local names = { "renderScale", "maxFPS", "maxFPSBk" }
  for _, entry in ipairs(ns.Catalog) do
    names[#names + 1] = entry.key
    names[#names + 1] = entry.raid
  end
  for _, fix in ipairs(ns.Fixes) do names[#names + 1] = fix.key end
  for _, name in ipairs(ns.Limiters) do names[#names + 1] = name end
  return names
end

function CVars.Snapshot()
  local snapshot = {}
  for _, name in ipairs(CVars.Managed()) do snapshot[name] = CVars.Get(name) end
  return snapshot
end

-- Transforme des niveaux en variables, variante raid comprise.
function CVars.FromLevels(levels, into)
  into = into or {}
  for _, entry in ipairs(ns.Catalog) do
    local level = levels[entry.key]
    if level then
      into[entry.key] = level
      into[entry.raid] = level
    end
  end
  return into
end
