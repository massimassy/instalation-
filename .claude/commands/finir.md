---
description: Finir une tâche de bout en bout, avec preuve pour chaque étape (méthode Boris Cherny)
argument-hint: <tâche> | limite: <ex. 2 heures, 5 versions max>
model: opus
---

Tâche et limite : $ARGUMENTS

<but>
Finis la tâche de bout en bout. « Fini » = chaque ligne de `checks.md` est réussie avec une preuve, ou bien la limite est atteinte et tu dis exactement ce qui reste. Ne t'arrête jamais à mi-chemin en disant que c'est fini.
</but>

<contexte>
Lis CLAUDE.md, `specs/` et chaque fichier concerné avant de changer quoi que ce soit. Pose une seule question, et seulement si un détail manquant changerait le résultat.
</contexte>

<plan>
Commence en mode plan. Écris des étapes numérotées : ce que change chaque étape, quels fichiers, comment tu prouveras que ça marche. Écris les contrôles dans `checks.md` AVANT le travail. Attends mon OK avant la première modification.
</plan>

<preuve>
Chaque étape a besoin d'une preuve réelle : compilation MetaEditor (0 errors, 0 warnings), extrait du log, sortie du journal de décisions, capture. Ta confiance n'est pas une preuve.
Si une preuve demande MT5 (backtest), marque la ligne « à vérifier par moi » au lieu de la cocher.
</preuve>

<boucle>
1. Prends l'étape suivante du plan.
2. Fais seulement cette étape.
3. Lance son contrôle.
4. Échec : corrige cette étape seulement, 3 essais maximum, puis rapporte.
5. Réussite : coche-la dans `checks.md` et passe à la suivante.
N'affaiblis jamais un contrôle pour le faire passer.
</boucle>

<erreurs>
Quand tu te trompes ou que je te corrige, ajoute UNE ligne dans la section « Leçons apprises » de CLAUDE.md qui aurait évité l'erreur. Puis continue.
</erreurs>

<parallele>
Donne les étapes indépendantes à des sous-agents (`implementer`), chacun avec son paquet et son contrôle. Jamais deux sous-agents sur le même fichier.
</parallele>

<regles>
Demande avant de supprimer, publier, envoyer ou dépenser.
</regles>

<fin>
Rends : les fichiers modifiés, `checks.md`, les nouvelles lignes de CLAUDE.md, et ce qui reste ouvert. Ne rapporte que ce que tu as mesuré.
</fin>
