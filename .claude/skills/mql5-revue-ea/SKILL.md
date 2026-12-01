---
name: "mql5-revue-ea"
description: "Relire le code d'un EA MQL5 (.mq5/.mqh) : risques de trading, erreurs avalées, ordres refusés sans log, état de grille faux. Rapport par gravité et verdict Valider/Attention/Bloquer."
---

<!-- Adapté des agents ECC « cpp-reviewer » et « silent-failure-hunter » (MIT, github.com/affaan-m/ECC) pour MQL5. -->

# Revue d'un EA MQL5

Utilisé seul, tu relis sans réécrire. Appelé depuis `mql5-ea-version`, c'est ce skill-là qui applique les corrections CRITIQUE et ÉLEVÉ. Chaque problème : fichier:ligne, gravité, scénario concret sur le compte, correction minimale.

## CRITIQUE — argent réel en jeu

- **Ordres** : chaque `OrderSend` / `CTrade::Buy/Sell/PositionClose/PositionModify` teste `ResultRetcode()` (`TRADE_RETCODE_DONE`, `PLACED` pour les ordres en attente). Un `bool` à true ne suffit pas.
- **Volume** : lot normalisé avec `SYMBOL_VOLUME_MIN/MAX/STEP`, martingale plafonnée par un lot max et par la marge libre (`OrderCalcMargin`, `ACCOUNT_MARGIN_FREE`).
- **Prix et distances** : SL, TP, pas de grille ≥ `SYMBOL_TRADE_STOPS_LEVEL` / `FREEZE_LEVEL`, prix passés par `NormalizeDouble(p,_Digits)`.
- **Unités** : pas de confusion `_Point` / pip / dollar sur XAUUSD ; chaque input de distance a une seule unité documentée.
- **Filtrage** : toute boucle sur les positions filtre `POSITION_MAGIC` **et** `POSITION_SYMBOL` ; les fermetures parcourent la liste à l'envers.
- **Hedging** : la logique BUY+SELL simultanés vérifie `ACCOUNT_MARGIN_MODE_RETAIL_HEDGING`.
- **Garde-fous existants** : si l'EA a un DD max, un nombre max de niveaux ou un stop d'équité, ils sont appliqués **avant** d'ouvrir un nouveau niveau. Un garde-fou **absent** n'est pas un bug : le noter dans « Risques à connaître », sans l'ajouter de soi-même.
- **Profit du panier** = profit + swap + commission.
- **État** : niveau, prix de référence, dernier lot mis à jour **seulement après** confirmation de l'ordre ; panier pas déclaré fermé si une position a refusé de se fermer.

## ÉLEVÉ — échecs silencieux et bugs fréquents

- `CopyBuffer` / `CopyRates` non testés ; handle `INVALID_HANDLE` non vérifié ; indicateur à 0 ou `EMPTY_VALUE` pris pour un signal.
- `GetLastError()` absent ou sans `ResetLastError()` ; échec qui fait juste `return;` sans `PrintFormat` (retcode, prix, lot, niveau).
- Lot à 0 ou négatif « corrigé » en lot minimum sans log ; `Ask`/`Bid` à 0 utilisé pour calculer des prix.
- Retcodes non traités : `REQUOTE`, `PRICE_OFF`, `NO_MONEY`, `INVALID_VOLUME`, `INVALID_STOPS`, `MARKET_CLOSED`, `TRADE_DISABLED`, `LIMIT_POSITIONS`. Nouvelles tentatives à l'infini à chaque tick, ou aucune.
- Handles créés dans `OnTick` au lieu de `OnInit`, jamais libérés dans `OnDeinit`.
- `ArraySetAsSeries` oublié ; détection de nouvelle bougie fragile.
- État non reconstruit depuis les positions ouvertes dans `OnInit` (changement de TF, redémarrage).
- Division par zéro possible ; comparaison de `double` avec `==`.

## MOYEN — qualité

- Calcul lourd à chaque tick au lieu de chaque bougie ; `Print` en rafale.
- Inputs mal nommés ou défauts dangereux (martingale sans plafond, DD max = 0).
- Blocs BUY/SELL dupliqués ; warnings de compilation.

## Format

```
[CRITIQUE] Niveau compté malgré un ordre refusé
Fichier : GoldTrap_SmartMartingale.mq5:356
Scénario : si le broker refuse le niveau 4 (NO_MONEY), g_level passe quand même à 4 ; le niveau 5 s'ouvre ensuite avec un lot multiplié.
Correction : n'incrémenter g_level que si trade.ResultRetcode()==TRADE_RETCODE_DONE, sinon PrintFormat(retcode, lot, prix).
```

Section « Risques à connaître » : garde-fous absents (lot max, niveaux max, DD), exposition en marge ou stop-out — signalés, jamais ajoutés sans demande.

Tableau final CRITIQUE / ÉLEVÉ / MOYEN avec nombres, puis verdict : **Valider** (ni CRITIQUE ni ÉLEVÉ), **Attention** (ÉLEVÉ ou MOYEN seulement), **Bloquer** (au moins un CRITIQUE).