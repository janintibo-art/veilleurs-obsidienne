# Les Veilleurs d’Obsidienne — V1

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
- Activer l’observatoire. Fin du prototype.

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
Les deux résultats seront sous **Actions > Compilation > Artifacts**.
Le ZIP source V1 ne contient pas ces binaires. Une clé de test créée sur un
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
