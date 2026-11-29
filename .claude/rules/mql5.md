---
paths:
  - "Experts/**/*.mq5"
  - "Include/**/*.mqh"
---

# Règles MQL5 (chargées seulement quand on touche un .mq5 / .mqh)

- Grille / martingale : calculer le prochain lot à partir du dernier lot réellement ouvert, puis normaliser au `SYMBOL_VOLUME_STEP`.
- Ordres en attente : supprimer et replacer en une seule passe par tick, sans boucle `Sleep()`.
- Boucles sur positions : parcourir de `PositionsTotal()-1` à `0` (sens inverse) pour pouvoir fermer pendant la boucle.
- Fermeture de panier : calculer le profit global (profit + swap + commission) par sens et par magic.
- Ne jamais utiliser `OrderSend` brut quand `CTrade` suffit.
- Garder `OnTick()` léger : tout le calcul lourd dans des fonctions séparées, appelées sur nouvelle bougie si possible.
- Fichiers `.set` : encodage UTF-16 LE, une ligne `Nom=valeur` par input.
