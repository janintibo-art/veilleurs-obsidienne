# Direction de développement

## Identité
Les Veilleurs d’Obsidienne : aventure archéologique, anticipation, mystère.
Le jeu est original. Les inspirations sont les genres du jeu d’aventure,
de l’exploration cinématique et de la plateforme : pas de reprise de personnages,
de niveaux ou d’éléments d’identité de franchises existantes.

## Intentions
- Récit à suspense, aucun guidage excessif.
- Énigmes logiques qui font partie du décor et de l’histoire.
- Déplacements lisibles et physiques : élan maîtrisé, sauts, puis escalade,
  suspension, glissade, franchissement et interactions contextuelles.
- Grands décors 3D vus principalement de profil : cadrages cinématiques,
  perspective, matières détaillées, profondeur, lumière et ambiance.
- PC : objectif 4K native sur RTX 4070, choix de qualité, manette et clavier.
- Android : objectif 30–60 images/s selon qualité et matériel ; contrôles larges,
  rendu portable, test réel sur le Samsung du développeur.

## Histoire proposée
1. Le temple du signal : première relique et voix du futur.
2. La cité renversée : jouer sur les mécanismes et l’orientation du décor.
3. Le marché des heures : déduire des indices à partir d’échos contradictoires.
4. La forêt mécanique : circuits, déplacements sur des structures mobiles.
5. Le musée de l’impossible : une réalité effacée, décisions de parcours.
6. L’observatoire des veilleurs : résoudre le paradoxe, découvrir qui a envoyé la voix.

## Fonction centrale : écho
La relique révèle une trace d’une action passée ou à venir dans une pièce.
En V1 elle donne une séquence de stèles. Ensuite, prévoir des silhouettes
de mémoire superposées, des passages cachés et des modifications temporaires
du décor. Limiter l’usage pour conserver l’enquête et la réflexion.

## Étapes envisagées
- V1 : base technique et parcours complet en miniature (trois stèles, pièges).
- V2 : remplacer le personnage géométrique par un personnage original animé
  (modèle, rig, course, saut, réception et accrochage), mettre en place modèles
  et matériaux haute résolution du temple, soigner le cadrage graphique,
  ajouter son ambiant original et bruitages détaillés.
- V3 : déplacement avancé, collisions solides, système de dialogues et journal
  des indices, mécanique d’écho visible en 3D.
- V4 : premier chapitre long et travaillable, contrôle des performances PC et
  Android, réglages d’accessibilité (taille tactile, remappage).
- V5+ : chapitres variés, écriture, sauvegarde durable, tests et optimisation.

## Critères avant diffusion
- Aucun blocage de progression, points de reprise testés.
- Sauts et contrôles tactiles fiables.
- Retours visuels des mécanismes explicites.
- Profilage 1080p/1440p/4K sur PC et téléphone en paysage.
- Il faut distinguer la qualité visuelle cible (future) du prototype procédural
  actuellement livré, qui n’a pas encore de personnage réaliste ni de textures
  photographiques.

## V5 - Cible plateforme ajoutée
PC VR Quest 3 via un EXE OpenXR indépendant. Garder la plateforme
cinématique 2,5D et permettre un point de vue stéréoscopique et libre à
l'intérieur d'une galerie de visite. Commandes Touch, HUD en 3D et
repositionnement confortable avec fondu. Le rendu et le confort doivent être
testés en vrai casque avant de développer des mécaniques gestuelles.
Les prochaines versions amélioreront modèles 3D, textures, animation et
architecture, avec captures réelles depuis le moteur à chaque modification.


## V6 - Première passe graphique du prototype
Inès possède un modèle articulé original, des accessoires et des animations
procédurales de déplacement. Calcaire texturé, dalles, reliefs, feu et
végétation donnent plus de matière au temple. Le rendu reste stylisé.
Continuer ensuite avec un vrai système d'accrochage, des animations plus
naturelles, des salles moins répétitives et des énigmes intégrées au décor.
Les performances et les exports sur les appareils réels sont à vérifier.


## V7 — Évolution de la jouabilité
Galerie effondrée escaladable, récupération des sauts courts sur les rebords
du premier ravin, pose suspendue et remontée en deux phases avec capsule.
Tolérance de saut, commandes partagées (PC, tactile, PC VR). Énigme physique
du contrepoids sur rail : aligner le chariot et le socle pour déverrouiller
l'observatoire. Prologue et logique des stèles conservés. Les prochaines
étapes sont le journal des indices, une salle nouvelle et des animations plus
naturelles, ainsi que l'enrichissement des ambiances sonores originales.


