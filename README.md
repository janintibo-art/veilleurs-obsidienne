# Les Veilleurs d’Obsidienne — V13

Jeu d’aventure et de plateforme cinématique 2,5D original. Godot 4.8, GDScript,
géométrie et matériaux 3D construits pour ce projet, aucune ressource extraite
d’un jeu existant. Court prototype de prologue à valider en jeu.

## Le signal sous la pierre

En 2086, l’archéologue et ingénieure Inès Calder explore un temple enseveli
sous un ancien lac salé. Un objet ancien capte les souvenirs d’événements qui
ne se sont pas encore produits. Une voix qui ressemble à la sienne l’appelle
depuis un observatoire inaccessible.

### Prologue

- Marcher, sauter, examiner l’autel.
- Acquérir la relique et consulter son écho.
- Traverser une brèche, résoudre les trois stèles dans l’ordre révélé.
- Faire émerger la passerelle, traverser les dents mécaniques.
- Activer l’observatoire, aligner les miroirs puis explorer la citerne souterraine.

Le puzzle ne demande pas de combat. Les pièges provoquent une reprise au
dernier point sûr sans réinitialiser les mécanismes déjà résolus.

## Contrôles

| Action | PC clavier | Manette | Android |
|---|---|---|---|
| Marcher | Q/D, A/D, ou flèches | Stick gauche / D-pad | Flèches tactiles |
| Sauter | Espace, Z/W, Haut | A | SAUT |
| Interagir | E, Entrée | X | AGIR |
| Écho | R | Y | ÉCHO |
| Pause | Échap ou bouton à l’écran | Start | Bouton pause |

Android ARM64, paysage, hors connexion. Sur PC, les options Ultra et plein
écran laissent le rendu utiliser la définition de l’écran (jusqu’à 4K sur un
écran 4K). Android utilise un rendu simplifié et une résolution interne
configurable par les trois niveaux graphiques. Le débit réel et la compatibilité
Vulkan PC / OpenGL ES Android doivent encore être mesurés.

## Compilation

Le workflow GitHub Actions se lance lors d’un push sur main (ou manuellement).
Il télécharge Godot 4.8, vérifie le scénario, exporte l’EXE Windows 64 bits
avec PCK intégré et un APK Android ARM64 signé avec une clé de développement.
Les trois binaires (Windows, Android et PC VR) ainsi que les captures
seront sous **Actions > Compilation > Artifacts**.
Le ZIP de mise à jour ne contient pas ces binaires. Une clé de test créée sur un
nouveau runner peut différer : si Android refuse une mise à jour, désinstaller
la version de test précédente. Avant diffusion, utiliser une clé privée
persistante de publication (hors dépôt).

Documentation officielle : https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html

## Vérification

Sur une machine avec Godot 4.8 :
- `godot --headless --editor --import --path . --quit`
- `godot --headless --rendering-method gl_compatibility --path . -- --self-test`

Le test automatisé vérifie le contact au sol, la marche, le saut tactile,
l’autel, l’écho, une erreur de séquence,
la bonne séquence, la collision de la passerelle, l’ouverture de la porte, la fin et le reset.
Les tests visuels, tactiles réels, la fluidité et les exports définitifs demandent
les runners GitHub puis les appareils cibles. Le projet reste volontairement
sans musique ni effets audio en V1.

## Captures réelles à chaque version (V3)

Le troisième job GitHub Actions, **Compiler Captures**, lance le vrai moteur
graphique Godot avec un écran virtuel et un rendu logiciel OpenGL. Il enregistre
six PNG Full HD (1920 × 1080) de scènes effectivement rendues : menu, autel,
stèles et écho, passerelle, pièges, observatoire. L'artifact de captures est
indépendant des exports Windows et Android. Les poses sont mises en scène
automatiquement dans le niveau jouable ; ce ne sont ni des concepts ni des
images générées. La capture révèle l'état du prototype, pas le rendu Ultra
Forward+ d'une RTX 4070.

