-- Temps processeur des addons, via le profileur intégré au jeu.
local addonName, ns = ...
local Profiler = {}
ns.Profiler = Profiler

local function Metric(name)
  return Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric[name]
end

function Profiler.Available()
  if not (C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Metric("LastTime")) then return false end
  if not C_AddOnProfiler.IsEnabled then return true end
  local ok, enabled = pcall(C_AddOnProfiler.IsEnabled)
  return ok and enabled and true or false
end

local function Query(name, metric)
  local id = Metric(metric)
  if not id then return 0 end
  local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, name, id)
  return ok and tonumber(value) or 0
end

local function ForEachLoaded(callback)
  for index = 1, C_AddOns.GetNumAddOns() do
    local name, title = C_AddOns.GetAddOnInfo(index)
    if name and C_AddOns.IsAddOnLoaded(index) then callback(name, title or name) end
  end
end

-- L'addon le plus lent sur la dernière image terminée, et le total de tous les addons.
function Profiler.LastFrame()
  if not Profiler.Available() then return nil end
  local worst, worstMs, total = nil, 0, 0
  ForEachLoaded(function(name)
    local ms = Query(name, "LastTime")
    total = total + ms
    if ms > worstMs then worst, worstMs = name, ms end
  end)
  return { name = worst, ms = worstMs, total = total }
end

function Profiler.Report()
  if not Profiler.Available() then return nil end
  local rows = {}
  ForEachLoaded(function(name, title)
    rows[#rows + 1] = {
      name = name, title = title, own = name == addonName,
      average = Query(name, "RecentAverageTime"),
      peak = Query(name, "PeakTime"),
      spikes = Query(name, "CountTimeOver50Ms"),
    }
  end)
  table.sort(rows, function(a, b)
    if a.average ~= b.average then return a.average > b.average end
    return a.name < b.name
  end)
  return rows
end
