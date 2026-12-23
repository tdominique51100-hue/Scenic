# optmiserFPS : plan

**Spec:** ../specs/2026-12-23-optmiserfps-design.md  
**Tech:** Lua 5.1, API WoW 12.1.5, luacheck. Tests : `lua5.1 tests/run.lua` (client WoW simulé).

| Tâche | Fichiers | Preuve |
|---|---|---|
| 1. Calculs purs | `Core/Stats.lua`, `Core/Catalog.lua`, `Core/Solver.lua` | moyenne, 1 % bas ; objectif tenu ; réglage gratuit jamais baissé |
| 2. Accès CVar | `Core/CVars.lua`, `Core/Hardware.lua` | CVar absente, refusée, verrouillée ; sauvegarde/restauration exactes |
| 3. Calibrage | `Core/Calibration.lua` | PC simulés limités GPU et CPU ; mouvement, combat, déconnexion |
| 4. Profils | `Core/Profiles.lua` | report en combat ; réglage manuel respecté ; restauration |
| 5. Freezes et addons | `Core/Monitor.lua`, `Core/Profiler.lua` | cause addon/mémoire/autre ; écrans de chargement ignorés |
| 6. Interface | `UI/*.lua`, `Core/Init.lua`, `.toc` | chargement, onglets, commandes sans erreur |

**Review focus:** objectif impossible ; FPS plafonnés par le pilote ; `/reload` en plein calibrage ;
API du profileur absente ; SavedVariables corrompues ou anciennes.
