#!/usr/bin/env bash
# Tesztek futtatása: bash tests/run.sh   (nem igényel root-ot, lemezt vagy internetet)
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
fails=0
for t in tests/test_*.sh; do
  printf '\e[1;36m== %s\e[0m\n' "$t"
  if bash "$t"; then :; else fails=$((fails+1)); printf '\e[1;31mBUKOTT: %s\e[0m\n' "$t"; fi
done
(( fails == 0 )) && printf '\n\e[1;32mMinden teszt rendben.\e[0m\n' || { printf '\n\e[1;31m%d tesztfájl bukott.\e[0m\n' "$fails"; exit 1; }
