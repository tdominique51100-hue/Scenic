# Scenic : règles, modèles provisoires et essai Unreal — plan 1 sur 2

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Livrer les règles testées de la roue et du frein avant, leurs modèles 3D provisoires, et un petit essai Unreal qui lève le risque des véhicules Chaos.

**Architecture:** Un plugin Unreal `ScenicGarage` contient deux modules : `ScenicCore` (règles en C++ sans aucun type Unreal, compilées et testées aussi hors d'Unreal) et `ScenicGarage` (liaison Unreal, réduite ici à l'essai). Les pièces, vis et valeurs viennent de fichiers CSV décrivant un seul côté, instanciés pour `AVG` et `AVD`.

**Tech Stack:** C++17, CMake/CTest, Python 3.13 avec `bpy`, Unreal Engine 5 avec Chaos Vehicles.

**Spec:** `docs/superpowers/specs/2026-12-29-scenic-roue-frein-avant-design.md`

**Plan 2 (après l'essai) :** interaction du joueur, cric, outils, étagère, affichage, conduite, bruit de frein, sauvegarde dans Unreal. Il dépend du résultat de la tâche 7, de la version d'Unreal et du projet FPS.

## Global Constraints

- `ScenicCore` : aucun include Unreal, aucune exception, espace de noms `Scenic`, classes et fonctions exportées par `SCENICCORE_API` (défini vide s'il ne l'est pas).
- Chaque valeur porte une source : `MR370 <page>` (pagination du manuel, ex. `MR370 30A-8`) ou `estimée`.
- Version de référence, à confirmer par le propriétaire : Scénic II châssis standard, 1.5 dCi (K9K), 195/65 R15, roues à 4 vis.
- La RTA n'est jamais déposée dans le dépôt.
- Toute pièce retirée doit pouvoir être remontée.
- Textes destinés au joueur en français.

## Review Focus

- CSV réenregistré par un Excel français (BOM, `;`, virgule décimale) : lu correctement (tâche 1).
- Voiture redescendue avec une roue posée mais sans vis : refus avec message (tâche 2).
- Pièce usée retirée puis remontée : elle garde son usure (tâche 5).
- Sauvegarde tronquée ou modifiée : refusée, état en cours intact (tâche 5).
- Image très longue ou nulle (`dt` de 0 ou 1 s) : usure et température finies, sans saut absurde (tâche 4).

## Fichiers

```
Plugins/ScenicGarage/ScenicGarage.uplugin
Plugins/ScenicGarage/Data/{parts,bolts,values}.csv
Plugins/ScenicGarage/Source/ScenicCore/ScenicCore.Build.cs
Plugins/ScenicGarage/Source/ScenicCore/Public/Scenic{Data,Assembly,Wheel,Brake,Save}.h
Plugins/ScenicGarage/Source/ScenicCore/Private/Scenic{Data,Assembly,Wheel,Brake,Save}.cpp
Plugins/ScenicGarage/Source/ScenicCore/Private/ScenicCoreModule.cpp   (Unreal seulement)
Plugins/ScenicGarage/Source/ScenicGarage/                              (essai, tâche 7)
Tests/Core/CMakeLists.txt, Tests/Core/Check.h, Tests/Core/test_*.cpp
Tools/models/{build_parts,test_parts}.py
Models/*.fbx
```

Commande de test commune, notée **CORE** :
`cmake -S Tests/Core -B build/core && cmake --build build/core && ctest --test-dir build/core --output-on-failure`

---

### Tâche 1 : données

**Files:** Create `ScenicData.h/.cpp`, les 3 CSV, `Tests/Core/*` ; Test `test_data.cpp` ; `.gitignore` avec `build/`.

**Produces:**
```cpp
struct PartDef { std::string id, nameFr; std::vector<std::string> blockedBy, requires_; bool needsLift; };
struct BoltDef { std::string id, partId; double torqueNm; bool turnsWheel; std::string source; };
struct Data { std::vector<PartDef> parts; std::vector<BoltDef> bolts; std::map<std::string,double> values; };
bool LoadData(const std::string& partsCsv, const std::string& boltsCsv, const std::string& valuesCsv, Data& out, std::string& error);
```
Les arguments sont le contenu des fichiers. Listes internes séparées par `|`.

`parts.csv` : `roue` (needsLift) ; `etrier` (blockedBy roue, requires support) ; `plaquette_int`, `plaquette_ext` (blockedBy roue|etrier, requires support) ; `support` (blockedBy roue|etrier|plaquette_int|plaquette_ext) ; `disque` (blockedBy roue|support).

`bolts.csv` : `roue_1..4` 130 Nm turnsWheel (`MR370 30A-11`) ; `etrier_1..2` (vis de colonnettes) 32 Nm, `support_1..2` 105 Nm, `disque_1..2` 15 Nm (`MR370 30A-7`). Les moteurs M9R ont 5 vis de roue à 110 Nm (`MR370 35A-11`) : non traité ici.

`values.csv` (`id,value,unit,source`). `MR370 30A-8` : `piston_diam_mm` 54 ; `disque_diam_mm` 280 ; `disque_epaisseur_mm` 24 ; `disque_epaisseur_min_mm` 21.8 ; `plaquette_epaisseur_mm` 18 ; `plaquette_epaisseur_min_mm` 6 (support compris). `MR370 35A-1` (pneu 195/65 R15) : `roue_diam_mm` 634.5 ; `roue_largeur_mm` 195. `MR370 35A-5` : `roue_entraxe_vis_mm` 100. `estimée` : `rayon_efficace_mm` 115 ; `pression_max_bar` 80 ; `frottement_neuf` 0.40 ; `masse_kg` 1500 ; `duree_plaquette_MJ` 600 ; `duree_disque_metal_MJ` 60.

- [ ] Écrire `test_data.cpp` : les CSV réels donnent 6 pièces, 10 vis, `values["piston_diam_mm"]==54` ; la même table avec BOM, `;` et `0,40` donne 0.40 ; une source vide, une valeur non numérique, un `blockedBy` ou un `partId` inconnu renvoient `false` avec le numéro de ligne dans `error`.
- [ ] Lancer CORE : échec de compilation (`LoadData` absent).
- [ ] Implémenter. Séparateur choisi d'après la ligne d'en-tête ; nombres lus sans dépendre de la langue du système.
- [ ] Lancer CORE : vert. Commit `Ajoute les données des pièces avant`.

### Tâche 2 : montage, vis et cric

**Files:** Create `ScenicAssembly.h/.cpp` ; Test `test_assembly.cpp`.

**Consumes:** `Data`.
**Produces:**
```cpp
enum class Side { AVG, AVD };
enum class Where { Mounted, Off };
struct PartState { Where where = Where::Mounted; double wear = 0; };           // usure 0..1
struct BoltState { bool present = true; bool broken = false; double torqueNm; }; // départ : couple nominal
struct Result { bool ok; std::string messageFr; };
class Assembly {
public:
  explicit Assembly(const Data&);                       // copie les données
  Result Remove(Side, const std::string& part);
  Result Install(Side, const std::string& part, double wear);
  Result SetTorque(Side, const std::string& bolt, double nm);  // serre ou desserre
  Result TakeBolt(Side, const std::string& bolt);       // possible à 0 Nm ou cassée
  Result PutBolt(Side, const std::string& bolt);        // vis neuve à 0 Nm, pièce montée
  Result Lift(Side, double speedMs);
  Result Lower();
  void LoseWheel(Side);                                 // roue Off, vis absentes
  bool IsLifted(Side) const; bool CanDrive() const;
  const PartState& Part(Side, const std::string&) const; PartState& Part(Side, const std::string&);
  const BoltState& Bolt(Side, const std::string&) const; BoltState& Bolt(Side, const std::string&);
  const Data& GetData() const;
};
```
Règles : identifiant inconnu = `Result` en échec. Un seul cric. `Lift` refusé si `|vitesse| > 0.1`, accepté sans roue. `Lower` exige la roue et au moins une vis non cassée. `CanDrive` : rien de levé et deux roues montées. Une vis `turnsWheel` levée ne se manœuvre ni depuis, ni vers plus de 30 % du nominal (le manuel préserre à 30 Nm roue pendante, `MR370 35A-11`). Au-delà de 150 % : cassée, 0 Nm, `ok=false`. Couple négatif ou non fini refusé. `Install` refuse si une pièce de `blockedBy` est montée ou une de `requires_` absente ; les vis restent à poser.

- [ ] Écrire les tests : démontage puis remontage complet de chaque côté ; roue au sol refusée ; roue encore vissée refusée ; étrier avec roue montée refusé et message contenant `Retirer d'abord : Roue` ; disque sous support refusé ; vis de roue à 130 Nm en l'air refusée ; approche à 30 Nm en l'air acceptée, puis 130 au sol ; 196 Nm casse la vis, qui se remplace ; `Lower` refusé sans roue et avec roue sans vis ; `Lift` refusé à 1 m/s, accepté après `LoseWheel` ; `CanDrive` faux dans ces cas. Un parcours aléatoire à graine fixe de 10 000 actions, après quoi un remontage complet réussit toujours.
- [ ] Lancer CORE : échec de compilation.
- [ ] Implémenter, lancer CORE : vert. Commit `Ajoute le démontage, les vis et le cric`.

### Tâche 3 : tenue de la roue

**Files:** Create `ScenicWheel.h/.cpp` ; Test `test_wheel.cpp`.

**Consumes:** `Assembly`, `Side`.
**Produces:**
```cpp
enum class WheelHold { Ok, Loosening, Vibrating, Lost };
WheelHold GetWheelHold(const Assembly&, Side);
WheelHold DriveWheel(Assembly&, Side, double meters);   // desserre, appelle LoseWheel si perdue
```
Part d'une vis = couple / nominal, 0 si absente ou cassée. Toutes < 10 % : `Lost`. Sinon selon la moyenne : < 40 % `Vibrating`, < 80 % `Loosening`, sinon `Ok`. Chaque vis présente sous 80 % perd 10 points de nominal par km, 30 si la roue vibre.

- [ ] Écrire les tests : 80 % et 120 % tiennent 100 km sans changement ; 79 % passe par `Loosening`, `Vibrating`, puis `Lost` en moins de 10 km, pas à pas de 1 m ; trois vis sur quatre à 100 % donnent `Loosening` (moyenne 75 %), inchangé après 100 km ; roue perdue : `Part(...).where==Off`.
- [ ] Lancer CORE (échec), implémenter, relancer (vert). Commit `Ajoute la tenue de la roue`.

### Tâche 4 : freinage

**Files:** Create `ScenicBrake.h/.cpp` ; Test `test_brake.cpp`.

**Consumes:** `Assembly`, `Side`, `Data::values`.
**Produces:**
```cpp
struct BrakeState { double tempC = 20; };
bool BrakeWorks(const Assembly&, Side);   // 5 pièces montées, étrier et support tenus chacun par une vis d'au moins 10 %
double BrakeTorqueNm(const Assembly&, Side, const BrakeState&, double pedal01);
double StepBrake(Assembly&, Side, BrakeState&, double pedal01, double wheelRadPerSec, double dt); // couple ; met à jour usure et température
bool IsSquealing(const Assembly&, Side);  // une plaquette à 90 % ou plus
```
Couple = 2 × frottement × pression × surface × rayon efficace. Facteur d'usure (plaquette la plus usée) : 1 jusqu'à 70 %, linéaire jusqu'à 0,7 à 100 % exclu, 0,45 au métal. Facteur de chaleur : 1 jusqu'à 350 °C, linéaire jusqu'à 0,5 à 650 °C. Énergie du pas = couple × |ω| × dt. Elle use chaque plaquette de énergie / `duree_plaquette_MJ`, et le disque de énergie / `duree_disque_metal_MJ` seulement au métal. Capacité thermique 3000 J/K ; refroidissement exponentiel vers 20 °C, constante 120 s ; température bornée à [20, 900].

- [ ] Écrire les tests : pièces neuves, pédale 1 : 1686 Nm à 1 % près ; pédale bornée à [0, 1] ; 0 Nm si l'une des 5 pièces manque, l'autre côté inchangé ; distance d'arrêt depuis 25 m/s (deux roues avant, 3500 N à l'arrière, force totale plafonnée à 13 200 N, masse 1500 kg, rayon de roue 317 mm) au moins 1,3 fois plus longue au métal que neuf ; usure du disque nulle à 50 %, positive au métal ; `dt=0` ne change rien ; `dt=1` à ω=100 reste fini et borné ; crissement à 90 %, pas à 89 %.
- [ ] Lancer CORE (échec), implémenter, relancer (vert). Commit `Ajoute le freinage, l'usure et la chaleur`.

