-- Petit affichage permanent : FPS, 1 % bas et latence.
local _, ns = ...
local Hud = {}
ns.Hud = Hud

local frame

local function Update()
  local stats = ns.Monitor.Current()
  if not stats then return end
  local fps, target = ns.Stats.Fps(stats.ms), ns.db.target
  local color = fps >= target * 0.95 and "33ff99" or fps >= target * 0.7 and "ffcc33" or "ff5555"
  local _, _, home, world = GetNetStats()
  frame.text:SetText(("|cff%s%.0f FPS|r  |cffaaaaaa1%% bas %.0f  %d ms|r")
    :format(color, fps, ns.Stats.Fps(stats.lowMs), math.max(home or 0, world or 0)))
end

local function Create()
  frame = CreateFrame("Frame", "optmiserFPSHud", UIParent)
  frame:SetSize(190, 22)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relative, x, y = self:GetPoint()
    ns.db.hud.point = { point, relative, x, y }
  end)
  local saved = ns.db.hud.point
  if saved then
    frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
  else
    frame:SetPoint("TOP", UIParent, "TOP", 0, -8)
  end
  local background = frame:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(0, 0, 0, 0.5)
  frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.text:SetPoint("CENTER")
  local age = 0
  frame:SetScript("OnUpdate", function(_, elapsed)
    age = age + elapsed
    if age >= 1 then age = 0 Update() end
  end)
end

function Hud.Refresh()
  if ns.db.hud.shown then
    if not frame then Create() end
    frame:Show()
  elseif frame then
    frame:Hide()
  end
end

function Hud.Toggle()
  ns.db.hud.shown = not ns.db.hud.shown
  ns.Refresh()
end
