-- Ce que le jeu accepte de dire du matériel. Le processeur et la RAM n'en font pas partie.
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

function Hardware.GpuText(info)
  if info.gpu then return info.gpu.name end
  if #info.adapters == 0 then return "non communiquée par le jeu" end
  local names = {}
  for i, adapter in ipairs(info.adapters) do names[i] = adapter.name end
  return table.concat(names, " / ") .. " (choix automatique)"
end
