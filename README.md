# optmiserFPS

Addon World of Warcraft **Midnight** (Retail 12.1.5). Il mesure ton PC en jeu, choisit la meilleure qualité
d'image qui tient ton objectif de FPS et cherche la cause des freezes.

## Installer
1. Copie le dossier `optmiserFPS` dans `World of Warcraft\_retail_\Interface\AddOns\`.
2. Relance le jeu et vérifie que l'addon est coché dans la liste des AddOns.

### Processeur et RAM (facultatif, Windows)
Double-clique sur `optmiserFPS\Windows\Lire-mon-PC.bat`, puis tape `/reload` en jeu. Le script écrit seulement
`Materiel.lua` dans le dossier de l'addon, sans droits administrateur ni accès à Internet. Relance-le si ton PC
change ou après une mise à jour de l'addon.

L'addon s'en sert pour garder plus de marge à plusieurs (4 cœurs ou moins, une seule barrette), limiter les
réglages gourmands en mémoire (moins de 16 Go) et signaler une RAM qui tourne sous sa vitesse prévue.

## Utiliser
1. Va dans un endroit calme, hors instance.
2. Tape `/ofps`, choisis ton objectif, puis clique sur **Calibrage complet**.
3. Ne bouge ni le personnage ni la caméra pendant une à deux minutes.
4. Lis le résultat, puis clique sur **Appliquer**. **Restaurer mes réglages** annule tout.

`/ofps aide` affiche toutes les commandes.

## Limites
- Sans le script Windows, WoW ne donne à l'addon ni le processeur ni la RAM.
- Une capitale absente de la liste s'ajoute sur place avec `/ofps capitale`.
- Les profils capitale, gouffre, donjon, raid et JcJ sont calculés avec une marge, pas mesurés en combat.
- La cause d'un freeze est une estimation. Ceux du disque, du pilote ou de Windows sont signalés, pas supprimés.
- Si le jeu plante en plein calibrage, vérifie tes options graphiques au retour.

## Développer
`lua5.1 tests/run.lua` lance les tests sur un client simulé, `tests/script.sh` teste le script
Windows (nécessite `pwsh`) et `luacheck optmiserFPS` l'analyse statique.
