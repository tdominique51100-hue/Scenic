-- Fenêtre principale : quatre onglets, reconstruits à partir des données à chaque Refresh.
local _, ns = ...

local WIDTH, HEIGHT = 700, 560
local TARGETS = { 60, 75, 90, 120, 144, 165, 240 }
local BOTTLENECK = {
  gpu = "La carte graphique limite tes FPS : baisser les réglages aide vraiment.",
  cpu = "Le processeur limite tes FPS : les réglages d'image aident peu, surveille l'onglet Addons.",
  both = "Processeur et carte graphique sont à peu près équilibrés.",
}

local window, tabs, activeTab = nil, {}, 1

local function Text(parent, font, x, y, width)
  local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  text:SetPoint("TOPLEFT", x, y)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("TOP")
  if width then text:SetWidth(width) end
  return text
end

local function Button(parent, label, x, y, width, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width, 24)
  button:SetPoint("TOPLEFT", x, y)
  button:SetText(label)
  button:SetScript("OnClick", onClick)
  return button
end

local function Check(parent, label, x, y, get, set)
  local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  check:SetPoint("TOPLEFT", x, y)
  local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("LEFT", check, "RIGHT", 4, 0)
  text:SetText(label)
  check:SetScript("OnClick", function(self)
    set(self:GetChecked() and true or false)
    ns.Refresh()
  end)
  check.Update = function() check:SetChecked(get()) end
  return check
end

