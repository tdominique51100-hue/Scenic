# optmiserFPS

Addon World of Warcraft **Midnight** (Retail 12.1.5). Il mesure ton PC en jeu, choisit la meilleure qualité
d'image qui tient ton objectif de FPS et cherche la cause des freezes.

## Installer
1. Copie le dossier `optmiserFPS` dans `World of Warcraft\_retail_\Interface\AddOns\`.
2. Relance le jeu et vérifie que l'addon est coché dans la liste des AddOns.

## Utiliser
1. Va dans un endroit calme, hors instance.
2. Tape `/ofps`, choisis ton objectif, puis clique sur **Calibrage complet**.
3. Ne bouge ni le personnage ni la caméra pendant une à deux minutes.
4. Lis le résultat, puis clique sur **Appliquer**. **Restaurer mes réglages** annule tout.

`/ofps aide` affiche toutes les commandes.

## Limites
- WoW ne donne aux addons ni le processeur ni la RAM : l'addon mesure leur effet au lieu de lire leur nom.
- Les profils donjon, raid et JcJ sont calculés avec une marge, pas mesurés en combat.
- La cause d'un freeze est une estimation. Ceux du disque, du pilote ou de Windows sont signalés, pas supprimés.
- Si le jeu plante en plein calibrage, vérifie tes options graphiques au retour.

## Développer
`lua5.1 tests/run.lua` lance les tests sur un client simulé, `luacheck optmiserFPS` l'analyse statique.