Pour reproduire les captures sur un PC avec Godot (depuis la racine du projet,
avec affichage graphique actif) :
`godot --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 1920x1080 -- --capture-screenshots --capture-dir=/chemin/absolu/captures`

Les photos de cette livraison sont dans `captures/v3/` (ignorées par Git pour
garder les mises à jour du dépôt légères). L'artifact GitHub fournit les images
à chaque nouvelle compilation.

## Version V5 : PC VR (OpenXR)

La version PC VR est un EXE Windows x64 séparé. Elle utilise le rendu Mobile
de Godot pour les deux yeux, le suivi 6DoF OpenXR et l'action map officielle
de Godot (dont les manettes Meta Touch). La carte du jeu reste la même,
présentée comme un diorama 3D grandeur nature dans une galerie. C'est une
première version VR, pas encore un jeu en vue subjective.

### Sur le Quest 3
1. Sur le PC, connecter le casque par Quest Link/Air Link (ou un runtime
   OpenXR PC compatible, correctement sélectionné comme runtime actif).
2. Depuis GitHub Actions, récupérer l'artifact **Veilleurs_Obsidienne_PC_VR_v8**,
   le décompresser dans un répertoire Windows.
3. Avec la session PC VR déjà active, lancer **VeilleursObsidienne_PC_VR.exe**.
4. Appuyer sur A sur la manette droite pour commencer. Recentrer au besoin avec
   le clic du stick droit. En l’absence de runtime OpenXR, un message explique
   le problème et le jeu peut rester en mode écran de secours si le moteur
   graphique a pu démarrer.

### Commandes Quest Touch
- Stick gauche : déplacement d'Inès.
- A (droite) : sauter / démarrer / reprendre.
- X (gauche) ou gâchette : interagir.
- Y (gauche) : écho.
- B (droite) : pause.
- Clic stick droit : recentrer le casque.
- La caméra ne tourne pas automatiquement. La galerie se replace par paliers
  avec un bref fondu noir, afin de limiter les déplacements artificiels
  continus. Rester assis ou debout dans une zone libre adaptée au casque.

Le mode VR utilise un panneau de suivi en 3D et désactive des effets écran
non adaptés à la stéréoscopie. Il partage la progression et les énigmes du
jeu, mais les sauvegardes de progression ne sont pas encore implémentées.
Aucun abonnement ni service tiers payant n'est nécessaire au jeu.

### Validation
- Tests automatiques de logique et des réglages OpenXR dans le paquet exporté.
- Vérification des correspondances Quest Touch dans l'action map.
- Les captures 07 à 09 sont de **vrais rendus Godot en perspective mono** du
  décor et du panneau prévus pour la VR ; ce ne sont pas des images prises
  dans un casque. La stéréoscopie, le suivi réel, les manettes et la fluidité
  doivent être validés sur le Quest 3 relié au PC.
- Objectif de test sur RTX 4070 : fluidité stable adaptée au taux de
  rafraîchissement du casque (72/90 Hz selon configuration), pas de promesse
  de performance avant mesure.
- Documentation Godot : https://docs.godotengine.org/en/stable/tutorials/xr/setting_up_xr.html


## V6 — Personnage et direction artistique
- Inès Calder est désormais un modèle 3D original articulé, conçu sous
  Blender et importé en GLB. Les pivots animent la course, le saut,
  l'atterrissage et la respiration selon les mouvements réellement simulés.
  Ce modèle stylisé est une première étape, pas un personnage photoréaliste.
- Le temple reçoit une texture de calcaire procédurale (albédo, normale,
  rugosité, 1024²), des blocs chanfreinés, des dalles, des reliefs,
  des pierres et de la végétation, ainsi que des flammes animées.
- Les matériaux et les petits décors s'adaptent au réglage de qualité.
  Les textures VRAM sont importées en S3TC/BPTC et ETC2/ASTC. Les trois
  exports conservent leurs réglages dédiés.
