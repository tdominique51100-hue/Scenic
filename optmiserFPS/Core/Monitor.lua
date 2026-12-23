-- Surveille le temps d'image, compte les freezes et cherche leur cause.
local _, ns = ...
local Monitor = { muteUntil = 0 }
ns.Monitor = Monitor

local WINDOW = 600          -- images gardées pour l'affichage
local MIN_FREEZE_MS = 50
local FREEZE_RATIO = 2.5
local MAX_LOG = 100
local MERGE_SECONDS = 1     -- plusieurs images lentes de suite forment un seul freeze

local ring, position, filled = {}, 0, 0
local average, lastMemory, memoryAge, lastEntry, lastFreezeAt

function Monitor.Mute(seconds)
  Monitor.muteUntil = math.max(Monitor.muteUntil, GetTime() + seconds)
end

local function FindCause(ms)
  local memory = collectgarbage("count")
  local freed = lastMemory and (lastMemory - memory) or 0
  lastMemory = memory
  local addons = ns.Profiler.LastFrame()
  if addons and addons.name and addons.ms >= ms * 0.4 then
    return "addon", addons.name, addons.ms
  elseif addons and addons.total >= ms * 0.5 then
    return "addons", nil, addons.total
  elseif freed > 5 * 1024 then
    return "memory"
  end
  return "engine"
end

local function Record(now, ms)
  if lastEntry and now - lastFreezeAt <= MERGE_SECONDS then
    lastEntry.count = lastEntry.count + 1
    lastEntry.ms = math.max(lastEntry.ms, ms)
    lastFreezeAt = now
    return
  end
  local cause, addon, addonMs = FindCause(ms)
  lastEntry = {
    time = time(), ms = ms, count = 1, cause = cause, addon = addon, addonMs = addonMs,
    combat = InCombatLockdown() and true or false, context = ns.Profiles.CurrentContext(),
  }
  lastFreezeAt = now
  local log = ns.db.freezes
  log[#log + 1] = lastEntry
  if #log > MAX_LOG then table.remove(log, 1) end
end

function Monitor.OnFrame(now, ms)
  position = position % WINDOW + 1
  ring[position] = ms
  if filled < WINDOW then filled = filled + 1 end

  average = average or ms
  local threshold = math.max(MIN_FREEZE_MS, average * FREEZE_RATIO)
  -- Un pic ne fait presque pas bouger la moyenne ; une vraie baisse durable, si.
  average = average + (math.min(ms, average * 4) - average) * 0.05

  if ms > threshold and now >= Monitor.muteUntil and not ns.Calibration.IsRunning() then
    Record(now, ms)
  end

  if not memoryAge or now - memoryAge > 0.5 then
    memoryAge, lastMemory = now, collectgarbage("count")
  end
end

function Monitor.Current()
  return ns.Stats.Summarize(ring, filled)
end

function Monitor.Clear()
  wipe(ns.db.freezes)
  lastEntry = nil
end

function Monitor.CauseText(entry)
  if entry.cause == "addon" then
    return ("Addon %s (%.0f ms)"):format(entry.addon or "?", entry.addonMs or 0)
  elseif entry.cause == "addons" then
    return ("Plusieurs addons (%.0f ms)"):format(entry.addonMs or 0)
  elseif entry.cause == "memory" then
    return "Nettoyage de la mémoire des addons"
  end
  return "Jeu, disque, pilote ou Windows"
end
