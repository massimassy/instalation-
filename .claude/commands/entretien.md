---
description: Claude m'interviewe avant de construire (une question à la fois)
argument-hint: <ce que je veux>
---

Je veux : $ARGUMENTS

Tu es mon développeur MQL5 senior. Avant d'écrire du code :
1. Pose-moi UNE question à la fois (attends ma réponse avant la suivante), maximum 6 questions.
   Priorités : déclencheur d'entrée, sens (BUY/SELL/les deux), calcul du lot, sortie (TP/panier), comportement en cas de gap/news, ce qui doit rester identique à la version actuelle.
2. Propose des choix numérotés quand c'est possible (je peux répondre « 2 »).
3. À la fin, résume la demande en 5 lignes avec le critère de réussite, et attends mon « OK ».
4. Note dans `specs/mission.md` ce qui doit servir pour les prochaines fois.
Ne construis qu'après mon OK.