- Les scripts Blender et Python dans `tools/` permettent de régénérer les
  nouveaux fichiers. Ils ne sont pas nécessaires pour jouer ni pour compiler.
- Captures : sept images du jeu, dont une vue rapprochée du personnage,
  et trois aperçus mono de la galerie PC VR, tous rendus par Godot en
  1920 × 1080. Les images du casque et les performances réelles restent
  à valider sur matériel.
- GitHub Actions : quatre jobs indépendants, artifacts suffixés `_v6`.


## V7 — Escalade et mécanisme du contrepoids

- Une galerie effondrée (2,42 m au-dessus du sol) s'interpose avant le premier
  ravin. Sauter en direction du rebord clair pour s'accrocher automatiquement,
  puis appuyer à nouveau sur Saut pour se hisser. Action ou direction opposée
  permet de lâcher. Les lèvres du ravin peuvent aussi être rattrapées lorsque
  le saut est trop court. Une petite tolérance de saut (100 ms après avoir
  quitté le sol, 120 ms avant de toucher le sol) facilite les commandes.
- L'accrochage exige une approche aérienne et une distance compatible avec le
  rebord. La remontée utilise deux déplacements successifs du même corps à
  capsule, testés contre les collisions ; pas de traversée volontaire du mur.
  Les bras, genoux et torse suivent l'état d'escalade. Les poses restent
  procédurales, sans animation de capture de mouvement ni IK complète.
- Après les stèles et les pièges, rejoindre le contrepoids (près de la porte),
  appuyer sur Action pour le saisir, puis marcher jusqu'au socle. Le mécanisme
  s'active seulement lorsque le chariot arrive sur le socle. L'observatoire
  reste verrouillé avant cette étape. Action relâche le chariot ; le saut et
  la réapparition le relâchent également. Le chariot se déplace sur un rail
  visible derrière la ligne de marche, et n'est pas un objet librement poussé
  par le moteur physique. Le contrepoids verrouillé survit aux réapparitions,
  mais un nouveau prologue réinitialise naturellement le mécanisme.
- PC : Espace pour s'accrocher / se hisser, E pour lâcher ou saisir.
  Android : mêmes actions avec SAUT et AGIR. Manette / PC VR : A et X ou
  gâchette (PC VR). Aucun nouveau bouton n'est nécessaire.
- Test automatisé : course, saut tactile, prise de rebord, lâcher et reprise,
  franchissement de galerie, rattrapage du ravin et pause à mi-escalade,
  relique et stèles, passerelle, refus de la porte avant le poids, déplacement
  puis activation du contrepoids, ouverture et fin, remise à zéro.
- Captures V7 : neuf vues écran et quatre aperçus PC VR mono, réellement
  rendus sous Godot en 1920 × 1080. Les vues de la VR ne sont pas des captures
  dans un casque. Les exports binaires et performances des appareils réels
  restent à valider via GitHub puis sur Windows, Android et Quest 3.


## V8 — Chapitre I : La chambre des résonances

L'observatoire n'est plus la fin de la partie. Il révèle une voix impossible
et ouvre l'accès à une nouvelle salle qui prolonge le temple d'environ
22 mètres. Le chapitre se termine devant le cœur de mémoire, qui révèle une
carte mystérieuse et prépare la suite.

### Énigme optique
- Trois cadrans au sol orientent les miroirs I, II et III. Action (E / X /
  AGIR) fait pivoter le miroir de 45° à chaque pression. Les quatre positions
  (horizontale, montante, verticale et descendante) possèdent une véritable
  orientation visible.
- Le rayon est calculé dans le plan de la salle : il frappe le point le plus
  proche, se réfléchit selon le miroir et repart. Les boucles sont bornées.
  Le récepteur n'accepte que le rayon arrivant du haut après avoir suivi les
  trois miroirs. Une fois la bonne trajectoire établie, le rayon change de
  couleur et la porte se soulève. Le faisceau est une simulation optique
  discrète, pas un lancer de rayons photoréaliste.
