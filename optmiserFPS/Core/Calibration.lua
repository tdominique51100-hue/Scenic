-- Mesure le coût réel de chaque réglage sur ce PC. Le scénario est une coroutine :
-- elle demande une mesure, et OnFrame la reprend quand la mesure est finie.
local _, ns = ...
local Calibration = {}
ns.Calibration = Calibration

local SETTLE = 2.0        -- secondes laissées au jeu après un changement
local MEASURE = 3.0
local MAX_RESTARTS = 12
local MAX_ROUNDS = 5
local MIN_RENDER_SCALE = 0.7

local run -- état du calibrage en cours

function Calibration.IsRunning() return run ~= nil end

function Calibration.Progress()
  if run then return math.min(1, run.done / run.total), run.label end
end

local function Measure(label, values)
  run.label = label
  ns.CVars.Apply(values)
  return coroutine.yield()
end

local function ReadLevels()
  local levels = {}
  for _, entry in ipairs(ns.Catalog) do
    if ns.CVars.CanWrite(entry.key) then levels[entry.key] = ns.CVars.GetNumber(entry.key) end
  end
  return levels
end

-- Compare avec une image rendue en deux fois moins de lignes : seule la carte graphique en profite.
local function FindBottleneck(fullMs, halfMs)
  local gain = 1 - halfMs / fullMs
  if gain > 0.15 then return "gpu" elseif gain > 0.05 then return "both" end
  return "cpu"
end

