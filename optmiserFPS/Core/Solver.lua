-- Choisit les niveaux de réglage à partir d'un modèle mesuré. Aucune dépendance au jeu.
-- model = { refMs = temps d'image avec tout au maximum, costs = { [cvar] = ms entre max et min } }
local _, ns = ...
local Solver = {}
ns.Solver = Solver

-- En dessous de ce seuil, l'écart mesuré n'est que du bruit.
function Solver.Noise(refMs)
  return math.max(0.05, refMs * 0.01)
end

function Solver.Budget(target, context, limits)
  local factor = limits and context.crowded and limits.crowdFactor or 1
  return 1000 / target * context.share * factor
end

local function CostOf(model, entry, context)
  return (model.costs[entry.key] or 0) * (context.load[entry.key] or 1)
end

function Solver.Predict(model, levels, context)
  local ms = model.refMs
  for _, entry in ipairs(ns.Catalog) do
    if model.costs[entry.key] then
      local cost = CostOf(model, entry, context)
      local lowered = (entry.max - levels[entry.key]) / (entry.max - entry.min)
      ms = ms + (cost - model.costs[entry.key]) - cost * lowered
    end
  end
  return ms
end

-- Part du maximum et baisse, cran par cran, le réglage qui rend le plus de temps pour
-- la plus petite perte visuelle. limits (facultatif) vient de Hardware.Limits.
-- Renvoie les niveaux et vrai si l'objectif est tenu.
function Solver.Solve(model, target, context, limits)
  local levels = {}
  for _, entry in ipairs(ns.Catalog) do
    if model.costs[entry.key] then
      levels[entry.key] = math.min(entry.max, limits and limits.maxLevels[entry.key] or entry.max)
    end
  end
  local budget = Solver.Budget(target, context, limits)
  local noise = Solver.Noise(model.refMs)
  while Solver.Predict(model, levels, context) > budget do
    local best, bestScore
    for _, entry in ipairs(ns.Catalog) do
      local level = levels[entry.key]
      local cost = CostOf(model, entry, context)
      if level and level > entry.min and cost > noise then
        local steps = entry.max - entry.min
        local dropped = entry.max - level
        -- Chaque cran perdu se voit plus que le précédent : la baisse se répartit.
        local loss = entry.weight * (2 * dropped + 1) / (steps * steps)
        local score = (cost / steps) / loss
        if not bestScore or score > bestScore then best, bestScore = entry, score end
      end
    end
    if not best then return levels, false end
    levels[best.key] = levels[best.key] - 1
  end
  return levels, true
end

-- Modèle sans calibrage complet : déduit du temps d'image actuel et des coûts estimés.
function Solver.Estimate(currentMs, currentLevels)
  local share = 1
  for _, entry in ipairs(ns.Catalog) do
    local level = currentLevels[entry.key]
    if level then
      level = math.min(entry.max, math.max(entry.min, level))
      share = share - entry.prior * (entry.max - level) / (entry.max - entry.min)
    end
  end
  local model = { refMs = currentMs / share, costs = {} }
  for _, entry in ipairs(ns.Catalog) do
    if currentLevels[entry.key] then model.costs[entry.key] = entry.prior * model.refMs end
  end
  return model
end