- Une inscription explique la logique ; elle n'est pas obligatoire pour
  résoudre l'énigme. La caméra PC/Android élargit progressivement sa vue
  pour cadrer l'ensemble de la machine.
- La salle reçoit un panneau monumental, des anneaux métalliques, des
  cadrans, des pierres froides et une carte stellaire. Les collisions de
  l'entrée et de la sortie suivent la montée des portes.

### Carnet d'Inès
- PC : J ou bouton Journal en haut à droite.
- Android : bouton Journal ; boutons Précédent/Suivant et Fermer.
- Manette et PC VR : clic stick gauche. Dans le casque, A = page suivante,
  X = précédente, B ou clic stick gauche = fermer ; le carnet est rendu
  dans le monde 3D. Le clic stick droit conserve le recentrage.
- Les notes enregistrent automatiquement les découvertes, sans doublons :
  relique, stèles, contrepoids, voix de l'observatoire, inscription et mémoire.
  Le carnet fige le jeu pendant sa lecture. Il est conservé pendant les
  réapparitions, mais uniquement pour la partie en cours dans la V8. La V9 restaure aussi
  les notes des étapes sauvegardées.

### Vérifications
Le test Godot conserve tout le parcours V7 et vérifie aussi la lecture de
l'inscription, les pages et la pause du carnet, les 64 combinaisons possibles
des trois miroirs (une seule valide), l'ouverture de la dernière porte et
la conclusion du chapitre. Les aperçus PC VR incluent le carnet 3D.
GitHub Actions produit désormais 12 captures écran et 6 aperçus VR mono
(1920 × 1080), ainsi que les trois exports habituels. Le rendu sur mobile
réel, sur PC RTX et en stéréoscopie Quest reste à mesurer.

## V9 — Chapitre II : La citerne des Veilleurs

Le cœur de mémoire conduit Inès à une citerne creusée dans une grotte.
Une nouvelle archive révèle une voix et une route à travers le lac souterrain.
L'environnement s'étend jusqu'à 98,8 m : roche sombre, stalactites, cristaux,
éclairage turquoise, cadrans en laiton et eau animée par shader original.

- Deux bassins communiquent ; ils contiennent ensemble six unités d'eau.
  Les deux vannes répondent à Action (E / X / AGIR). L'inscription et le carnet
  donnent les indices. Les niveaux sont indiqués par six repères lumineux ;
  chaque transfert possible conserve exactement le volume total.
- Le niveau du ponton suit le niveau du bassin A. Quand les bassins sont
  équilibrés, le ponton rejoint les rives et le verrou physique se lève.
  Deux sauts successifs permettent de traverser. L'archive conclut le chapitre.
- Les trois modes partagent la même logique et les mêmes commandes.
  Les décors de la citerne sont des modèles procéduraux originaux.

### Reprise automatique
- Sauvegarde locale de progression aux étapes importantes et à la découverte
  des indices. À l'ouverture suivante, Continuer restaure un point sûr,
  les mécanismes déjà résolus, les notes et les statistiques au dernier repère.
- Le jeu enregistre dans `user://progress_v1.json` avec une version de schéma
  et une empreinte d'intégrité SHA-256. Une écriture est vérifiée avant
  remplacement ; la génération précédente demeure dans `progress_v1.json.bak`.
  Un fichier endommagé déclenche la lecture de cette copie de secours.
- Nouvelle partie nécessite confirmation. Les puzzles en cours non résolus,
  la position exacte et les statistiques après le dernier repère ne sont
  pas enregistrés. Une désinstallation Android efface potentiellement les
  données locales ; aucun transfert inter-appareils ni cloud pour l'instant.

### Vérifications
Scénario complet automatisé, y compris les transitions de vannes, les deux
sauts réels sur le ponton, la porte et l'archive. Test séparé de sauvegarde
avec fichiers temporaires isolés, reprise d'une partie avancée, annulation
de la remise à zéro, récupération d'une copie après corruption du fichier.
La CI rend 15 captures écran et 7 aperçus PC VR mono en Full HD (22 images).
Les aperçus VR ne proviennent pas d'un casque. Les exécutables compilés et
les performances sur matériel réel restent à vérifier après le push.