### Tâche 5 : sauvegarde

**Files:** Create `ScenicSave.h/.cpp` ; Test `test_save.cpp`.

**Consumes:** `Assembly`, `BrakeState`.
**Produces:**
```cpp
std::string Save(const Assembly&, const BrakeState& avg, const BrakeState& avd);
bool Load(const std::string&, Assembly&, BrakeState& avg, BrakeState& avd, std::string& error);
```
Texte ligne par ligne, en-tête `scenic 1`, dernière ligne `fin <somme de contrôle>`. Tout est lu et validé avant de toucher à l'état. Ajouter à `Assembly` : `std::optional<Side> Lifted() const` et `void RestoreLifted(std::optional<Side>)`.

- [ ] Écrire les tests : aller-retour identique avec roue retirée, vis cassée, usures de 0,37 et cric en place ; plaquette à 0,8 retirée puis remontée à 0,8, sauvegardée et relue à 0,8 ; texte vide, tronqué à chaque longueur possible, version 2 ou un caractère modifié : `false`, état inchangé.
- [ ] Lancer CORE (échec), implémenter, relancer (vert). Commit `Ajoute la sauvegarde`.

### Tâche 6 : modèles 3D provisoires

**Files:** Create `Tools/models/build_parts.py`, `Tools/models/test_parts.py`, `Models/*.fbx`.

