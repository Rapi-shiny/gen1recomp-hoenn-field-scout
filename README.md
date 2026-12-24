# Hoenn Field Scout

Hoenn Field Scout ajoute un radar de terrain à **Pokémon Rubis, Saphir et Émeraude** dans Gen1Recomp Deluxe. Le radar lit les tables de rencontres du jeu et de la zone en cours. Les libellés de l’interface sont en anglais.

## Installation

1. Utilise **Gen1Recomp Deluxe v0.4.20** ou une version compatible plus récente.
2. Télécharge le ZIP de la [dernière release](../../releases/latest). Dans le lanceur, choisis **MODS → Import mod .zip** et sélectionne l’archive sans l’extraire.
3. Active **Hoenn Field Scout** pour le jeu voulu, puis lance ou relance ce jeu.

Le mod demande `engine_internals` pour lire le terrain et relier le radar au moteur des rencontres.

## Mettre à jour le mod

Si tu as la v0.1.3 ou une version antérieure, retire-la du lanceur, importe une fois le ZIP de la v0.1.4 ou d’une version ultérieure, puis réactive le mod pour ton jeu.

Ensuite, dans le lanceur, utilise **MODS → Check for updates**, puis **Update** sur la ligne de **Hoenn Field Scout** lorsqu’une nouvelle version est proposée.

## Chercher un Pokémon

Après avoir reçu le Pokédex, ouvre **START → SCOUT**. Le radar affiche les espèces locales, leurs habitats et la progression des captures. Les espèces inconnues restent anonymes. Choisis une espèce déjà vue et appuie sur **A** pour la chercher.

- Marche vers la case signalée en suivant la direction et la distance du radar. Une ombre animée marque la case cible si elle se trouve dans l’herbe. La rencontre se déclenche sur cette case. Courir à proximité ou prendre le vélo fait fuir la cible.
- Cherche à pied pour les espèces terrestres, y compris dans les grottes. Cherche en utilisant Surf pour les espèces aquatiques ou accessibles à la pêche. Les espèces des rochers sont répertoriées dans le radar.
- Une fois le radar ouvert pour la première fois, il peut signaler spontanément un Pokémon sauvage. Les signaux expirent si tu t’éloignes, changes de carte ou entres dans un autre combat.
- Après la première ouverture du radar, chaque rencontre sauvage augmente le rang de recherche de l’espèce. Les rangs sont enregistrés avec ta sauvegarde. Capturer ou vaincre une cible prolonge sa chaîne de recherche. La fiche de l’espèce suivie affiche la chaîne en cours. Les autres espèces identifiées affichent zéro. Prendre la fuite ou perdre la trace coupe la chaîne.
- Un rang ou une chaîne élevée peut améliorer le niveau, le potentiel (IV), les chances de trouver une capacité Œuf et les chances de rencontrer un Pokémon chromatique. Les capacités Œuf dépendent des données du jeu importées par Gen1Recomp.

Le radar révèle progressivement le niveau, le potentiel, une capacité Œuf éventuelle ou le talent normal. La version GBA utilise les talents de troisième génération.

## Commandes

| Dans SCOUT | Action |
| --- | --- |
| Haut / Bas | Choisir une espèce |
| Gauche / Droite | Parcourir la liste par page |
| A | Chercher l’espèce sélectionnée |
| B ou START | Revenir au terrain |
| SELECT | Annuler le signal en cours et revenir au terrain |

## Validation

Depuis la v0.1.1, le radar et les indications sur le terrain sont dessinés au niveau de la fenêtre. La densité du texte s’adapte à la taille de l’affichage.

Les tests hors partie utilisent le code du gestionnaire de rencontres, des événements et des menus de Gen1Recomp v0.4.20 avec des cartes et des combats simulés. Les parties complètes et le rendu sur les trois jeux restent à vérifier.

## Publier une version

Incrémente la version dans `manifest.json`, puis lance **Actions → Publish mod release** sur `main`. Le workflow construit le ZIP et le joint à la release pour que Gen1Recomp puisse le télécharger.
