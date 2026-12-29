# Scenic démontable, étape 1 : roue et frein avant

Statut : validé le 2026-12-29.

## Intention

Une Renault Scenic que le joueur conduit à la première personne, mais aussi
démonte et répare pièce par pièce, avec les valeurs de sa revue technique (RTA).
Cette étape construit un seul ensemble complet pour vérifier que démonter,
réparer puis conduire est agréable. Les autres ensembles suivront la même méthode.

## Objectifs

- Conduire : monter à bord, accélérer, freiner, tourner, descendre.
- Démonter et remonter à la main les deux roues et les deux freins avant.
- Sentir sur la route l'état des pièces et la qualité du remontage.
- Pouvoir ajouter un ensemble en ajoutant surtout des données.

## Hors de cette étape

Électricité, moteur et boîte détaillés (conduite automatique simple ici),
circuit hydraulique et purge, freins arrière démontables, chandelles, achat de
pièces, multijoueur, carrosserie et habitacle soignés (volumes provisoires).

## À éviter

- Une voiture qui tremble ou saute à cause des pièces.
- Un joueur bloqué : toute pièce retirée doit pouvoir être remontée.
- Une valeur inventée présentée comme venant de la RTA.

## Approches

- **A. Tout en physique** : réaliste, mais instable et lourd dans Unreal.
- **B. Pièces réelles, conduite calculée** : pièces manipulées à la main, fixées
  une fois montées, dont l'état règle la conduite. Stable et extensible ; chaque
  effet doit être programmé. **Choisie.**
- **C. Réparation par menus** : rapide, mais on ne démonte pas soi-même.

## Ce que vit le joueur

1. La voiture freine mal et couine : plaquettes avant gauches usées.
2. Il débloque les vis de roue, voiture au sol. En l'air, une vis encore
   bloquée fait tourner la roue au lieu de se desserrer.
3. Il place le cric au point de levage et lève le coin.
4. Il retire les vis, puis la roue, et la pose par terre.
5. Il dépose les vis d'étrier, l'étrier (qui reste pendu à son flexible), les
   plaquettes, puis le support d'étrier et le disque.
6. Il monte les pièces neuves, prises sur une étagère, dans l'ordre inverse.
7. Il approche les vis de roue en l'air, redescend la voiture, finit le serrage au
   sol à la clé dynamométrique (en l'air, la roue tournerait), puis l'essaie.

Viser une pièce affiche son nom, son état et, si elle est bloquée, pourquoi
(« Retirer d'abord la roue »).

## Pièces, par côté avant

| Pièce | Fixée par | Retirable si |
|---|---|---|
| Roue | vis de roue | coin levé, vis retirées |
| Étrier | 2 vis | roue retirée |
| 2 plaquettes | support d'étrier | étrier écarté |
| Support d'étrier | 2 vis | plaquettes retirées |
| Disque | vis de maintien | support retiré |

Ordre, vis et couples vérifiés dans le manuel d'atelier Renault MR 370 (chapitres 30A,
31A, 35A). Les masses n'y figurent pas : estimées.
Outils : cric, clé, clé dynamométrique.

## Règles

- Une pièce est montée, en main ou au sol. Elle a une usure de 0 à 100 %.
- Une vis a un couple appliqué. Une pièce se retire quand toutes ses vis le sont.
- Capacité de freinage d'une roue = 2 x frottement x pression x surface de piston
  x rayon effectif. L'usure et la surchauffe réduisent le frottement.
- Pièce de frein manquante d'un côté : plus de freinage de ce côté, et la voiture
  tire de l'autre.
- Les plaquettes s'usent selon l'énergie de freinage. Arrivées au métal, elles
  font du bruit et usent vite le disque.
- Serrage de roue, en part du couple RTA : 80 à 120 % correct ; moins de 80 %,
  desserrage en roulant ; moins de 40 %, vibrations ; moins de 10 % sur toutes
  les vis, perte de la roue. Plus de 150 % : vis cassée, à remplacer.
- Cric : voiture arrêtée uniquement. Voiture levée ou roue manquante : elle est
  immobilisée. Impossible de redescendre sans roue ; un message l'explique.
- Roue perdue en route : coin affaissé, voiture freinée jusqu'à l'arrêt. La roue
  reste récupérable, et le cric utilisable sur place.
- L'état de chaque pièce et de chaque vis est sauvegardé.

Les seuils ci-dessus sont des choix de jeu, réglables.

## Construction

- Un plugin Unreal autonome en C++, utilisable dans un projet FPS neuf ou existant.
- Conduite : véhicules Chaos fournis avec Unreal.
- Règles (dépendances, serrage, usure, freinage) en C++ indépendant d'Unreal,
  pour être testées automatiquement sans l'éditeur.
- Pièces, vis et ordre de démontage dans des fichiers CSV. Chaque valeur porte sa
  source : page de la RTA, ou « estimée ».
- Modèles 3D provisoires générés par script, une pièce par objet, aux cotes RTA
  disponibles. Remplaçables sans toucher au code.
- La RTA elle-même n'est jamais déposée dans le dépôt : seules les valeurs utiles.

## Risques à lever en premier

- Changer le freinage et l'adhérence d'une roue pendant la partie, et simuler sa
  perte, avec les véhicules Chaos : petit essai avant le reste.
- Unreal n'est pas disponible dans l'environnement de développement : compilation
  et essais en jeu sont faits par le propriétaire du projet.

## Réussite

- Tests automatiques des règles au vert.
- Dans Unreal : démontage et remontage complets des deux côtés, sans blocage.
- Distance d'arrêt nettement plus longue avec plaquettes usées qu'avec des neuves.
- Une roue mal serrée vibre puis se perd ; bien serrée, elle tient.
- Sauvegarder puis recharger rend le même état.

## Informations attendues

- RTA reçue : MR 370, Scénic II, tous moteurs. Moteur à confirmer ; par défaut 1.5 dCi
  (K9K), châssis standard, roues à 4 vis.
- Version d'Unreal ; projet FPS existant ou neuf.
