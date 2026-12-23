# optmiserFPS : conception

**But.** Un addon WoW Midnight (Retail, interface 120105) qui trouve, sur le PC du joueur, la meilleure
qualité d'image tenant un objectif de FPS, et qui explique les freezes.

**Contraintes.** Un addon ne lit ni le processeur ni la RAM. Il lit la résolution, l'API graphique et la liste
des cartes graphiques, et il peut mesurer le temps d'image. Aucune valeur n'est supposée exister : chaque CVar est
sondée, écrite sous `pcall`, puis relue.

**Approches.** (1) Addon seul avec mesure en jeu : retenu, rien à installer et mesure réelle. (2) Addon + script
Windows : meilleur point de départ, mais installation et relances. (3) Préréglages par modèle de carte : écarté,
table vite périmée et aveugle au processeur.

**Règles.**
- Le calibrage mesure le coût de chaque réglage en ms, puis choisit les niveaux. Un réglage sans gain mesurable n'est jamais baissé.
- Particules et météo ne se mesurent pas dans une scène calme : coût estimé, plus élevé en raid.
- Profils : monde, donjon, raid, JcJ ; chacun garde une marge de temps d'image différente.
- Chaque réglage est aussi écrit dans sa variante raid (`raidGraphics*`), que le jeu utilise en raid et champ de bataille.
- Rien n'est appliqué sans clic sur « Appliquer ». Aucun profil n'est changé en combat. Seule exception : un combat
  qui interrompt un calibrage remet aussitôt les réglages du joueur.
- Sauvegarde avant la première application, restauration en un clic.
- Jamais touchés : textures projetées (zones au sol), densité des sorts, contours, textures, anticrénelage d'image.

**Hors périmètre.** Classic, script externe, désactivation automatique d'addons, réglages du pilote.
