---
name: "mql5-verification"
description: "Vérifier un EA MQL5 avant de livrer une nouvelle version : compilation, inputs et .set, points de risque, garde-fous, changelog, plan de backtest, verdict VALIDÉ/REFUSÉ."
---

<!-- Adapté du skill ECC « verification-loop » (MIT, github.com/affaan-m/ECC) pour MetaTrader 5. -->

# Vérification d'un EA MQL5

À lancer avant de déclarer une version terminée. Toutes les phases sont obligatoires ; une phase sautée est notée « NON FAIT », jamais « OK ».

## Phase 1 — Compilation

Si MetaEditor est accessible : `metaeditor64.exe /compile:"MQL5\Experts\MonEA_v2.3.mq5" /log`, puis lire le `.log` : **0 erreur, 0 warning**. Un warning de conversion (`possible loss of data`) se corrige, il ne s'ignore pas. Sinon, relire à la main signatures, types et `#include`, et dire clairement que l'utilisateur doit compiler lui-même.

## Phase 2 — Inputs et .set

- Chaque `input` a un nom `InpXxx`, un commentaire d'unité (points, $, %, nombre) et une valeur par défaut sûre.
- Le `.set` livré contient **tous** les inputs, avec les mêmes noms, encodé en UTF-16 LE.
- Fichier nommé `Nom_vX.YY.mq5`, `#property version` incrémentée, bloc CHANGELOG en tête.
- Les inputs renommés ou supprimés depuis la version précédente sont listés dans le changelog.

## Phase 3 — Points de risque

Rechercher et contrôler chaque occurrence :
- `OrderSend`, `trade.Buy/Sell/PositionClose` → `ResultRetcode()` testé contre `TRADE_RETCODE_DONE` ?
- `PositionsTotal`, `OrdersTotal` → filtre magic number **et** symbole ? boucle de fermeture parcourue à l'envers ?
- `CopyBuffer`, `CopyRates` → retour testé (−1 ou trop peu de valeurs) ?
- Lot → normalisé avec `SYMBOL_VOLUME_MIN/MAX/STEP` et plafonné par la marge libre ?
- SL, TP, pas de grille → respectent `SYMBOL_TRADE_STOPS_LEVEL` / `FREEZE_LEVEL` ?
- Variables d'état (niveau, prix de référence, dernier lot) → mises à jour **seulement après** confirmation de l'ordre ?
- Profit du panier → profit + swap + commission ?

## Phase 4 — Garde-fous présents

Lister les garde-fous présents (lot max, niveaux max, DD ou stop d'équité, filtre de spread) et vérifier qu'ils fonctionnent. Un garde-fou **absent** ne fait pas échouer la vérification et n'est jamais ajouté sans demande : il est signalé comme risque. Seul point obligatoire : l'état est reconstruit depuis les positions ouvertes au redémarrage (`OnInit`).

## Phase 5 — Diff avec la version précédente

Comparer avec la version N-1 : chaque changement doit figurer dans le changelog. Un changement non documenté = échec.

## Phase 6 — Plan de backtest

Donner la configuration exacte (symbole, TF, période, modèle « ticks réels », dépôt, `.set`) et les critères attendus. Ne jamais prétendre qu'un backtest a été lancé s'il ne l'a pas été.

## Rapport

```
VÉRIFICATION — MonEA v2.3
Compilation :   OK (0 erreur, 0 warning)
Inputs / .set : OK (42 inputs, .set complet)
Points risque : ATTENTION (1 CopyBuffer non testé, ligne 288)
Garde-fous :    OK (3 présents et actifs ; absent : filtre de spread — signalé)
Diff/changelog: OK
Backtest :      À LANCER par l'utilisateur

Statut : REFUSÉ — corriger la ligne 288 puis relancer
```

Statut **VALIDÉ** seulement si les phases 1 à 5 sont toutes OK.