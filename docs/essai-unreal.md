# Essai Unreal

But : vérifier qu'Unreal accepte de changer les freins et de perdre une roue en
pleine conduite. Ce code sera jeté ensuite.

La partie Unreal n'a pas pu être compilée pendant son écriture : une erreur de
compilation est possible. Voir « Si ça ne compile pas » plus bas.

## Préparer

Il faut Visual Studio avec les outils « Développement de jeux en C++ ».
Les noms de menus peuvent varier un peu selon la version d'Unreal.

1. Créer un projet : **Jeux**, modèle **Véhicule**, en **C++** (pas Blueprint).
2. Fermer Unreal.
3. Copier le dossier `Plugins` de ce dépôt dans le dossier du projet, à côté du
   fichier `.uproject`.
4. Ouvrir le `.uproject`. À la question sur les modules manquants, répondre **Oui**.
5. Ouvrir le Blueprint de la voiture de sport (son nom contient `SportsCar_Pawn`).
   En haut à gauche : **Ajouter**, chercher `Scenic Spike`, puis **Compiler** et
   **Enregistrer**.
6. Lancer avec **Jouer**.

## Si ça ne compile pas

Unreal affiche seulement un message général. Pour voir la vraie erreur :

1. Fermer Unreal. Clic droit sur le fichier `.uproject`, puis
   **Generate Visual Studio project files**.
2. Ouvrir le fichier `.sln` créé et choisir **Development Editor**.
3. Menu **Générer**, puis **Générer la solution**.
4. Copier les premières lignes contenant `error` de la fenêtre **Sortie**.

## Touches

| Touche | Effet |
|---|---|
| J | Tout remettre en état |
| K | Frein avant gauche coupé |
| L | Plaquettes avant au métal |
| P | Perte de la roue avant gauche |

En haut à gauche, une ligne verte « Regles chargees » doit apparaître. La ligne
jaune donne la distance d'arrêt depuis 50 km/h : rouler plus vite, freiner à fond.

## Réponses attendues

1. Est-ce que ça compile, et la ligne verte apparaît-elle ? Version d'Unreal ?
2. Distance d'arrêt avec **J**, puis avec **L** ?
3. Avec **K**, la voiture tire-t-elle à droite au freinage ?
4. Avec **P** en roulant, le coin avant gauche s'affaisse-t-il sans saut violent ?