## V10 — Refonte graphique : pierre, bronze, roche et eau

Mise à jour visuelle, sans nouvel épisode : les déplacements, sauts,
énigmes et fichiers de sauvegarde V9 sont conservés.

- Douze textures PBR originales répétables (couleur, normales et rugosité)
  de calcaire, roche humide, bronze patiné et bois : 1024² pour la pierre,
  512² pour le métal et le bois. Générateur déterministe fourni dans tools/.
  Les variations de dallage, microfissures et reflets sont intégrés aux
  matériaux 3D, pas plaqués sur la capture.
- La citerne utilise une coque rocheuse continue à relief sculpté, un plafond
  irrégulier, des formations minérales et des concrétions reliées au décor.
  Des vestiges architecturaux, lampes et conduites cuivrées ponctuent le lieu.
- Surface d'eau animée en géométrie subdivisée, normales de vagues calculées
  dans le shader, reflets spéculaires et effet de Fresnel. Pas de réflexion
  miroir de la scène ni de simulation fluidodynamique ; les niveaux d'eau
  suivent toujours les valeurs logiques du puzzle.
- Le temple reçoit matériaux patinés, dalles nuancées, débris et frises en
  relief, tandis que le nouvel éclairage ambiant, la brume de profondeur et
  les éclairages locaux distinguent les plans de l'image.
- Les profils de qualité restent disponibles. Performance masque les détails
  secondaires, réduit la résolution 3D et désactive les normales PBR ;
  la coque rocheuse et les éléments indispensables restent visibles.
  Équilibré et Ultra activent les détails ; Ultra utilise les effets avancés
  du moteur quand supportés. PC VR affiche les niveaux des deux bassins dans
  son panneau d'instructions sans exiger de lire les étiquettes derrière lui.

Tests : scénario V9 complet, sauvegarde / secours, aperçu OpenXR et
basculement Performance / Ultra. Captures en jeu Full HD avec rendu logiciel
OpenGL Compatibility ; les graphismes restent stylisés. La résolution
Ultra HD du PC dépend de l'écran et du matériel, et n'est pas mesurée dans
cet environnement. Seuls les rendus mono PC VR sont vérifiables ici.
Les exports binaires et performances sur Samsung/RTX/Quest 3 restent à tester.

## V11 — Inès Calder : modèle pondéré et animations

Cette passe se concentre sur le personnage, sans modifier la géométrie
jouable, les collisions, la vitesse, les hauteurs de saut ni les sauvegardes.

- Modèle 3D original entièrement généré dans Blender et exporté en GLB. Le
  visage est un maillage continu avec volume du nez, du menton et des
  pommettes, yeux en amande, paupières, lèvres, coiffure et tresse améliorées.
  Neuf textures de couleur originales 256² (toile, cuir, peau), intégrées
  dans le GLB puis extraites par Godot, habillent le personnage.
- Squelette de 16 os et surfaces pondérées. Les manches et jambes
  sont des maillages continus, pondérés au coude / genou / hanche ;
  poches, genouillères, bottes, sac à dos et gants sont liés aux os.
  Les poignets disposent de deux articulations supplémentaires.
  Le script Blender reproductible est fourni dans tools/generate_ines.py.
- Le cycle de marche/course se synchronise sur la vitesse réelle.
  Cinématique inverse analytique à deux segments pour l'angle des jambes,
  phase d'appui, transfert du pied, flexion du genou, bascule de la
  cheville, contre-balancement des bras, mouvement de tête et tresse.
  Le sol est supposé horizontal (la piste 2,5D actuelle) ; il ne s'agit pas
  d'un solveur de contact sur terrain irrégulier ou de capture de mouvement.
