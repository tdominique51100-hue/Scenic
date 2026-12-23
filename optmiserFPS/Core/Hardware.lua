-- Ce que le jeu dit du matériel, complété par Materiel.lua (script Windows) pour le processeur et la RAM.
local _, ns = ...
local Hardware = {}
ns.Hardware = Hardware

local function Adapters()
  if not (C_VideoOptions and C_VideoOptions.GetGxAdapterInfo) then return {} end
  local ok, adapters = pcall(C_VideoOptions.GetGxAdapterInfo)
  return ok and type(adapters) == "table" and adapters or {}
end

function Hardware.Read()
  local info = { adapters = {} }
  for _, adapter in ipairs(Adapters()) do
    if type(adapter) == "table" and adapter.name then
      info.adapters[#info.adapters + 1] = { name = adapter.name, lowPower = adapter.isLowPower and true or false }
    end
  end
  local chosen = ns.CVars.Get("gxAdapter")
  for _, adapter in ipairs(info.adapters) do
    if adapter.name == chosen then info.gpu = adapter end
  end
  if not info.gpu and #info.adapters == 1 then info.gpu = info.adapters[1] end
  -- PC portable : le jeu tourne sur la puce économe alors qu'une vraie carte est présente.
  if info.gpu and info.gpu.lowPower then
    for _, adapter in ipairs(info.adapters) do
      if not adapter.lowPower then info.betterGpu = adapter.name end
    end
  end
  if GetPhysicalScreenSize then info.width, info.height = GetPhysicalScreenSize() end
  info.api = ns.CVars.Get("gxApi")
  info.renderScale = ns.CVars.GetNumber("renderScale")
  return info
end

-- Données du script Windows, ou nil si elles manquent ou sont abîmées.
function Hardware.PC()
  local pc = ns.PC
  if type(pc) ~= "table" or type(pc.cpu) ~= "string" then return nil end
  for _, key in ipairs({ "cores", "threads", "ramGB", "ramModules", "ramRated", "ramActual" }) do
    if type(pc[key]) ~= "number" then return nil end
  end
  return pc
end

-- Ce que le processeur et la RAM imposent aux profils.
--   crowdFactor : part du budget gardée dans les contenus à plusieurs
--   maxLevels   : plafonds de réglages qui chargent beaucoup de données en mémoire
function Hardware.Limits()
  local limits = { crowdFactor = 1, maxLevels = {} }
  local pc = Hardware.PC()
  if not pc then return limits end
  if pc.cores > 0 and pc.cores <= 4 then limits.crowdFactor = limits.crowdFactor * 0.88 end
  if pc.ramModules == 1 then limits.crowdFactor = limits.crowdFactor * 0.94 end
  if pc.ramGB > 0 and pc.ramGB < 12 then
    limits.maxLevels = { graphicsViewDistance = 5, graphicsEnvironmentDetail = 5, graphicsGroundClutter = 5 }
  elseif pc.ramGB > 0 and pc.ramGB < 16 then
    limits.maxLevels = { graphicsViewDistance = 7, graphicsEnvironmentDetail = 7 }
  end
  return limits
end

-- Conseils sur ce que l'addon ne peut pas corriger lui-même.
function Hardware.Advice()
  local advice, pc = {}, Hardware.PC()
  if not pc then return advice end
  if pc.ramGB > 0 and pc.ramGB < 16 then
    advice[#advice + 1] = "Moins de 16 Go de RAM : ferme navigateur et lanceurs pendant le jeu."
  end
  if pc.ramModules == 1 then
    advice[#advice + 1] = "Une seule barrette détectée : deux barrettes identiques aident souvent le processeur."
  end
  if pc.ramActual > 0 and pc.ramRated > pc.ramActual * 1.05 then
    advice[#advice + 1] = ("RAM à %d MT/s au lieu de %d : le profil XMP ou EXPO du BIOS semble désactivé.")
      :format(pc.ramActual, pc.ramRated)
  end
  return advice
end

function Hardware.GpuText(info)
  if info.gpu then return info.gpu.name end
  if #info.adapters == 0 then return "non communiquée par le jeu" end
  local names = {}
  for i, adapter in ipairs(info.adapters) do names[i] = adapter.name end
  return table.concat(names, " / ") .. " (choix automatique)"
end
