---
name: "mql5-optim-ledger"
description: "Tenir un journal des backtests d'un EA MT5 (réglages, résultats, décisions) et bloquer tout passage en réel tant que les tests hors échantillon et de robustesse ne sont pas validés."
---

<!-- Adapté du skill ECC « recursive-decision-ledger » (MIT, github.com/affaan-m/ECC) pour l'optimisation d'EA MT5. -->

# Journal d'optimisation MQL5

Objectif : garder la trace de chaque essai pour ne pas tourner en rond, et empêcher qu'un bon backtest isolé soit pris pour une preuve.

## Fichiers

- `ledger.jsonl` : une ligne JSON par essai, **ajout seulement**, jamais de modification ni de suppression.
- `RESUME.md` : synthèse lisible, régénérée à partir du ledger.

Où les garder :
- **Claude Code** : dans `optim/` du dossier de l'EA.
- **App Claude** : rien ne persiste d'une conversation à l'autre. Renvoyer le `ledger.jsonl` mis à jour à chaque ajout ; s'il n'est pas joint au début d'une session d'optimisation, le demander une fois, sinon en démarrer un nouveau et le dire.

Ne pas confondre avec `journal-decisions-mql5` (CSV des trades écrit par l'EA) : ici on note les essais de backtest. Si ce CSV est fourni, son analyse sert au contrôle « Pire cas ».

## Contenu d'une ligne

```json
{"id":"R014","date":"2026-12-01","ea":"SmartGrid_Martingale_Pro_V2","version":"2.3",
 "symbole":"XAUUSD","tf":"M15","broker":"IC Markets","modele":"ticks réels",
 "periode_in":"2024-01-01/2025-06-30","periode_out":"2025-07-01/2026-11-30",
 "set":"sgm2_R014.set","params_cles":{"GridStep":300,"LotMult":1.4,"MaxLevels":8},
 "profit_in":1840,"dd_max_in_pct":22.5,"pf_in":1.61,"trades_in":412,
 "profit_out":310,"dd_max_out_pct":31.0,"pf_out":1.12,"trades_out":198,
 "marque":"surveiller","raison":"DD hors échantillon > 30 %"}
```

## Marques

- **accepter** : passe tous les contrôles ci-dessous.
- **surveiller** : prometteur, mais un contrôle échoue ou manque.
- **rejeter** : DD trop élevé, profit dû à quelques trades, ou effondrement hors échantillon.
- **à rejouer** : données douteuses (trous d'historique, spread fixe, mauvais modèle de ticks).

## Contrôles avant « accepter »

1. **Hors échantillon** : testé sur une période non utilisée pour l'optimisation ; PF hors échantillon > 1,2 et DD qui n'augmente pas de plus de 50 %.
2. **Robustesse** : les réglages voisins (±10 à 20 % sur pas de grille et multiplicateur) donnent des résultats proches. Un pic isolé = sur-ajustement.
3. **Pire cas** : regarder la pire séquence (plus haut niveau de grille atteint, plus gros DD flottant), pas seulement le profit final.
4. **Conditions réalistes** : ticks réels, spread et commission du broker visé, au moins 100 trades.
5. **Cohérence** : comparer au meilleur essai précédent. Si le nouveau gagnant change complètement de zone de paramètres, rejouer avant d'accepter.

## Règle de promotion

Un essai **accepté** autorise seulement un **compte démo** ou un **petit compte réel au lot minimum**. Un bon backtest, même répété, **n'autorise jamais** le passage en réel à taille normale : c'est toujours une décision explicite de l'utilisateur, notée dans le ledger (`"marque":"promu_reel","raison":"décision utilisateur du …"`).

## Bloc de cohérence à chaque synthèse

```
Meilleur essai actuel : R014 (surveiller)
Identique au meilleur précédent : non (R009)
Hors échantillon validé : non
Robustesse validée : oui
Passage en réel autorisé : NON — hors échantillon à refaire
```