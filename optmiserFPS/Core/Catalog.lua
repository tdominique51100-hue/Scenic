-- Réglages gérés par l'addon.
--   min / max  : niveaux autorisés (min n'est pas toujours 0, pour garder les effets utiles au jeu)
--   weight     : importance visuelle
--   prior      : part estimée du temps d'image entre min et max, utilisée sans mesure
--   measured   : false quand une scène calme ne permet pas de mesurer le coût
--   raid       : variante utilisée par le jeu en raid et en champ de bataille
local _, ns = ...

ns.Catalog = {
  { key = "graphicsShadowQuality", raid = "raidGraphicsShadowQuality", label = "Ombres",
    min = 0, max = 5, weight = 6, prior = 0.17, measured = true },
  { key = "graphicsViewDistance", raid = "raidGraphicsViewDistance", label = "Distance d'affichage",
    min = 2, max = 9, weight = 7, prior = 0.10, measured = true },
  { key = "graphicsEnvironmentDetail", raid = "raidGraphicsEnvironmentDetail", label = "Détails de l'environnement",
    min = 1, max = 9, weight = 5, prior = 0.08, measured = true },
  { key = "graphicsComputeEffects", raid = "raidGraphicsComputeEffects", label = "Effets de calcul",
    min = 0, max = 4, weight = 3, prior = 0.09, measured = true },
  { key = "graphicsSSAO", raid = "raidGraphicsSSAO", label = "Occlusion ambiante (SSAO)",
    min = 0, max = 4, weight = 4, prior = 0.07, measured = true },
  { key = "graphicsLiquidDetail", raid = "raidGraphicsLiquidDetail", label = "Détails des liquides",
    min = 0, max = 3, weight = 3, prior = 0.04, measured = true },
  { key = "graphicsGroundClutter", raid = "raidGraphicsGroundClutter", label = "Végétation au sol",
    min = 0, max = 9, weight = 3, prior = 0.04, measured = true },
  { key = "graphicsDepthEffects", raid = "raidGraphicsDepthEffects", label = "Effets de profondeur",
    min = 0, max = 3, weight = 2, prior = 0.03, measured = true },
  { key = "graphicsParticleDensity", raid = "raidGraphicsParticleDensity", label = "Densité des particules",
    min = 2, max = 5, weight = 4, prior = 0.05, measured = false },
  { key = "weatherDensity", raid = "RAIDweatherDensity", label = "Densité de la météo",
    min = 0, max = 3, weight = 1, prior = 0.02, measured = false },
}

-- Très coûteux pour un gain visuel faible : toujours coupés dans les profils.
ns.Fixes = {
  { key = "shadowRt", value = "0", label = "Ombres en ray tracing" },
  { key = "MSAAQuality", value = "0", label = "Anticrénelage multi-échantillon (MSAA)" },
}

-- Limiteurs levés pendant une mesure, sinon tous les réglages sembleraient gratuits.
ns.Limiters = { "useMaxFPS", "useMaxFPSBk", "useTargetFPS", "vsync" }

-- share : part du temps d'image visé que la scène calme peut occuper. Le reste absorbe les combats.
-- crowded : contenu à plusieurs, où un processeur ou une RAM justes demandent plus de marge.
-- load  : surcoût des réglages dont la charge dépend du nombre de joueurs.
ns.Contexts = {
  { id = "world",   label = "Monde",  share = 0.92, load = {} },
  { id = "city",    label = "Capitale", share = 0.75, crowded = true,
    load = { graphicsParticleDensity = 1.2, graphicsShadowQuality = 1.2 } },
  -- Un à cinq joueurs, mais des combats plus chargés qu'en extérieur.
  { id = "delve",   label = "Gouffre", share = 0.85, load = { graphicsParticleDensity = 1.3 } },
  { id = "dungeon", label = "Donjon", share = 0.80, crowded = true, load = { graphicsParticleDensity = 1.5 } },
  { id = "raid",    label = "Raid",   share = 0.62, crowded = true,
    load = { graphicsParticleDensity = 3, graphicsShadowQuality = 1.3 } },
  { id = "pvp",     label = "JcJ",    share = 0.65, crowded = true,
    load = { graphicsParticleDensity = 2.5, graphicsShadowQuality = 1.3 } },
}

ns.ContextById = {}
for _, context in ipairs(ns.Contexts) do ns.ContextById[context.id] = context end
