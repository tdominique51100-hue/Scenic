-- Client WoW simulé : CVars, temps, événements, widgets et un modèle de temps d'image.
local W = {}

local function Widget(kind)
  local w = { kind = kind, scripts = {}, shown = true, events = {} }
  return setmetatable(w, { __index = function(_, key)
    -- Seules les méthodes (majuscule) existent ; un champ inconnu reste nil, comme dans le jeu.
    if type(key) == "string" and key:match("^%u") then return function() end end
  end })
end

local function NewFrame(kind, name)
  local f = Widget(kind)
  function f:SetScript(event, fn) self.scripts[event] = fn end
  function f:RegisterEvent(event)
    if W.unknownEvents[event] then error("Unknown event " .. event) end
    self.events[event] = true
  end
  function f:UnregisterEvent(event) self.events[event] = nil end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:SetShown(v) self.shown = v and true or false end
  function f:IsShown() return self.shown end
  function f:SetText(t) self.text_ = t end
  function f:SetEnabled(v) self.enabled = v end
  function f:SetChecked(v) self.checked = v end
  function f:GetChecked() return self.checked end
  function f:GetWidth() return 140 end
  function f:GetCenter() return 100, 100 end
  function f:GetEffectiveScale() return 1 end
  function f:GetPoint() return "TOP", nil, "TOP", 1, 2 end
  function f:CreateTexture() return Widget("Texture") end
  function f:CreateFontString()
    local t = Widget("FontString")
    function t:SetText(v) self.text_ = v; W.texts[self] = v end
    function t:Show() self.shown = true end
    function t:Hide() self.shown = false end
    return t
  end
  W.frames[#W.frames + 1] = f
  if name then _G[name] = f end
  return f
end

W.DEFAULT_CVARS = {
  graphicsShadowQuality = 3, graphicsViewDistance = 6, graphicsEnvironmentDetail = 6, graphicsComputeEffects = 2,
  graphicsSSAO = 3, graphicsLiquidDetail = 2, graphicsGroundClutter = 6, graphicsDepthEffects = 2,
  graphicsParticleDensity = 4, weatherDensity = 3, RAIDweatherDensity = 3, raidGraphicsShadowQuality = 2,
  raidGraphicsViewDistance = 5, raidGraphicsEnvironmentDetail = 5, raidGraphicsComputeEffects = 1,
  raidGraphicsSSAO = 1, raidGraphicsLiquidDetail = 1, raidGraphicsGroundClutter = 3, raidGraphicsDepthEffects = 1,
  raidGraphicsParticleDensity = 3, shadowRt = 1, MSAAQuality = 0, RenderScale = 1, useMaxFPS = 1, maxFPS = 60,
  useMaxFPSBk = 0, maxFPSBk = 30, useTargetFPS = 1, vsync = 1, gxApi = "D3D12", gxAdapter = "",
}

function W.Reset(options)
  options = options or {}
  W.frames, W.texts, W.output, W.cvars = {}, {}, {}, {}
  W.now, W.combat, W.instance, W.refuse = 1000, false, "none", {}
  W.unknownEvents, W.addons, W.locked = options.unknownEvents or {}, {}, {}
  for k, v in pairs(W.DEFAULT_CVARS) do W.cvars[k:lower()] = tostring(v) end
  for k, v in pairs(options.cvars or {}) do W.cvars[k:lower()] = v ~= false and tostring(v) or nil end
  W.cpu, W.gpu, W.externalCap = options.cpu or 4, options.gpu or 12, options.externalCap
  optmiserFPSDB = options.db

  C_CVar = {
    GetCVar = function(n) return W.cvars[n:lower()] end,
    GetCVarInfo = function(n) return W.cvars[n:lower()], "0", false, false, W.locked[n] or false, false, false end,
    SetCVar = function(n, v)
      if W.cvars[n:lower()] == nil then error("Couldn't find CVar " .. n) end
      if W.refuse[n] then return false end
      W.writes = (W.writes or 0) + 1
      if W.combat then W.combatWrites = (W.combatWrites or 0) + 1 end
      W.cvars[n:lower()] = v
      return true
    end,
  }
  W.writes, W.combatWrites = 0, 0
  C_VideoOptions = { GetGxAdapterInfo = function() return options.adapters or { { name = "RTX Test", isLowPower = false } } end }
  Enum = { AddOnProfilerMetric = { RecentAverageTime = 1, LastTime = 3, PeakTime = 4, CountTimeOver50Ms = 8 } }
  C_AddOnProfiler = not options.noProfiler and {
    IsEnabled = function() return true end,
    GetAddOnMetric = function(n, m) return W.addons[n] and W.addons[n][m] or 0 end,
  } or nil
  C_AddOns = {
    GetNumAddOns = function() local n = 0; W.order = {}
      for k in pairs(W.addons) do n = n + 1; W.order[n] = k end
      return n end,
    GetAddOnInfo = function(i) return W.order[i], W.order[i] end,
    IsAddOnLoaded = function() return true end,
  }
  W.map, W.taxi, W.timers = 1, false, {}
  W.maps = { [1] = { name = "Durotar" }, [85] = { name = "Orgrimmar", parentMapID = 1 },
    [86] = { name = "Gouffre", parentMapID = 85 }, [2393] = { name = "Lune-d'argent", parentMapID = 1 } }
  C_Map = { GetBestMapForUnit = function() return W.map end, GetMapInfo = function(id) return W.maps[id] end }
  C_Timer = { After = function(s, fn) W.timers[#W.timers + 1] = { W.now + s, fn } end }
  UnitOnTaxi = function() return W.taxi end
  CreateFrame = NewFrame
  UIParent, Minimap, GameTooltip = NewFrame("Frame"), NewFrame("Frame"), NewFrame("Frame")
  UISpecialFrames, SlashCmdList = {}, {}
  GetCursorPosition = function() return 1, 1 end
  GetNetStats = function() return 0, 0, 20, 30 end
  GetPhysicalScreenSize = function() return 2560, 1440 end
  GetTime = function() return W.now end
  GetTimePreciseSec = GetTime
  InCombatLockdown = function() return W.combat end
  IsInInstance = function() return W.instance ~= "none", W.instance end
  W.difficulty = 0
  GetInstanceInfo = function() return "Test", W.instance, W.difficulty end
  date, time, tinsert = os.date, os.time, table.insert
  wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
  print = function(m) W.output[#W.output + 1] = m end
end

-- Charge l'addon dans l'ordre du .toc, comme le jeu.
function W.Load()
  local ns, pc = {}, W.pc
  W.pc = nil
  for line in io.lines("optmiserFPS/optmiserFPS.toc") do
    line = line:gsub("%s+$", "")
    if line ~= "" and not line:match("^#") then
      assert(loadfile("optmiserFPS/" .. line:gsub("\\", "/")))("optmiserFPS", ns)
      if line == "Materiel.lua" and pc then ns.PC = pc end
    end
  end
  W.ns = ns
  W.Fire("ADDON_LOADED", "optmiserFPS")
  W.Fire("PLAYER_LOGIN")
  W.Fire("PLAYER_ENTERING_WORLD")
  W.Fire("LOADING_SCREEN_DISABLED")
  return ns
end

function W.Fire(event, ...)
  for _, f in ipairs(W.frames) do
    if f.events[event] then f.scripts.OnEvent(f, event, ...) end
  end
end

local GPU = { graphicsShadowQuality = { 5, .20 }, graphicsComputeEffects = { 4, .12 }, graphicsSSAO = { 4, .08 },
  graphicsLiquidDetail = { 3, .05 }, graphicsGroundClutter = { 9, .03 }, graphicsParticleDensity = { 5, .02 } }
local CPU = { graphicsViewDistance = { 9, .15 }, graphicsEnvironmentDetail = { 9, .10 } }

-- W.gpu / W.cpu : temps d'image de chaque composant avec tout au maximum.
function W.FrameMs()
  local function num(n) return tonumber(W.cvars[n:lower()]) end
  local function side(total, list)
    local ms = total
    for n, d in pairs(list) do
      local v = num(n)
      if v then ms = ms - total * d[2] * (1 - v / d[1]) end
    end
    return ms
  end
  local gpu = side(W.gpu, GPU) + (num("shadowRt") or 0) * W.gpu * .4
  gpu = gpu * (0.3 + 0.7 * (num("renderScale") or 1) ^ 2)
  local ms = math.max(gpu, side(W.cpu, CPU))
  if num("useMaxFPS") == 1 then ms = math.max(ms, 1000 / num("maxFPS")) end
  if num("vsync") == 1 then ms = math.max(ms, 1000 / 144) end
  if W.externalCap then ms = math.max(ms, 1000 / W.externalCap) end
  return ms
end

function W.Frame(ms)
  W.now = W.now + ms / 1000
  for i = #W.timers, 1, -1 do
    if W.timers[i][1] <= W.now then table.remove(W.timers, i)[2]() end
  end
  for i = 1, #W.frames do
    local f = W.frames[i]
    if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f, ms / 1000) end
  end
end

function W.Run(seconds, stop)
  local limit, n = W.now + seconds, 0
  while W.now < limit do
    n = n + 1
    W.Frame(W.FrameMs() * (1 + 0.03 * math.sin(n * 1.7)))
    if stop and stop() then return true end
  end
end

function W.Copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
function W.Slash(m) SlashCmdList.OPTMISERFPS(m) end
function W.Said(pattern)
  for _, line in ipairs(W.output) do if line:find(pattern, 1, true) then return true end end
  return false
end
return W