local function MeasureCosts(before, current, scale)
  local model = { costs = {} }
  local top = {}
  for _, entry in ipairs(ns.Catalog) do
    if current[entry.key] then top[entry.key] = entry.max end
  end
  local function Reference()
    local values = ns.CVars.FromLevels(top)
    values.renderScale = scale
    return Measure("Référence : tout au maximum", values).ms
  end

  local reference = Reference()
  local references, lowest, sinceReference = { reference }, reference, 0
  for _, entry in ipairs(ns.Catalog) do
    if top[entry.key] and entry.measured then
      -- La scène évolue (heure, joueurs) : la référence est reprise régulièrement.
      if sinceReference == 4 then
        reference, sinceReference = Reference(), 0
        references[#references + 1] = reference
      end
      local ms = Measure("Mesure : " .. entry.label,
        { [entry.key] = entry.min, [entry.raid] = entry.min }).ms
      lowest = math.min(lowest, ms)
      ns.CVars.Apply({ [entry.key] = entry.max, [entry.raid] = entry.max })
      model.costs[entry.key] = math.max(0, reference - ms)
      sinceReference = sinceReference + 1
    end
  end
  local total = 0
  for _, value in ipairs(references) do total = total + value end
  model.refMs = total / #references
  for _, entry in ipairs(ns.Catalog) do
    if top[entry.key] and not entry.measured then model.costs[entry.key] = entry.prior * model.refMs end
  end
  -- Aucun réglage, même combiné, ne change rien : plafond externe ou processeur saturé.
  local flat = (model.refMs - lowest) / model.refMs < 0.02
    and math.abs(model.refMs - before.ms) / model.refMs < 0.02
  return model, flat
end

local function Scenario(quick)
  local base = {}
  for _, name in ipairs(ns.Limiters) do base[name] = 0 end
  local current = ReadLevels()
  if not next(current) then error("aucun réglage graphique modifiable", 0) end

  local before = Measure("Mesure de tes réglages actuels", base)
  local originalScale = ns.CVars.GetNumber("renderScale")
  local scale = originalScale and math.min(1, originalScale)
  local bottleneck
  if originalScale then
    local half = Measure("Recherche du composant qui limite", { renderScale = math.max(0.34, originalScale * 0.5) })
    bottleneck = FindBottleneck(before.ms, half.ms)
  end

  local fixes = {}
  for _, fix in ipairs(ns.Fixes) do fixes[fix.key] = fix.value end
  fixes.renderScale = scale
  local clean = Measure("Mesure sans ray tracing ni MSAA", fixes)

  local model, flat
  if quick then
    model = ns.Solver.Estimate(clean.ms, current)
  else
    model, flat = MeasureCosts(before, current, scale)
  end

  -- Vérification sur le vrai profil, avec correction du modèle tant que l'objectif est manqué.
  local target, world, limits = ns.db.target, ns.ContextById.world, ns.Hardware.Limits()
  local budget = ns.Solver.Budget(target, world, limits)
  local after, previous
  for round = 1, MAX_ROUNDS do
    local levels = ns.Solver.Solve(model, target, world, limits)
    local same = previous ~= nil
    for key, level in pairs(levels) do
      if not previous or previous[key] ~= level then same = false end
    end
    if same then
      -- Plus rien à gagner sur les réglages : reste la résolution, si la carte graphique limite.
      if not scale or bottleneck == "cpu" or scale <= MIN_RENDER_SCALE + 0.001 then break end
      scale = math.max(MIN_RENDER_SCALE, scale - 0.1)
    end
    previous = levels
    local values = ns.CVars.FromLevels(levels)
    values.renderScale = scale
    after = Measure(("Vérification du profil (%d)"):format(round), values)
    if after.ms <= budget * 1.03 then break end
    -- L'écart entre prévu et mesuré est ajouté à la partie fixe du temps d'image.
    local missing = after.ms - ns.Solver.Predict(model, levels, world)
    model.refMs = math.max(0.1, model.refMs + missing)
  end

  return {
    model = model, target = target, renderScale = scale, bottleneck = bottleneck, flat = flat or false,
    quick = quick or false, before = before, after = after, reached = after.ms <= 1000 / target * 1.02,
    profiles = ns.Profiles.Build(model, target), date = time(),
  }
end

-- Remet les réglages d'avant le calibrage. La copie n'est effacée que si tout est revenu.
function Calibration.Recover()
  local snapshot = ns.db.calibrationSnapshot
  if not snapshot then return end
  ns.Monitor.Mute(4)
  if not ns.CVars.Apply(snapshot) then ns.db.calibrationSnapshot = nil end
end

local function Finish()
  run = nil
  Calibration.Recover()
  -- La zone a pu changer pendant la mesure.
  ns.Profiles.Update()
  ns.Refresh()
end

function Calibration.Cancel(message)
  if not run then return end
  Finish()
  if message then ns.Print(message) end
end

local function Resume(value)
  local thread = run.thread
  local ok, result = coroutine.resume(thread, value)
  if not ok then
    Calibration.Cancel("Calibrage interrompu : " .. tostring(result))
  elseif coroutine.status(thread) == "dead" then
    ns.db.result = result
    Finish()
    ns.Print(("Calibrage terminé : %.0f FPS avant, %.0f après. Ouvre /ofps puis clique sur Appliquer.")
      :format(ns.Stats.Fps(result.before.ms), ns.Stats.Fps(result.after.ms)))
    ns.OpenMain()
  else
    run.phase, run.elapsed, run.count = "settle", 0, 0
    ns.Refresh()
  end
end

function Calibration.Start(quick)
  if run then return false end
  if InCombatLockdown() then
    ns.Print("Impossible en combat.")
    return false
  end
  if IsInInstance() then
    ns.Print("Lance le calibrage hors instance, dans un endroit calme.")
    return false
  end
  -- Une copie laissée par un arrêt brutal est plus fiable que l'état actuel.
  Calibration.Recover()
  if ns.db.calibrationSnapshot then
    ns.Print("Les réglages du calibrage précédent n'ont pas pu être remis. Réessaie dans un instant.")
    return false
  end
  ns.db.calibrationSnapshot = ns.CVars.Snapshot()
  local measured = 0
  for _, entry in ipairs(ns.Catalog) do if entry.measured then measured = measured + 1 end end
  run = {
    samples = {}, count = 0, elapsed = 0, done = 0, restarts = 0,
    total = quick and 5 or measured + 7,
    thread = coroutine.create(function() return Scenario(quick) end),
  }
  ns.Print("Calibrage lancé : ne bouge ni ton personnage ni la caméra, et reste sur la fenêtre du jeu.")
  Resume()
  return true
end

function Calibration.OnFrame(ms)
  if not run then return end
  run.elapsed = run.elapsed + ms / 1000
  if run.phase == "settle" then
    if run.elapsed >= SETTLE then run.phase, run.elapsed, run.count = "measure", 0, 0 end
    return
  end
  run.count = run.count + 1
  run.samples[run.count] = ms
  if run.elapsed >= MEASURE and run.count >= 20 then
    run.done = run.done + 1
    local summary = ns.Stats.Summarize(run.samples, run.count)
    summary.ms = summary.steadyMs
    Resume(summary)
  end
end

function Calibration.OnMovement()
  if not run then return end
  run.restarts = run.restarts + 1
  if run.restarts > MAX_RESTARTS then
    Calibration.Cancel("Calibrage arrêté : trop de mouvements. Tes réglages sont remis.")
  else
    run.phase, run.elapsed, run.count = "settle", 0, 0
  end
end
