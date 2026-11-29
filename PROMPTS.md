# Bien demander à Claude Code

## 5 règles
1. **Capture d'écran** : glissez une capture (graphique MT5, rapport de backtest, erreur) et dites « corrige ça » ou « reproduis ce comportement ».
2. **Décrivez le résultat, pas les étapes**
   - ❌ « Ajoute une variable, puis une boucle, puis un if… »
   - ✅ « Je veux que le panier BUY se ferme dès que le profit global atteint 5 $. »
3. **Le contexte est dans les fichiers** : `CLAUDE.md` (règles) et `specs/` (mission, stack, roadmap). Évitez « rends-le meilleur » : soyez précis.
4. **Une pièce à la fois** : une phase → je teste → « en backtest, il ouvre 2 fois la même position, corrige » → phase suivante.
5. **Laissez Claude vous interviewer** : `/entretien <ce que je veux>`.

## Économiser (bon modèle pour chaque tâche)
| Rôle | Modèle | Commande |
|------|--------|----------|
| Planifier, revue complète | Opus | `/roadmap` |
| Orchestrer une phase, juger | Sonnet | `/phase N` |
| Écrire le code d'une phase | Haiku | agent `implementer` (automatique) |

Tapez `/cost` avant et après une phase pour comparer.

## Prompts à copier
- `/entretien un EA DCA qui ouvre une position à chaque clôture de bougie`
- `/roadmap GoldTrap ajouter un trailing sur le panier sans changer la v3.53`
- `/phase 1`
- `/nouvelle-version GoldTrap corriger la lenteur de suppression des ordres`
- « Voici la capture de mon rapport de backtest : explique pourquoi le drawdown monte en mars. »
- « Transforme ce dossier de rapports de backtest en un tableau Excel comparatif. »
