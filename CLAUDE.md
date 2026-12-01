# Projet : Expert Advisors MT5 (MQL5) — XAUUSD

## Contexte
- Je développe des EA MetaTrader 5 en MQL5, surtout sur l'or (XAUUSD) : grilles, martingale, hedging BUY/SELL, DCA.
- Chaque EA évolue version par version (ex. GoldTrap v3.53 → v4.04). Je teste en backtest dans le Strategy Tester de MT5.
- Langue de travail : français. Commentaires du code en français.

## Façon de travailler (4 règles)
1. **Réfléchir avant de coder** : si la demande est floue (quel sens, quel lot, quel déclencheur), dis ce qui est ambigu et propose 2-3 options avant d'écrire du code. Si une solution plus simple existe, dis-le.
2. **Le plus simple d'abord** : le minimum de code qui fait ce qui est demandé. Pas de fonction « au cas où », pas d'input en plus non demandé.
3. **Changements chirurgicaux** : ne modifie que les lignes liées à la demande. Ne touche pas au style, aux commentaires ni au code voisin, même s'il te semble mal fait (signale-le seulement).
4. **Objectif vérifiable** : avant de coder, écris le critère de réussite (ex. « compile sans erreur » + « en backtest, le panier se ferme dès +X $ »). Puis boucle : compiler → lire les erreurs → corriger, jusqu'à ce que ce soit vert. Dis clairement ce que tu n'as pas pu vérifier (backtest à faire par moi).

Exception : pour une petite correction évidente (faute de frappe, valeur par défaut), pas besoin de tout ce processus.

## Demandes et coûts
- Un seul livrable par demande. Si la demande est grosse, passe par `/roadmap` puis `/phase N`.
- Lis toujours `specs/` avant un gros changement : c'est la source de vérité.
- Bon modèle pour chaque tâche : Opus planifie et fait la revue complète, Sonnet orchestre, l'agent `implementer` (Haiku) code une phase à la fois.

## Règles de code MQL5
- Toujours partir de la dernière version qui fonctionne. Ne pas réécrire la logique de trading sans que je le demande.
- Chaque modification = nouvelle version : incrémenter `#property version` et le nom de fichier (`Nom_vX.YY.mq5`). Ne jamais écraser l'ancienne version.
- En tête de fichier : un bloc `CHANGELOG` qui liste ce qui change dans la version.
- Utiliser `CTrade` (`#include <Trade\Trade.mqh>`), un `MagicNumber` en input, et filtrer les positions par symbole + magic.
- Normaliser prix et lots : `NormalizeDouble`, `SYMBOL_VOLUME_STEP`, `SYMBOL_VOLUME_MIN/MAX`, `SYMBOL_TRADE_STOPS_LEVEL`.
- Vérifier le retour de chaque ordre (`ResultRetcode()`), logguer les erreurs avec `Print`.
- Inputs regroupés avec `input group "..."`, noms clairs en français.
- Le code doit compiler sans erreur ni warning dans MetaEditor.

## Mes choix de conception
- Les EA tournent 24h/24, sans pause automatique, sauf si je demande une option.
- N'ajoute pas de limite (lot max, drawdown, filtre spread/marge) que je n'ai pas demandée ; si tu vois un risque réel (marge, stop-out), dis-le dans ta réponse.

## Livrables
- Le fichier `.mq5` complet (jamais d'extrait partiel), plus un fichier `.set` si les réglages changent.
- Un court résumé : ce qui a changé, comment tester (symbole, timeframe, période, modèle "Every tick based on real ticks").

## Architecture des EA (modules traçables)
- Séparer le code en modules : SIGNAL (trouve l'entrée), FILTRE (contrôles avant d'entrer), LOT (taille), EXECUTION (ordres), SORTIE, JOURNAL.
- Chaque décision importante passe par `Include/DecisionLog.mqh` avec sa raison, pour pouvoir retracer un trade à l'envers.

## Contrôles automatiques des EA (à coller dans votre CLAUDE.md)
À chaque EA MQL5 créé ou modifié, sans attendre de demande :
1. Lancer l'agent `mql5-reviewer` puis `mql5-silent-failure-hunter` ; corriger directement les points CRITIQUE et ÉLEVÉ.
2. Lancer le skill `/mql5-verification` ; ne livrer qu'une version VALIDÉE.
3. Ajouter tout résultat de backtest à `optim/ledger.jsonl` selon `/mql5-optim-ledger`.
4. Pour une grosse évolution, commencer par l'agent `mql5-planner`.
Garde-fous absents (lot max, niveaux max, DD) : les signaler, ne jamais les ajouter sans demande.
Version suivante : `Nom_vX.YY.mq5`, +0.01, CHANGELOG en tête, .set en UTF-16 LE.

## Leçons apprises
<!-- Après chaque erreur ou correction, Claude ajoute ici UNE ligne qui l'aurait évitée. -->

## Organisation
- `Experts/` : sources `.mq5` par EA et par version
- `Include/` : fichiers `.mqh` communs
- `Sets/` : réglages `.set`
- `Rapports/` : rapports de backtest