- Montée et descente du saut, réception amortie, prise de rebord, remontée,
  poussée du contrepoids et geste d'interaction ont leurs poses dédiées.
  Les positions sont décoratives : la capsule et les contrôles restent
  exactement ceux du scénario V10.

### Vérifications
Le test Godot vérifie que le squelette et les surfaces pondérées sont
effectivement présents, puis exerce le déplacement, le saut, la prise de
rebord, la galerie, le contrepoids et les deux chapitres. Le test de
sauvegarde est inchangé. Le workflow produit 19 vues écran et 7 aperçus
PC VR mono en Full HD, dont cinq vues rapprochées du véritable personnage
en jeu (poses mises en scène par les fonctions normales d'animation).
Le personnage conserve un style semi-réaliste et n'a pas d'expressions
faciales animées ni de mocap. Vérification du débit et rendu stéréoscopique
sur matériel réel encore nécessaire.


## V12 — Lumière, atmosphère et eau

- Éclairage progressif par zone : ocre et or dans le temple, bleu dans les
  résonances, turquoise et contre-jour dans la citerne. Une transition douce
  suit la position d’Inès sans changer le déplacement/cadrage.
- Sources de lumière localisées, faisceaux 3D à bords doux dans l’arrière-plan,
  poussières animées en Ultra écran. Les faisceaux sont des maillages
  transparents en espace monde (pas du raymarching volumétrique).
- Nouveau shader d’eau à quatre ondes, pente analytique, Fresnel, détails de
  rive et reflets du décor. Le ciel de réflexion est un atlas de six vraies
  vues 384 × 384 capturées dans la citerne de Godot : pas une image inventée.
  L’échantillonnage tient compte de la direction de réflexion et corrige
  approximativement la parallaxe avec une boîte. L’atlas reste statique :
  Inès et les objets mobiles ne sont pas reflétés en temps réel par celui-ci.
  Les sources directes produisent des reflets spéculaires dynamiques.
- L’Ultra sur PC Forward+ active aussi les réflexions écran du moteur sur
  les surfaces compatibles. Pas de SSR en PC VR ni Android ; la texture
  de réflexion reste utilisable sur tous les moteurs.
- Performance : sources et faisceaux supplémentaires désactivés, shader
  simplifié, pas de poussière. Équilibré : faisceaux et sources localisées.
  Ultra : poussière sur écran et effets Forward+ déjà existants.
  Le casque conserve ses protections (sans post-effets écran coûteux).
- Recréer l’atlas après une modification importante de la citerne :
  `godot --path . --rendering-method gl_compatibility --audio-driver Dummy -- --bake-water-reflection`.
  Un affichage graphique est nécessaire. Le mode de capture n’écrit pas de
  progression. Réimporter ensuite les textures avec Godot.
- La CI produit 20 captures écran et 8 aperçus PC VR mono, Full HD. Les
  fichiers 27 et 28 montrent la réflexion de la citerne. Les tests de
  scénario, sauvegarde et VR mono sont conservés. Les tests de shader sont
  également contrôlés dans les logs des captures.
- Les captures locales sont du rendu OpenGL Compatibility logiciel ;
  l’Ultra Forward+, l’APK sur Samsung et le rendu stéréo Quest 3 doivent
  être testés sur les appareils réels. Aucun changement de sauvegarde
  ni de mécanique d’énigme.


## V13 — Les ruines habitées par le temps

- Deux sculptures originales (gardien masqué et scribe à tablette), modélisées
  en 3D avec drapés, manteaux, bords de capuchon, visages sculptés et symboles
  propres au jeu. Cinq placements, trois surfaces par statue, matériaux
  triplanaires de pierre et bronze. Reproductibles avec
  `blender -b -t 2 -P tools/generate_veilleurs.py -- assets/environment`.
- Alcôves, socles, corniches, aqueduc brisé, salle astronomique et archéologie
  de la citerne différencient les zones. La V13 ne change ni les collisions,
  ni les commandes, ni l'histoire, ni les puzzles. Pas de corps physique dans
  la nouvelle couche décorative.
- 2 102 feuilles de vraie géométrie, regroupées en trois MultiMeshes. Les
  plantes sont disposées en grappes contre les ruines, avec tiges et frondes.
  Shader de mouvement discret et nervure. Les niveaux de qualité affichent
  respectivement 35 %, 70 % et 100 % des feuilles ; le PC VR est plafonné à
  70 %. Les petites décorations sont désactivées en performance.
- Trois cascades en maillages animés, sans copie d'écran ni distorsion
  post-traitement. Une dans le ravin et deux dans la citerne. La hauteur des
  cascades de citerne et leur mousse suivent le véritable niveau du puzzle,
  sans changer l'écoulement logique, la physique ni la sauvegarde. Sur mobile
  et VR, le détail du shader et le vent sont réduits.
- Recalcul de l'atlas de réflexion V12 à partir du nouveau décor de Godot.
  Les trois cascades sont des effets visuels : elles n'alimentent pas
  physiquement les bassins. Le rendu reste stylisé, non photoréaliste.
- La CI produit 24 captures écran et 9 aperçus PC VR mono, Full HD. Les
  vues 29 à 33 montrent la nouvelle architecture, les sculptures et le ravin.
  Nouveaux tests de géométrie, densité des feuilles, niveau des cascades,
  absence de collision, vérification des nouveaux shaders à l'écran.
- Rendu local OpenGL Compatibility, réactivité et binaires sur vrais appareils
  à valider. Les vues mono VR ne constituent pas une capture stéréo du casque.

## V14 — Matières et immersion sonore

- Douze textures PBR originales, procédurales, avec calcaire et roche de
  grotte en 2048 × 2048, bronze et bois en 1024 × 1024. Génération
  reproductible avec `python tools/generate_materials_v14.py`.
  Fissures, pores, microrelief, dépôts minéraux, oxydation et fibres.
  Les textures *_roughness.png sont désormais des cartes RGB : rouge =
  rugosité, vert = occlusion des cavités, bleu réservé. Projection
  triplanaire en espace monde. Normal maps et occlusion désactivées en
  Performance ; la couleur reste enrichie à tous les niveaux.
- Roche humide utilisée dans les masses de la citerne et reflets du décor
  recalculés. Le rendu demeure une proposition artistique stylisée ; les
  textures ne sont ni photographies ni scans.
- Les sept torches du premier temple utilisent des rubans 3D croisés,
  silhouette et turbulence animées, avec lumières vacillantes. Pas de sprite
  plaqué à la caméra, ni nouveau collider. Détail simplifié en Performance.
- Trois sons originaux créés avec Sound, sans morceau de musique repris :
  souffle et réverbération du temple (~30,6 s), cascade (~13,15 s), pas sur
  pierre (~0,32 s). Boucles raccordées en fondu circulaire, Ogg Vorbis
  44,1 kHz. La cascade et les pas sont mono pour la spatialisation 3D.
  Les WAV et fichiers de continuation originaux restent séparés du dépôt ;
  `tools/prepare_audio_v14.py` décrit la préparation. Les boucles d'eau
  suivent les trois cascades existantes et leurs positions réelles.
- L'écouteur 3D suit Inès sur écran et la caméra du casque en PC VR.
  Le souffle baisse doucement dans la citerne et au menu/pause, les pas
  suivent la distance parcourue au sol (variation de hauteur et gain).
  Réglage persistant Son : coupé, 35 %, 70 %, 100 % ; dans le menu/pause
  PC VR, touche Y. Aucun changement de progression.
- GitHub Actions : tests de ressources 2K, occlusion, torches, décodage
  et lecture audio sur pilote factice, volumes, écouteur et sources. La
  CI produit 25 captures écran et neuf aperçus PC VR mono, Full HD.
  La vue 34 rend la pierre et les flammes en gros plan. Les fichiers
  EXE/APK sont générés par la CI ; qualité sonore à l'écoute, stéréo XR
  et performances sur Samsung et RTX/Quest doivent être validées en jeu.
