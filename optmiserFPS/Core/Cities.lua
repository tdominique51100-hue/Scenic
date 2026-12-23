-- Reconnaît les capitales par leur identifiant de carte. Le joueur peut corriger la liste.
local _, ns = ...
local Cities = {}
ns.Cities = Cities

local KNOWN = {
  [84] = true, [85] = true,                               -- Hurlevent, Orgrimmar
  [87] = true, [88] = true, [89] = true, [90] = true,     -- Forgefer, Pitons-du-Tonnerre, Darnassus, Fossoyeuse
  [103] = true, [110] = true,                             -- Exodar, ancienne Lune-d'argent
  [111] = true, [125] = true, [627] = true,               -- Shattrath, Dalaran (deux versions)
  [1161] = true, [1165] = true,                           -- Boralus, Dazar'alor
  [1670] = true, [1671] = true,                           -- Oribos
  [2112] = true, [2339] = true, [2393] = true,            -- Valdrakken, Dornogal, Lune-d'argent
}

local function CurrentMap()
  local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
  return ok and id or nil
end

local function IsCity(id)
  local choice = ns.db.cities[id]
  if choice ~= nil then return choice end
  return KNOWN[id] or false
end

-- Remonte aux cartes parentes : un quartier ou un étage compte comme sa ville.
function Cities.IsInCity()
  local id = CurrentMap()
  for _ = 1, 5 do
    if not id or id == 0 then return false end
    if ns.db.cities[id] == false then return false end
    if IsCity(id) then return true end
    local ok, info = pcall(C_Map.GetMapInfo, id)
    id = ok and info and info.parentMapID
  end
  return false
end

-- Ajoute ou retire la carte actuelle de la liste.
function Cities.ToggleCurrent()
  local id = CurrentMap()
  if not id or IsInInstance() then
    ns.Print("Cette zone ne peut pas être marquée comme capitale.")
    return
  end
  local city = not Cities.IsInCity()
  ns.db.cities[id] = city
  local ok, info = pcall(C_Map.GetMapInfo, id)
  local name = ok and info and info.name or ("carte " .. id)
  ns.Print(city and (name .. " utilise maintenant le profil Capitale.")
    or (name .. " n'utilise plus le profil Capitale."))
  ns.Profiles.Update()
end
