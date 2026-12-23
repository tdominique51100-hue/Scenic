-- Lancer depuis la racine du dépôt : lua5.1 tests/run.lua
local out = print
local W = dofile("tests/wow.lua")
local tests, only = {}, arg and arg[1]
local function test(name, fn) tests[#tests + 1] = { name, fn } end
local function eq(a, b, m) if a ~= b then error((m or "") .. " attendu " .. tostring(b) .. ", obtenu " .. tostring(a), 2) end end
local function same(a, b)
  for k, v in pairs(a) do eq(b[k], v, k) end
  for k, v in pairs(b) do eq(a[k], v, k) end
end
local function start(o) W.Reset(o) return W.Load() end
local function calibrate(ns, quick)
  assert(ns.Calibration.Start(quick))
  assert(W.Run(400, function() return not ns.Calibration.IsRunning() end), "calibrage jamais fini")
  return ns.db.result
end

test("stats : moyenne, 1 % bas, pic isolé", function()
  local ns = start()
  local s = {} for i = 1, 100 do s[i] = 10 end s[50] = 110
  local r = ns.Stats.Summarize(s)
  eq(r.ms, 11) eq(r.lowMs, 110) eq(r.steadyMs, 10)
  eq(ns.Stats.Summarize({}), nil)
end)

test("solveur : gratuit jamais baissé, objectif tenu, impossible signalé", function()
  local ns = start()
  local m = { refMs = 20, costs = { graphicsShadowQuality = 6, graphicsSSAO = 3, graphicsGroundClutter = 0 } }
  local levels, ok = ns.Solver.Solve(m, 60, ns.ContextById.world)
  eq(ok, true) eq(levels.graphicsGroundClutter, 9)
  assert(ns.Solver.Predict(m, levels, ns.ContextById.world) <= 1000 / 60 * 0.92)
  local _, ok2 = ns.Solver.Solve(m, 240, ns.ContextById.world)
  eq(ok2, false)
end)

test("solveur : la baisse est répartie, pas concentrée", function()
  local ns = start()
  local m = { refMs = 18, costs = { graphicsShadowQuality = 4, graphicsSSAO = 4, graphicsComputeEffects = 4 } }
  local l = ns.Solver.Solve(m, 60, ns.ContextById.world)
  assert(l.graphicsShadowQuality > 0 and l.graphicsSSAO > 0 and l.graphicsComputeEffects > 0)
end)

test("CVars : absente, refusée, verrouillée", function()
  local ns = start({ cvars = { graphicsSSAO = false } })
  eq(ns.CVars.Set("graphicsSSAO", 1), false)
  eq(ns.CVars.Apply({ graphicsSSAO = 1 }), nil)
  W.refuse.vsync = true eq(ns.CVars.Set("vsync", 0), false)
  W.locked.maxFPS = true eq(ns.CVars.Set("maxFPS", 100), false)
end)

test("calibrage GPU : objectif tenu, réglages remis, rien appliqué", function()
  local ns = start({ gpu = 22, cpu = 4 })
  local before = W.Copy(W.cvars)
  local t = W.now
  local r = calibrate(ns)
  assert(W.now - t < 130, "trop long : " .. (W.now - t))
  same(W.cvars, before)
  eq(ns.db.active, false) eq(r.bottleneck, "gpu") eq(r.reached, true)
  assert(r.after.ms < r.before.ms)
  eq(r.profiles.world.levels.graphicsViewDistance, 9, "réglage CPU gratuit")
  assert(r.profiles.raid.levels.graphicsShadowQuality <= r.profiles.world.levels.graphicsShadowQuality)
end)

test("calibrage CPU : diagnostic, ombres intactes, pas de baisse de résolution", function()
  local ns = start({ gpu = 5, cpu = 20 })
  local r = calibrate(ns)
  eq(r.bottleneck, "cpu") eq(r.renderScale, 1)
  eq(r.profiles.world.levels.graphicsShadowQuality, 5)
  assert(r.profiles.world.levels.graphicsViewDistance < 9)
end)

test("calibrage : PC trop faible, signalé et résolution réduite", function()
  local ns = start({ gpu = 60, cpu = 5 })
  local r = calibrate(ns)
  eq(r.reached, false) assert(r.renderScale < 1 and r.renderScale >= 0.7)
end)

test("calibrage : FPS plafonnés par le pilote", function()
  local ns = start({ gpu = 3, cpu = 3, externalCap = 60 })
  local r = calibrate(ns)
  eq(r.flat, true) eq(r.profiles.world.levels.graphicsShadowQuality, 5)
end)

test("réglage rapide", function()
  local ns = start({ gpu = 22 })
  local before = W.Copy(W.cvars)
  local r = calibrate(ns, true)
  eq(r.quick, true) eq(r.reached, true) same(W.cvars, before)
end)

test("combat, chargement, déconnexion, mouvements : réglages remis", function()
  for _, case in ipairs({ "PLAYER_REGEN_DISABLED", "LOADING_SCREEN_ENABLED", "PLAYER_LOGOUT", "move" }) do
    local ns = start({ gpu = 22 })
    local before = W.Copy(W.cvars)
    ns.Calibration.Start(false) W.Run(20)
    assert(W.cvars.usemaxfps == "0")
    if case == "move" then for _ = 1, 13 do W.Fire("PLAYER_STARTED_MOVING") end else W.Fire(case) end
    eq(ns.Calibration.IsRunning(), false, case) same(W.cvars, before)
    eq(ns.db.calibrationSnapshot, nil) eq(ns.db.result, nil)
  end
end)

test("un mouvement relance la mesure sans la fausser", function()
  local ns = start({ gpu = 22 })
  ns.Calibration.Start(false) W.Run(3) W.Fire("PLAYER_STARTED_MOVING")
  assert(W.Run(300, function() return not ns.Calibration.IsRunning() end))
  eq(ns.db.result.reached, true)
end)

test("coupure en plein calibrage : récupération à la connexion", function()
  local ns = start({ gpu = 22 })
  local before = W.Copy(W.cvars)
  ns.Calibration.Start(false) W.Run(20)
  local db, dirty = ns.db, W.Copy(W.cvars)
  start({ db = db, cvars = dirty })
  same(W.cvars, before) eq(optmiserFPSDB.calibrationSnapshot, nil)
end)

test("calibrage refusé en combat et en instance", function()
  local ns = start()
  W.combat = true eq(ns.Calibration.Start(), false)
  W.combat, W.instance = false, "raid" eq(ns.Calibration.Start(), false)
  eq(W.writes, 0)
end)

test("appliquer puis restaurer : retour exact", function()
  local ns = start({ gpu = 22 })
  local before = W.Copy(W.cvars)
  calibrate(ns) eq(ns.Profiles.Activate(), true)
  eq(W.cvars.maxfps, "60") eq(W.cvars.usemaxfpsbk, "1") eq(W.cvars.shadowrt, "0")
  eq(W.cvars.raidgraphicsshadowquality, W.cvars.graphicsshadowquality)
  eq(ns.Profiles.Restore(), true) same(W.cvars, before) eq(ns.db.active, false)
end)

test("restauration partielle : la sauvegarde est gardée", function()
  local ns = start({ gpu = 22 })
  calibrate(ns) ns.Profiles.Activate()
  W.refuse.shadowRt = true eq(ns.Profiles.Restore(), false) assert(ns.db.backup)
  W.refuse.shadowRt = nil eq(ns.Profiles.Restore(), true) eq(ns.db.backup, nil)
end)

test("profil raid : reporté après le combat, retouche manuelle respectée", function()
  local ns = start({ gpu = 22 })
  calibrate(ns) ns.Profiles.Activate()
  W.cvars.graphicsssao = "1" W.Fire("ZONE_CHANGED_NEW_AREA") W.Run(3) eq(W.cvars.graphicsssao, "1")
  W.combat, W.instance, W.combatWrites = true, "raid", 0
  W.Fire("PLAYER_ENTERING_WORLD") W.Run(3) eq(ns.db.appliedContext, "world") eq(W.combatWrites, 0)
  W.combat = false W.Fire("PLAYER_REGEN_ENABLED") eq(ns.db.appliedContext, "raid")
  eq(W.cvars.raidgraphicsshadowquality, tostring(ns.db.result.profiles.raid.levels.graphicsShadowQuality))
end)

test("option décochée : la limite du joueur revient", function()
  local ns = start({ gpu = 22, cvars = { useMaxFPS = 0, maxFPS = 200 } })
  calibrate(ns) ns.Profiles.Activate() eq(W.cvars.usemaxfps, "1")
  ns.db.options.capForeground = false ns.Profiles.Update(true)
  eq(W.cvars.usemaxfps, "0") eq(W.cvars.maxfps, "200")
end)

test("freezes : cause addon, moteur, regroupement, chargement ignoré", function()
  local ns = start({ gpu = 10 })
  W.Frame(400) eq(#ns.db.freezes, 0, "période de chargement")
  W.Run(10)
  W.addons.Lourd = { [3] = 90 } W.Frame(120) W.Frame(80)
  eq(#ns.db.freezes, 1) eq(ns.db.freezes[1].cause, "addon") eq(ns.db.freezes[1].addon, "Lourd") eq(ns.db.freezes[1].count, 2)
  W.addons = {} W.Run(3) W.Frame(200)
  eq(#ns.db.freezes, 2) eq(ns.db.freezes[2].cause, "engine")
end)

test("freezes : une baisse durable des FPS n'est pas une suite de freezes", function()
  local ns = start({ gpu = 10 })
  W.Run(10) for _ = 1, 600 do W.Frame(66) end
  assert(#ns.db.freezes <= 2, #ns.db.freezes)
end)

test("profileur absent, événement inconnu, pas de carte annoncée", function()
  local ns = start({ noProfiler = true, unknownEvents = { PLAYER_STARTED_TURNING = true }, adapters = {} })
  W.Run(10) W.Frame(200) eq(#ns.db.freezes, 1) eq(ns.Profiler.Report(), nil)
  ns.OpenMain()
end)

test("PC portable : puce économe détectée", function()
  local ns = start({ adapters = { { name = "iGPU", isLowPower = true }, { name = "RTX", isLowPower = false } }, cvars = { gxAdapter = "iGPU" } })
  eq(ns.Hardware.Read().betterGpu, "RTX")
end)

test("données sauvegardées abîmées ou anciennes", function()
  for _, db in ipairs({ "x", {}, { result = 3, active = true, options = 1, freezes = false },
    { result = { model = { refMs = 9, costs = {} }, target = 60, before = {}, after = {} }, active = true },
    { result = { model = { refMs = 9, costs = { graphicsSSAO = "x" } }, target = 60, before = {}, after = {} }, active = true } }) do
    local ns = start({ db = db })
    eq(ns.db.active, false) eq(ns.db.result, nil) eq(ns.db.target, 60) ns.OpenMain()
  end
end)

test("interface : tous les onglets, avant, pendant et après un calibrage", function()
  local ns = start({ gpu = 22 })
  W.addons.Lourd = { [1] = 2, [4] = 90, [8] = 3 }
  local function visit()
    for _, f in ipairs(W.Copy(W.frames)) do
      if f.text_ == "Profils" or f.text_ == "Freezes" or f.text_ == "Addons" or f.text_ == "Tableau de bord" then f.scripts.OnClick(f) end
    end
  end
  W.Slash("") visit()
  ns.Calibration.Start(false) W.Run(8) visit()
  W.Run(400, function() return not ns.Calibration.IsRunning() end) W.Run(10) W.Frame(300) visit()
  local seen
  for _, t in pairs(W.texts) do if t:find("Après :", 1, true) then seen = true end end
  assert(seen, "résultat absent de la fenêtre")
end)

test("commandes", function()
  local ns = start({ gpu = 22 })
  W.Slash("cible 144") eq(ns.db.target, 144)
  W.Slash("CIBLE abc") eq(ns.db.target, 144)
  W.Slash("n'importe quoi") assert(W.Said("/ofps rapide"))
  W.Slash("restaurer") assert(W.Said("Aucune sauvegarde"))
  W.Slash("appliquer") assert(W.Said("Lance d'abord"))
  W.Slash("hud") eq(ns.db.hud.shown, false) W.Slash("minicarte") eq(ns.db.minimap.shown, false)
  W.Slash("calibrer") assert(ns.Calibration.IsRunning()) W.Slash("stop") eq(ns.Calibration.IsRunning(), false)
end)

local function pc(o)
  local p = { cpu = "Test CPU", cores = 8, threads = 16, ramGB = 32, ramModules = 2, ramRated = 6000, ramActual = 6000 }
  for k, v in pairs(o or {}) do p[k] = v end
  return p
end
local function go(map) W.map = map W.Fire("ZONE_CHANGED_NEW_AREA") W.Run(3) end

test("capitale : entrée, quartier, sortie, taxi", function()
  local ns = start({ gpu = 22 })
  calibrate(ns) ns.Profiles.Activate() eq(ns.db.appliedContext, "world")
  go(85) eq(ns.db.appliedContext, "city")
  eq(W.cvars.graphicsshadowquality, tostring(ns.db.result.profiles.city.levels.graphicsShadowQuality))
  go(86) eq(ns.db.appliedContext, "city") go(1) eq(ns.db.appliedContext, "world")
  W.taxi = true go(2393) eq(ns.db.appliedContext, "world")
  W.taxi = false W.Fire("PLAYER_CONTROL_GAINED") W.Run(3) eq(ns.db.appliedContext, "city")
end)

test("gouffre : reconnu, distinct du scénario, difficulté connue en retard", function()
  local ns = start({ gpu = 22 })
  calibrate(ns) ns.Profiles.Activate()
  W.instance, W.difficulty = "scenario", 0 W.Fire("PLAYER_ENTERING_WORLD") W.Run(3) eq(ns.db.appliedContext, "dungeon")
  W.difficulty = 208 W.Fire("PLAYER_DIFFICULTY_CHANGED") W.Run(3) eq(ns.db.appliedContext, "delve")
  eq(W.cvars.graphicsshadowquality, tostring(ns.db.result.profiles.delve.levels.graphicsShadowQuality))
  W.instance, W.difficulty = "none", 0 W.Fire("PLAYER_ENTERING_WORLD") W.Run(3) eq(ns.db.appliedContext, "world")
end)

test("capitale : /ofps capitale ajoute et retire une zone", function()
  local ns = start({ gpu = 22 })
  calibrate(ns) ns.Profiles.Activate()
  W.Slash("capitale") eq(ns.db.appliedContext, "city") W.Slash("capitale") eq(ns.db.appliedContext, "world")
  go(86) W.Slash("capitale") eq(ns.db.appliedContext, "world") W.Slash("capitale") eq(ns.db.appliedContext, "city")
  W.map = nil eq(ns.Profiles.CurrentContext(), "world") W.Slash("capitale")
end)

test("PC relevé : limites et conseils", function()
  W.pc = pc() local ns = start()
  eq(ns.Hardware.Limits().crowdFactor, 1) eq(#ns.Hardware.Advice(), 0)
  W.pc = pc({ cores = 4, ramGB = 8, ramModules = 1, ramActual = 4800 }) ns = start()
  assert(ns.Hardware.Limits().crowdFactor < 0.9) eq(ns.Hardware.Limits().maxLevels.graphicsViewDistance, 5)
  eq(#ns.Hardware.Advice(), 3)
  W.pc = pc({ ramRated = 0, ramActual = 0, ramModules = 0, ramGB = 16, cores = 0 }) ns = start()
  eq(#ns.Hardware.Advice(), 0) eq(ns.Hardware.Limits().crowdFactor, 1)
  W.pc = { cpu = "x" } ns = start() eq(ns.Hardware.PC(), nil) ns.OpenMain()
end)

test("PC juste : plafonds RAM tenus, plus de marge en raid mais pas en monde", function()
  local ns = start({ gpu = 22 }) local strong = calibrate(ns)
  W.pc = pc({ cores = 4, ramGB = 8 }) ns = start({ gpu = 22 }) local weak = calibrate(ns)
  eq(weak.profiles.world.levels.graphicsViewDistance, 5)
  eq(ns.Solver.Budget(60, ns.ContextById.world, ns.Hardware.Limits()), ns.Solver.Budget(60, ns.ContextById.world))
  assert(ns.Solver.Budget(60, ns.ContextById.raid, ns.Hardware.Limits()) < ns.Solver.Budget(60, ns.ContextById.raid))
  eq(strong.profiles.world.levels.graphicsViewDistance, 9) ns.OpenMain()
end)

test("anciennes données : calibrage gardé, nouveaux profils ajoutés", function()
  local ns = start({ gpu = 22 }) calibrate(ns) ns.Profiles.Activate()
  local db = ns.db db.result.profiles.city = nil db.result.profiles.delve = nil db.cities = nil
  local cvars = W.Copy(W.cvars)
  ns = start({ gpu = 22, db = db, cvars = cvars })
  eq(ns.db.active, true) assert(ns.db.result.profiles.city and ns.db.result.profiles.delve) W.Run(3) eq(ns.db.appliedContext, "world")
end)

test("nouveau relevé du PC : profils recalculés au /reload", function()
  local ns = start({ gpu = 22 }) calibrate(ns) ns.Profiles.Activate()
  eq(W.cvars.graphicsviewdistance, "9")
  local db, cvars = ns.db, W.Copy(W.cvars)
  W.pc = pc({ ramGB = 8 }) start({ gpu = 22, db = db, cvars = cvars }) W.Run(3)
  eq(W.cvars.graphicsviewdistance, "5")
end)

local failed = 0
for _, t in ipairs(tests) do
  if not only or t[1]:find(only, 1, true) then
    local ok, err = xpcall(t[2], debug.traceback)
    if ok then out("ok     " .. t[1]) else failed = failed + 1 out("ECHEC  " .. t[1] .. "\n" .. err) end
  end
end
out(("%d tests, %d échec(s)"):format(#tests, failed))
os.exit(failed == 0 and 0 or 1)