## V8 — Chapitre I, chambre des résonances
La voix enregistrée par l'observatoire ouvre une nouvelle salle. Trois
miroirs réglables réfléchissent le rayon discret selon leurs angles ; seul
un trajet correct alimente le récepteur et libère la porte du cœur de mémoire.
Une inscription et le carnet d'Inès enrichissent l'enquête. La carte finale
révèle le nom d'Inès et un autre sanctuaire. Le carnet fonctionne sur PC,
Android et PC VR, conserve les notes de la partie et suspend les déplacements.
Suite proposée : ajouter sauvegardes/points de reprise entre sessions, un
second lieu visuellement différent et des ambiances sonores originales.

## V9 — Chapitre II, citerne des Veilleurs et sauvegarde
La grotte prolonge la carte au-delà de la chambre des résonances. Une énigme
de conservation d'eau pilote deux bassins et un ponton à collision réelle.
Une fois le niveau équilibré, le verrou s'ouvre ; l'archive raconte la suite.
Progression locale versionnée, reprise à un repère sûr, carnet reconstitué,
copie de secours validée et confirmation avant nouvelle partie.
Continuer ensuite par le lac souterrain, des scènes plus riches en géométrie
originale et une passe sonore originale. L'objectif Ultra HD reste distinct
du rendu logiciel de vérification et de l'optimisation Android/Quest.

## V10 — Passe graphique originale
Refonte visuelle sans changer les collisions ni le scénario V9. Matériaux
PBR de calcaire fissuré, roche humide, bois et bronze patiné, coque de
grotte sculptée et formations naturelles, eau animée, détails de maçonnerie
et éclairage local. Les profils Performance, Équilibré et Ultra restent
disponibles. L'indication des niveaux de bassins est lisible en PC VR.
Prochaine passe souhaitable : améliorer davantage le modèle et les animations
d'Inès, enrichir les ruines avec des assets 3D originaux et développer
l'ambiance sonore. Valider fluidité et rendu sur PC, téléphone et casque.

## V11 — Inès : personnage pondéré sur squelette
Nouveau GLB original Blender ; visage continu, cheveux et vêtements
texturés, seize os, articulations des poignets et déformation pondérée
des manches et jambes. Cinématique inverse analytique des jambes avec
phase d'appui et de transfert, gestes et poses propres aux actions. La
capsule et le parcours V10 restent identiques. Suite : ambiance sonore
originale puis approfondissement du personnage et extension du scénario
après mesures de fluidité sur PC, Android et PC VR.


## V12 — Atmosphère cinématographique et reflets portables
La V11 et ses animations originales sont conservées. Lumières par zone,
faisceaux 3D, poussière et nouvelle eau avec pente analytique. Reflets
statique par atlas de six vues réelles du jeu, Fresnel, correction approximative
de parallaxe et spéculaire dynamique. SSR sur PC Forward+ Ultra uniquement ;
sans SSR ni poussière en PC VR. Objectif artistique : contraste chaud/froid,
profondeur sans masquer les énigmes, pas encore photoréalisme. Refaire
l’atlas si la disposition des décors change. Tests réels sur appareils
toujours indispensables.


## V13 — Ruines et végétation
Cinq statues fondées sur deux modèles sculptés originaux (gardien et scribe),
alcôves et reliefs dédiés, aqueduc brisé, frondes et lierre véritablement
modélisés, 3 cascades en 3D. Le niveau du puzzle de la citerne commande
la longueur visuelle de deux cascades. Nouveau reflet statique du décor,
profils de détail PC/mobile/VR. Le parcours/sauvegarde V12 sont préservés.
Le décor ne crée aucun collider ; les objets restent hors du plan de jeu.

## V14 — Matériaux 2K, torches et son
Cartes PBR originales calcaire/grotte 2K et bois/bronze 1K, rugosité R et
occlusion G empaquetées, relief et occlusion désactivés en Performance.
Flammes procédurales en trois rubans orientés dans le monde, lumière
vacillante. Trois enregistrements originaux compressés en Ogg Vorbis :
ambiance stéréo, cascade et pas mono 3D ; volume persistant, Y dans le menu
PC VR, écouteur Inès sur écran et caméra active en VR. Aucun changement de
parcours, collision, énigme ou sauvegarde. 25 captures et 9 aperçus VR mono.
Vérifier mixage réel, fluidité et graphismes sur les appareils cibles.
