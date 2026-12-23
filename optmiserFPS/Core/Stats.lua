-- Calculs sur des temps d'image en millisecondes. Aucune dépendance au jeu.
local _, ns = ...
local Stats = {}
ns.Stats = Stats

local scratch = {}

-- ms : moyenne ; lowMs : moyenne du 1 % d'images les plus lentes ;
-- steadyMs : moyenne sans les 5 % les plus lentes, insensible à un pic isolé.
function Stats.Summarize(samples, count)
  count = count or #samples
  if count == 0 then return nil end
  local total = 0
  for i = 1, count do
    scratch[i] = samples[i]
    total = total + samples[i]
  end
  for i = #scratch, count + 1, -1 do scratch[i] = nil end
  table.sort(scratch)
  local worst = math.max(1, math.floor(count * 0.01 + 0.5))
  local slow = 0
  for i = count - worst + 1, count do slow = slow + scratch[i] end
  local kept, steady = math.max(1, math.floor(count * 0.95)), 0
  for i = 1, kept do steady = steady + scratch[i] end
  return { ms = total / count, steadyMs = steady / kept, lowMs = slow / worst, count = count }
end

function Stats.Fps(ms)
  if not ms or ms <= 0 then return 0 end
  return 1000 / ms
end
