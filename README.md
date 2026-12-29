# Scenic

Une Renault Scénic II à conduire, démonter et réparer dans Unreal Engine.

- `Plugins/ScenicGarage` : le plugin Unreal. `ScenicCore` contient les règles
  (démontage, serrage, usure, freinage), `Data` les pièces, vis et valeurs.
- `Models` : modèles 3D provisoires et leur position sur la voiture.
- `Tools/models` : scripts qui fabriquent et vérifient ces modèles (module Python `bpy`).
- `docs/essai-unreal.md` : l'essai à lancer dans Unreal.

Tester les règles sans Unreal : `sh Tests/run.sh`
