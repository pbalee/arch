#!/usr/bin/env bash
# Minden modul szintaxisa (bash -n); a Python-szkript py_compile-lal.
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
while IFS= read -r f; do
  if head -1 "$f" | grep -q python; then python3 -m py_compile "$f" 2>/dev/null && t_ok "py $f" || t_fail "py $f"; rm -rf "$(dirname "$f")/__pycache__"
  elif bash -n "$f" 2>/dev/null; then t_ok "$f"; else t_fail "$f"; fi
done < <(find src install.sh -type f \( -name '*.sh' -o -path '*/data/files/bin/*' \) | sort)
t_done
