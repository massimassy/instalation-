---
description: Agent principal (Sonnet) — écrit le paquet de la phase N, l'envoie à l'implementer (Haiku), juge le résultat
argument-hint: <numéro de phase>
model: sonnet
---

Phase : $ARGUMENTS

1. Lis l'entrée de cette phase dans `specs/roadmap.md`.
2. Écris le paquet de passation dans ce format exact :
```
Phase:   <N> · <titre>
Fichiers: <chemins exacts>
Faire:   <actions précises>
Ne pas:  toucher aux phases précédentes, ajouter des librairies
Réécrire: fichier complet avec Write, jamais Edit
Test:    "$METAEDITOR" /compile:"<fichier.mq5>" /log:"<fichier.log>" puis lire le log (0 errors)
Rapport: réussi/échec + ce qui a changé. Ne corrige pas.
```
3. Envoie-le à l'agent `implementer`.
4. Juge son rapport et relis le fichier. Si c'est faux, renvoie un NOUVEAU paquet de correction (pas une conversation).
5. Quand c'est vert, coche la phase dans la roadmap et donne-moi : ce qui est fait, ce que je dois vérifier en backtest.
