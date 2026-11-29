---
description: Crée la version suivante d'un EA avec les changements demandés
argument-hint: <NomEA> <changements à faire>
---

EA et changements : $ARGUMENTS

1. Trouve la dernière version de cet EA dans `Experts/`.
2. Copie-la en version +0.01 (fichier et `#property version`). Ne touche pas à l'ancienne.
3. Applique uniquement les changements demandés.
4. Mets à jour le bloc CHANGELOG en tête de fichier.
5. Lance l'agent `mql5-reviewer` sur le nouveau fichier et corrige les points bloquants.
6. Si de nouveaux inputs existent, génère le `.set` correspondant dans `Sets/`.
7. Résume : version, changements, comment tester.
