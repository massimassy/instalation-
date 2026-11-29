---
description: Génère un fichier .set à partir des inputs d'un EA
argument-hint: <fichier.mq5> [nom du profil]
---

Fichier et profil : $ARGUMENTS

Lis tous les `input` du fichier, puis écris `Sets/<NomEA>_<profil>.set` :
- une ligne `Nom=valeur` par input, avec la valeur par défaut du code ;
- encodage UTF-16 LE ;
- liste-moi ensuite les 5 réglages qui ont le plus d'effet sur le risque.
