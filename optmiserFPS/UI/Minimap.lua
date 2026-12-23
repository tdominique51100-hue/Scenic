local _, ns = ...
local MinimapButton = {}
ns.MinimapButton = MinimapButton

local button

local function Place()
  local angle = math.rad(ns.db.minimap.angle)
  local radius = Minimap:GetWidth() / 2 + 6
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor()
  local centerX, centerY = Minimap:GetCenter()
  local x, y = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  ns.db.minimap.angle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
  Place()
end

local function Create()
  button = CreateFrame("Button", "optmiserFPSMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = button:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER")
  icon:SetTexture("Interface\\Icons\\Trade_Engineering")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  button:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then ns.Hud.Toggle() else ns.ToggleMain() end
  end)
  button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("optmiserFPS")
    GameTooltip:AddLine("Clic gauche : ouvrir la fenêtre", 1, 1, 1)
    GameTooltip:AddLine("Clic droit : afficher ou masquer les FPS", 1, 1, 1)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  Place()
end

function MinimapButton.Refresh()
  if ns.db.minimap.shown then
    if not button then Create() end
    button:Show()
  elseif button then
    button:Hide()
  end
end