**Consumes:** `values.csv`.
**Produces:** `Models/{roue,etrier,plaquette,support,disque,vis_roue}.fbx`, en mètres, origine au point de fixation, axe de roue selon Y. Commande : `python Tools/models/build_parts.py Plugins/ScenicGarage/Data/values.csv Models`.

- [ ] Installer `bpy` dans un environnement virtuel hors du dépôt.
- [ ] Écrire `test_parts.py` : réimporte chaque FBX, vérifie un seul objet, moins de 15 000 triangles, diamètre et épaisseur du disque, diamètre et largeur de la roue égaux aux valeurs CSV à 1 mm près, et un trou d'étrier plus large que le disque.
- [ ] Le lancer : échec, fichiers absents.
- [ ] Implémenter, relancer (vert). Rendre une image de l'ensemble monté et une vue éclatée, les regarder, les montrer au propriétaire. Commit `Ajoute les modèles provisoires`.

### Tâche 7 : essai Unreal

**Files:** Create `ScenicGarage.uplugin` (dépend de `ChaosVehiclesPlugin`), les deux `Build.cs`, `ScenicCoreModule.cpp`, `Source/ScenicGarage/{Public,Private}/ScenicSpikeComponent.*`, module `ScenicGarage`, `docs/essai-unreal.md`.

**Produces:** `UScenicSpikeComponent`, à ajouter sur la voiture du modèle de projet « Véhicule » d'Unreal. Il pilote son `UChaosWheeledVehicleMovementComponent`. Touches : `1` freins normaux, `2` frein avant gauche coupé, `3` freins avant à 45 %, `4` perte de la roue avant gauche, `5` remise en état. Code jetable, marqué comme tel.

- [ ] Vérifier dans la documentation publique d'Unreal, pour la version du propriétaire, les fonctions de réglage du frein et de l'adhérence par roue.
- [ ] Écrire le plugin. Vérifier ici que `ScenicCore` compile toujours (CORE) et que les fichiers JSON sont valides. Noter dans le guide que la partie Unreal n'a pas été compilée ici.
- [ ] Écrire `docs/essai-unreal.md` : installation, touches, et quatre questions : est-ce que ça compile ; la voiture tire-t-elle à droite avec `2` ; freine-t-elle plus long avec `3` ; le coin s'affaisse-t-il sans saut avec `4` ?
- [ ] Commit `Ajoute l'essai Unreal`, pousser, demander les résultats. Écrire ensuite le plan 2.