-- Tableau de lignes de texte réutilisées, dans une zone défilante.
local function Table(parent, y, height, columns)
  local x = 0
  for _, column in ipairs(columns) do
    Text(parent, "GameFontNormalSmall", x, y, column.width):SetText(column.title)
    column.x, x = x, x + column.width
  end
  local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 0, y - 18)
  scroll:SetSize(WIDTH - 60, height)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(WIDTH - 60, 1)
  scroll:SetScrollChild(content)
  local lines = {}
  return function(rows)
    for index, row in ipairs(rows) do
      lines[index] = lines[index] or {}
      for i, column in ipairs(columns) do
        local cell = lines[index][i]
        if not cell then
          cell = Text(content, "GameFontHighlightSmall", column.x, -(index - 1) * 18, column.width - 6)
          cell:SetWordWrap(false)
          lines[index][i] = cell
        end
        cell:SetText(row[i] or "")
        cell:Show()
      end
    end
    for index = #rows + 1, #lines do
      for _, cell in ipairs(lines[index]) do cell:Hide() end
    end
    content:SetHeight(math.max(1, #rows * 18))
  end
end

local function ResultText()
  local result = ns.db.result
  if not result then
    return "Aucun calibrage pour l'instant.\n\nPlace-toi dans un endroit calme, hors instance, puis lance le calibrage. "
      .. "Il dure environ une à deux minutes, puis tes réglages sont remis : rien n'est appliqué sans ton accord."
  end
  local lines = {
    ("Avant : |cffffffff%.0f FPS|r (1%% bas : %.0f)"):format(
      ns.Stats.Fps(result.before.ms), ns.Stats.Fps(result.before.lowMs)),
    ("Après : |cff33ff99%.0f FPS|r (1%% bas : %.0f)"):format(
      ns.Stats.Fps(result.after.ms), ns.Stats.Fps(result.after.lowMs)),
  }
  if result.bottleneck then lines[#lines + 1] = BOTTLENECK[result.bottleneck] end
  if result.renderScale and result.renderScale < 0.999 then
    lines[#lines + 1] = ("Échelle de rendu : %.0f %%."):format(result.renderScale * 100)
  end
  if result.flat then
    lines[#lines + 1] = "|cffffcc33Aucun réglage ne change tes FPS : ils sont sans doute plafonnés par le pilote "
      .. "graphique, ou le processeur est saturé.|r"
  end
  if not result.reached then
    lines[#lines + 1] = ("|cffffcc33L'objectif de %d FPS n'est pas atteignable ici. Vise plus bas pour des "
      .. "images plus régulières.|r"):format(result.target)
  elseif result.after.ms < 1000 / result.target * 0.6 then
    lines[#lines + 1] = "Ton PC a de la marge : tu peux viser plus haut."
  end
  if result.quick then lines[#lines + 1] = "Réglage rapide : coûts estimés, moins précis que le calibrage complet." end
  if result.target ~= ns.db.target then
    lines[#lines + 1] = "|cffffcc33L'objectif a changé : relance un calibrage.|r"
  end
  return table.concat(lines, "\n")
end

local function BuildDashboard(page)
  local hardware = Text(page, "GameFontHighlight", 0, 0, WIDTH - 40)
  Text(page, "GameFontNormal", 0, -152):SetText("Objectif de FPS")
  local buttons = {}
  for index, value in ipairs(TARGETS) do
    buttons[value] = Button(page, tostring(value), (index - 1) * 62, -170, 58, function() ns.SetTarget(value) end)
  end
  local full = Button(page, "Calibrage complet", 0, -208, 180, function()
    if ns.Calibration.IsRunning() then
      ns.Calibration.Cancel("Calibrage annulé. Tes réglages sont remis.")
    else
      ns.Calibration.Start(false)
    end
  end)
  local quick = Button(page, "Réglage rapide", 188, -208, 180, function() ns.Calibration.Start(true) end)
  local status = Text(page, "GameFontNormal", 0, -242, WIDTH - 40)
  local summary = Text(page, "GameFontHighlight", 0, -266, WIDTH - 40)
  summary:SetSpacing(4)
  local apply = Button(page, "Appliquer", 0, -450, 180, ns.Profiles.Activate)
  local restore = Button(page, "Restaurer mes réglages", 188, -450, 200, ns.Profiles.Restore)

  return function()
    local info = ns.Hardware.Read()
    local text = ("Carte graphique : %s\nÉcran : %s x %s   API : %s"):format(
      ns.Hardware.GpuText(info), tostring(info.width or "?"), tostring(info.height or "?"), info.api or "?")
    local pc = ns.Hardware.PC()
    if pc then
      text = text .. ("\nProcesseur : %s (%d cœurs, %d threads)\nRAM : %d Go, %d barrette(s)   Relevé du %s"):format(
        pc.cpu, pc.cores, pc.threads, pc.ramGB, pc.ramModules, tostring(pc.date or "?"))
    else
      text = text .. "\n|cffaaaaaaProcesseur et RAM : lance Windows\\Lire-mon-PC.bat (dossier de l'addon), puis /reload.|r"
    end
    for _, advice in ipairs(ns.Hardware.Advice()) do text = text .. "\n|cffffcc33" .. advice .. "|r" end
    if info.betterGpu then
      text = text .. ("\n|cffff5555Le jeu utilise la puce économe. Choisis « %s » dans les options graphiques.|r")
        :format(info.betterGpu)
    end
    hardware:SetText(text)
    for value, button in pairs(buttons) do button:SetEnabled(value ~= ns.db.target) end
    local progress, label = ns.Calibration.Progress()
    local running = progress ~= nil
    full:SetText(running and "Annuler" or "Calibrage complet")
    quick:SetEnabled(not running)
    apply:SetEnabled(not running and ns.db.result ~= nil)
    restore:SetEnabled(not running and ns.db.backup ~= nil)
    if running then
      status:SetText(("%.0f %%  %s"):format(progress * 100, label or ""))
    else
      local context = ns.ContextById[ns.db.appliedContext or ""]
      status:SetText(("Objectif : %d FPS. Profil actif : %s"):format(
        ns.db.target, ns.db.active and context and context.label or "aucun"))
    end
    summary:SetText(ResultText())
  end
end

local function BuildProfiles(page)
  local columns = { { title = "Réglage (niveau du jeu)", width = 180 } }
  for _, context in ipairs(ns.Contexts) do columns[#columns + 1] = { title = context.label, width = 74 } end
  local fill = Table(page, 0, 210, columns)
  local options = ns.db.options
  local function Option(label, y, key)
    return Check(page, label, 0, y, function() return options[key] end, function(value)
      options[key] = value
      ns.Profiles.Update(true)
    end)
  end
  local checks = {
    Option("Changer de profil automatiquement selon la zone", -240, "autoSwitch"),
    Option("Limiter les FPS à l'objectif (images plus régulières)", -268, "capForeground"),
    Option("Limiter à 30 FPS en arrière-plan", -296, "capBackground"),
    Check(page, "Afficher les FPS à l'écran", 0, -324,
      function() return ns.db.hud.shown end, function(value) ns.db.hud.shown = value end),
    Check(page, "Afficher le bouton de la minicarte", 0, -352,
      function() return ns.db.minimap.shown end, function(value) ns.db.minimap.shown = value end),
  }
  return function()
    local rows, result = {}, ns.db.result
    if result then
      for _, entry in ipairs(ns.Catalog) do
        if result.profiles.world.levels[entry.key] then
          local row = { entry.label }
          for _, context in ipairs(ns.Contexts) do
            row[#row + 1] = ("%d / %d"):format(result.profiles[context.id].levels[entry.key], entry.max)
          end
          rows[#rows + 1] = row
        end
      end
    else
      rows[1] = { "Lance d'abord un calibrage." }
    end
    fill(rows)
    for _, check in ipairs(checks) do check.Update() end
  end
end

local function BuildFreezes(page)
  local fill = Table(page, 0, 340, {
    { title = "Heure", width = 90 }, { title = "Durée", width = 80 }, { title = "Lieu", width = 130 },
    { title = "Cause probable", width = 250 },
  })
  Button(page, "Vider la liste", 0, -370, 140, function() ns.Monitor.Clear() ns.Refresh() end)
  return function()
    local rows, log = {}, ns.db.freezes
    for index = #log, 1, -1 do
      local entry = log[index]
      local context = ns.ContextById[entry.context]
      rows[#rows + 1] = {
        date("%d/%m %H:%M", entry.time),
        ("%.0f ms%s"):format(entry.ms, entry.count > 1 and " x" .. entry.count or ""),
        (context and context.label or "?") .. (entry.combat and ", combat" or ""),
        ns.Monitor.CauseText(entry),
      }
    end
    if #rows == 0 then rows[1] = { "Aucun", "", "", "Aucun freeze enregistré." } end
    fill(rows)
  end
end

local function BuildAddons(page)
  local fill = Table(page, 0, 340, {
    { title = "Addon", width = 260 }, { title = "Moyenne", width = 90 }, { title = "Pire image", width = 100 },
    { title = "Pics > 50 ms", width = 100 },
  })
  Button(page, "Actualiser", 0, -370, 140, function() ns.Refresh() end)
  return function()
    local report, rows = ns.Profiler.Report(), {}
    if not report then
      rows[1] = { "Mesure des addons indisponible." }
    else
      for index = 1, math.min(40, #report) do
        local row = report[index]
        local color = (row.average >= 1 or row.spikes > 0) and "|cffff5555" or row.average >= 0.3 and "|cffffcc33" or ""
        rows[index] = {
          row.title, ("%s%.2f ms%s"):format(color, row.average, color ~= "" and "|r" or ""),
          ("%.1f ms"):format(row.peak), ("%d"):format(row.spikes),
        }
      end
    end
    fill(rows)
  end
end

local PAGES = {
  { "Tableau de bord", BuildDashboard }, { "Profils", BuildProfiles },
  { "Freezes", BuildFreezes }, { "Addons", BuildAddons },
}

local function Select(index)
  activeTab = index
  for i, tab in ipairs(tabs) do
    tab.page:SetShown(i == index)
    tab.button:SetEnabled(i ~= index)
  end
  tabs[index].Update()
end

local function Create()
  window = CreateFrame("Frame", "optmiserFPSWindow", UIParent, "BasicFrameTemplateWithInset")
  window:SetSize(WIDTH, HEIGHT)
  window:SetPoint("CENTER")
  window:SetFrameStrata("HIGH")
  window:SetClampedToScreen(true)
  window:SetMovable(true)
  window:EnableMouse(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", window.StopMovingOrSizing)
  window:Hide()
  local title = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
  title:SetText("optmiserFPS")
  tinsert(UISpecialFrames, "optmiserFPSWindow") -- fermeture avec Échap
  for index, definition in ipairs(PAGES) do
    local page = CreateFrame("Frame", nil, window)
    page:SetPoint("TOPLEFT", 20, -68)
    page:SetPoint("BOTTOMRIGHT", -20, 12)
    tabs[index] = {
      page = page,
      button = Button(window, definition[1], 16 + (index - 1) * 146, -32, 142, function() Select(index) end),
      Update = definition[2](page),
    }
  end
end

function ns.RefreshMain()
  if window and window:IsShown() then tabs[activeTab].Update() end
end

function ns.OpenMain()
  if not window then Create() end
  window:Show()
  Select(activeTab)
end

function ns.ToggleMain()
  if window and window:IsShown() then window:Hide() else ns.OpenMain() end
end
