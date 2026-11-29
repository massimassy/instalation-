#!/usr/bin/env bash
# Hook PostToolUse : contrôle rapide après chaque écriture d'un fichier .mq5 / .mqh
# Reçoit le JSON de l'outil sur stdin.

INPUT="$(cat)"
FILE="$(printf '%s' "$INPUT" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1)"

case "$FILE" in
  *.mq5|*.mqh) ;;
  *) exit 0 ;;
esac

[ -f "$FILE" ] || exit 0
PROBLEMES=""

# 1. Accolades et parenthèses équilibrées
OUV=$(tr -cd '{' < "$FILE" | wc -c)
FER=$(tr -cd '}' < "$FILE" | wc -c)
[ "$OUV" -ne "$FER" ] && PROBLEMES="$PROBLEMES\n- Accolades déséquilibrées : $OUV '{' pour $FER '}'"

POUV=$(tr -cd '(' < "$FILE" | wc -c)
PFER=$(tr -cd ')' < "$FILE" | wc -c)
[ "$POUV" -ne "$PFER" ] && PROBLEMES="$PROBLEMES\n- Parenthèses déséquilibrées : $POUV '(' pour $PFER ')'"

# 2. Vérifications propres aux EA (.mq5)
case "$FILE" in
  *.mq5)
    grep -q '#property version' "$FILE" || PROBLEMES="$PROBLEMES\n- #property version manquant"
    grep -q 'OnTick' "$FILE" || PROBLEMES="$PROBLEMES\n- Fonction OnTick() absente"
    grep -qi 'magic' "$FILE" || PROBLEMES="$PROBLEMES\n- Aucun MagicNumber trouvé"
    ;;
esac

# 3. Compilation MetaEditor (Windows) si le chemin est défini
if [ -n "$METAEDITOR" ] && [ -x "$METAEDITOR" ]; then
  LOG="${FILE%.*}.log"
  "$METAEDITOR" /compile:"$FILE" /log:"$LOG" >/dev/null 2>&1
  if [ -f "$LOG" ] && grep -qiE '[1-9][0-9]* error' "$LOG"; then
    PROBLEMES="$PROBLEMES\n- Erreurs de compilation (voir $LOG)"
  fi
fi

if [ -n "$PROBLEMES" ]; then
  printf "Contrôle MQL5 sur %s :%b\n" "$FILE" "$PROBLEMES" >&2
  exit 2   # renvoie le message à Claude pour qu'il corrige
fi
exit 0
