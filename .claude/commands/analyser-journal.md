---
description: Analyse le journal de décisions CSV d'un EA et retrace chaque trade
argument-hint: <fichier _decisions.csv>
model: sonnet
---

Journal : $ARGUMENTS

Écris un script Python qui lit le CSV (séparateur `;`) et calcule — ne fais pas les calculs de tête :
1. Nombre d'entrées, de sorties, d'ordres ignorés et pourquoi (classés par raison).
2. Taux de réussite ET gain moyen / perte moyenne / plus grosse perte : un bon taux de réussite ne suffit pas si quelques grosses pertes effacent tout.
3. Pour chaque cycle (panier) : déclencheur, nombre de niveaux, lot max atteint, raison de sortie, durée.
4. L'écart entre prix demandé et prix obtenu (slippage) moyen.
5. Les 5 trades les plus coûteux, retracés ligne par ligne.
Donne-moi un tableau Excel + 5 lignes de conclusion.
