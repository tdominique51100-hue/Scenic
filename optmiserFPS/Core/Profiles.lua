-- Construit, applique et restaure les profils.
local _, ns = ...
local Profiles = {}
ns.Profiles = Profiles

local pending -- "context", "force" ou une table de valeurs à remettre après le combat

local INSTANCE_CONTEXT = { party = "dungeon", scenario = "dungeon", raid = "raid", pvp = "pvp", arena = "pvp" }

local DELVE_DIFFICULTY = 208 -- pour le jeu, un gouffre est un scénario avec sa propre difficulté

function Profiles.CurrentContext()
  if select(3, GetInstanceInfo()) == DELVE_DIFFICULTY then return "delve" end
  local inside, kind = IsInInstance()
  if inside and INSTANCE_CONTEXT[kind] then return INSTANCE_CONTEXT[kind] end
  return ns.Cities.IsInCity() and "city" or "world"
end

-- Niveaux de chaque profil pour un modèle et un objectif.
function Profiles.Build(model, target)
  local profiles, limits = {}, ns.Hardware.Limits()
  for _, context in ipairs(ns.Contexts) do
    local levels, reached = ns.Solver.Solve(model, target, context, limits)
    profiles[context.id] = { levels = levels, reached = reached }
  end
  return profiles
end

function Profiles.Values(contextId)
  local result = ns.db.result
  local values = ns.CVars.FromLevels(result.profiles[contextId].levels)
  for _, fix in ipairs(ns.Fixes) do values[fix.key] = fix.value end
  values.renderScale = result.renderScale
  values.useTargetFPS = 0
  -- Option décochée : on revient à la limite choisie par le joueur.
  local backup = ns.db.backup or {}
  if ns.db.options.capForeground then
    values.maxFPS, values.useMaxFPS = result.target, 1
  else
    values.maxFPS, values.useMaxFPS = backup.maxFPS, backup.useMaxFPS
  end
  if ns.db.options.capBackground then
    values.maxFPSBk, values.useMaxFPSBk = 30, 1
  else
    values.maxFPSBk, values.useMaxFPSBk = backup.maxFPSBk, backup.useMaxFPSBk
  end
  return values
end

local function ApplyContext(contextId)
  ns.Monitor.Mute(4)
  local failed = ns.CVars.Apply(Profiles.Values(contextId))
  ns.db.appliedContext = contextId
  if failed then
    local names = {}
    for name in pairs(failed) do names[#names + 1] = name end
    table.sort(names)
    ns.Print("Réglages refusés par le jeu : " .. table.concat(names, ", "))
  end
  ns.Refresh()
end

-- Suit le changement de zone. Sans « force », un profil déjà en place n'est pas réécrit :
-- les retouches faites à la main dans les options restent jusqu'au prochain changement de contexte.
function Profiles.Update(force)
  if not ns.db.active or not ns.db.result or ns.Calibration.IsRunning() then return end
  if InCombatLockdown() then
    if force or pending ~= "force" then pending = force and "force" or "context" end
    return
  end
  -- Survoler une capitale en taxi ne doit pas changer deux fois de profil.
  if not force and UnitOnTaxi("player") then return end
  local contextId = ns.db.options.autoSwitch and Profiles.CurrentContext() or "world"
  if force or contextId ~= ns.db.appliedContext then ApplyContext(contextId) end
end

-- Le jeu met un instant à connaître la nouvelle carte : une seule vérification, un peu plus tard.
local scheduled
function Profiles.UpdateSoon()
  if scheduled then return end
  scheduled = true
  C_Timer.After(2, function()
    scheduled = false
    Profiles.Update()
  end)
end

function Profiles.Activate()
  if not ns.db.result then
    ns.Print("Lance d'abord un calibrage : /ofps calibrer")
    return false
  end
  if InCombatLockdown() then
    ns.Print("Impossible en combat. Réessaie juste après.")
    return false
  end
  if ns.Calibration.IsRunning() then return false end
  ns.db.backup = ns.db.backup or ns.CVars.Snapshot()
  ns.db.active = true
  Profiles.Update(true)
  ns.Print("Profils appliqués. Pour revenir en arrière : /ofps restaurer")
  return true
end

function Profiles.Restore()
  if InCombatLockdown() then
    ns.Print("Impossible en combat. Réessaie juste après.")
    return false
  end
  if ns.Calibration.IsRunning() then ns.Calibration.Cancel("Calibrage arrêté.") end
  if not ns.db.backup then
    ns.Print("Aucune sauvegarde : tes réglages n'ont pas été modifiés.")
    return false
  end
  ns.Monitor.Mute(4)
  local failed = ns.CVars.Apply(ns.db.backup)
  ns.db.active, ns.db.appliedContext = false, nil
  if failed then
    ns.Print("Certains réglages n'ont pas pu être remis. La sauvegarde est gardée : réessaie.")
  else
    ns.db.backup = nil
    ns.Print("Tes réglages d'origine sont de retour.")
  end
  ns.Refresh()
  return not failed
end

function Profiles.OnCombatEnd()
  if ns.db.calibrationSnapshot and not ns.Calibration.IsRunning() then ns.Calibration.Recover() end
  if pending then
    local force = pending == "force"
    pending = nil
    Profiles.Update(force)
  end
end
