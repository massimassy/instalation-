# Kit .claude — installation

## 1. Installer Claude Code (Windows)
Dans PowerShell :
```
irm https://claude.ai/install.ps1 | iex
```
Installez aussi Git for Windows (Claude Code l'utilise pour exécuter les hooks bash).

## 2. Copier le kit
Décompressez ce zip dans le dossier de votre projet, par exemple :
`C:\Users\MOI\AppData\Roaming\MetaQuotes\Terminal\XXXXXXXX\MQL5`
Vous devez obtenir : `CLAUDE.md`, `CLAUDE.local.md`, `.gitignore`, `.mcp.json` et le dossier `.claude\`.

## 3. Personnaliser
- `CLAUDE.local.md` : vos chemins MT5 / MetaEditor, broker, capital.
- `.claude/settings.local.json` : vos permissions perso et le modèle.
- Compilation automatique : définissez la variable d'environnement `METAEDITOR` =
  `C:/Program Files/MetaTrader 5/metaeditor64.exe`

## 4. Lancer
Ouvrez un terminal dans le dossier, tapez `claude`, puis `/init` n'est pas nécessaire (CLAUDE.md existe déjà).

## Ce que contient le kit (les 9 pièces de l'image)
| # | Pièce | Fichier | Rôle |
|---|-------|---------|------|
| 1 | CLAUDE.md | `CLAUDE.md` / `CLAUDE.local.md` | Vos règles de projet (+ notes perso jamais commit) |
| 2 | Root guards | `.gitignore`, `.mcp.json` | Bloque secrets et .ex5 ; liste des serveurs MCP |
| 3 | skills + commands | `mql5-ea`, `fichier-du-role` ; `/nouvelle-version`, `/set-file`, `/commit` | Claude choisit les skills, vous lancez les commandes |
| 4 | agents | `mql5-reviewer`, `mql5-debugger` | Sous-agents avec leur propre contexte |
| 5 | hooks | `check-mql5.sh` | Contrôle (et compile) chaque .mq5 après écriture |
| 6 | plugins | — | Tapez `/plugin` pour parcourir et installer |
| 7 | rules | `rules/mql5.md` | Chargé seulement pour les .mq5/.mqh |
| 8 | output-styles | `concis.md` | Réponses courtes, code complet |
| 9 | settings.json | `settings.json` / `settings.local.json` | Permissions, hooks, modèle (local = à vous) |

## Ajouts : bien demander + économiser
- `PROMPTS.md` : comment formuler vos demandes, et des prompts à copier.
- `/entretien` : Claude vous pose ses questions une par une avant de coder.
- `specs/` (mission, tech-stack, roadmap) + `/roadmap` (Opus) → `/phase N` (Sonnet) → agent `implementer` (Haiku, 12 étapes max).
- Modèle principal par défaut : Sonnet. Vérifiez avec `/cost`.

## Ajouts : finir le travail + journal de décisions
- `/finir <tâche> | limite: <…>` : plan → contrôles écrits dans `checks.md` → étape par étape avec preuve → 3 essais max par étape → une ligne « Leçons apprises » dans CLAUDE.md après chaque erreur.
- `Include/DecisionLog.mqh` : chaque EA écrit pourquoi il entre, ignore, choisit ce lot, sort. Fichier CSV dans `Common\Files`.
- `/analyser-journal <fichier.csv>` : retrace chaque trade et sort les vraies statistiques (pas seulement le taux de réussite).

## Exemples
```
/nouvelle-version GoldTrap ajouter un trailing stop sur le panier
/set-file Experts/GoldTrap_v4.04.mq5 agressif
/commit
```

## Ajouter un serveur MCP
`claude mcp add --scope project <nom> -- <commande>` : il sera ajouté dans `.mcp.json`.
