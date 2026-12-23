-- Données sauvegardées, événements et commandes.
local addonName, ns = ...

local DEFAULTS = {
  version = 1, active = false,
  options = { autoSwitch = true, capForeground = true, capBackground = true },
  hud = { shown = true }, minimap = { shown = true, angle = 215 }, freezes = {},
}

function ns.Print(message)
  print("|cff33ff99optmiserFPS|r : " .. message)
end

function ns.Refresh()
  ns.Hud.Refresh()
  ns.MinimapButton.Refresh()
  ns.RefreshMain()
end

function ns.SetTarget(value)
  value = tonumber(value)
  if not value or value < 30 or value > 500 then
    ns.Print("Donne un objectif entre 30 et 500. Exemple : /ofps cible 120")
    return
  end
  if ns.Calibration.IsRunning() then
    ns.Print("Attends la fin du calibrage pour changer d'objectif.")
    return
  end
  ns.db.target = math.floor(value)
  ns.Print(("Objectif : %d FPS. Relance un calibrage pour en tenir compte."):format(ns.db.target))
  ns.Refresh()
end

local function FillDefaults(target, defaults)
  for key, value in pairs(defaults) do
    if type(target[key]) ~= type(value) then
      target[key] = type(value) == "table" and FillDefaults({}, value) or value
    elseif type(value) == "table" then
      FillDefaults(target[key], value)
    end
  end
  return target
end

-- Un résultat abîmé ou d'une ancienne version est écarté plutôt que de bloquer l'addon.
local function ValidResult(result)
  if type(result) ~= "table" or type(result.profiles) ~= "table" or type(result.target) ~= "number"
    or type(result.before) ~= "table" or type(result.after) ~= "table" then return false end
  for _, context in ipairs(ns.Contexts) do
    local profile = result.profiles[context.id]
    if type(profile) ~= "table" or type(profile.levels) ~= "table" then return false end
  end
  return true
end

local function LoadDatabase()
  local db = type(optmiserFPSDB) == "table" and optmiserFPSDB or {}
  FillDefaults(db, DEFAULTS)
  if not ValidResult(db.result) then db.result, db.active, db.appliedContext = nil, false, nil end
  ns.db = db
  if type(db.target) ~= "number" then
    local cap = ns.CVars.Get("useMaxFPS") == "1" and ns.CVars.GetNumber("maxFPS")
    db.target = cap and cap >= 30 and cap <= 500 and math.floor(cap) or 60
  end
  optmiserFPSDB = db
end

local lastTime
local function OnUpdate()
  local now = GetTimePreciseSec()
  if lastTime then
    local ms = (now - lastTime) * 1000
    if ms > 0 then
      ns.Monitor.OnFrame(GetTime(), ms)
      ns.Calibration.OnFrame(ms)
    end
  end
  lastTime = now
end

local events = {}
local frame = CreateFrame("Frame")

function events.ADDON_LOADED(name)
  if name ~= addonName then return end
  frame:UnregisterEvent("ADDON_LOADED")
  LoadDatabase()
  for event in pairs(events) do
    if event ~= "ADDON_LOADED" then pcall(frame.RegisterEvent, frame, event) end
  end
end

function events.PLAYER_LOGIN()
  ns.Monitor.Mute(15) -- le chargement initial n'est pas un freeze
  if ns.db.calibrationSnapshot then
    ns.Calibration.Recover()
    ns.Print("Un calibrage avait été coupé : tes réglages sont remis.")
  end
  ns.Refresh()
  frame:SetScript("OnUpdate", OnUpdate)
end

function events.PLAYER_ENTERING_WORLD()
  ns.Monitor.Mute(8)
  ns.Profiles.Update()
end

function events.ZONE_CHANGED_NEW_AREA() ns.Profiles.Update() end

function events.LOADING_SCREEN_ENABLED()
  ns.Monitor.Mute(600)
  ns.Calibration.Cancel("Calibrage arrêté par un écran de chargement. Tes réglages sont remis.")
end

function events.LOADING_SCREEN_DISABLED()
  ns.Monitor.muteUntil = GetTime() + 8
  lastTime = nil
end

function events.PLAYER_REGEN_DISABLED()
  ns.Calibration.Cancel("Calibrage arrêté par un combat. Tes réglages sont remis.")
end

function events.PLAYER_REGEN_ENABLED() ns.Profiles.OnCombatEnd() end
function events.PLAYER_STARTED_MOVING() ns.Calibration.OnMovement() end
function events.PLAYER_STARTED_TURNING() ns.Calibration.OnMovement() end
function events.PLAYER_LOGOUT() ns.Calibration.Cancel() end

frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)
frame:RegisterEvent("ADDON_LOADED")

local HELP = {
  "/ofps : ouvrir la fenêtre",
  "/ofps calibrer : calibrage complet (1 à 2 minutes)",
  "/ofps rapide : réglage rapide",
  "/ofps cible 120 : changer l'objectif de FPS",
  "/ofps appliquer : appliquer les profils",
  "/ofps restaurer : remettre tes réglages d'origine",
  "/ofps hud : afficher ou masquer les FPS",
  "/ofps minicarte : afficher ou masquer le bouton",
  "/ofps stop : arrêter le calibrage",
}

local commands = {
  [""] = function() ns.ToggleMain() end,
  calibrer = function() ns.Calibration.Start(false) end,
  rapide = function() ns.Calibration.Start(true) end,
  cible = function(argument) ns.SetTarget(argument) end,
  appliquer = function() ns.Profiles.Activate() end,
  restaurer = function() ns.Profiles.Restore() end,
  hud = function() ns.Hud.Toggle() end,
  minicarte = function()
    ns.db.minimap.shown = not ns.db.minimap.shown
    ns.Refresh()
  end,
  stop = function() ns.Calibration.Cancel("Calibrage annulé. Tes réglages sont remis.") end,
}

SLASH_OPTMISERFPS1 = "/ofps"
SLASH_OPTMISERFPS2 = "/optmiserfps"
SlashCmdList.OPTMISERFPS = function(message)
  local command, argument = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  local handler = commands[command]
  if handler then
    handler(argument)
  else
    for _, line in ipairs(HELP) do ns.Print(line) end
  end
end

function optmiserFPS_OnCompartmentClick() ns.ToggleMain() end
