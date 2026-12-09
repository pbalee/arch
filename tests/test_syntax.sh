# Szintaxis minden szkripten + shellcheck, ha elérhető
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."
mapfile -t files < <(find . -name '*.sh' -not -path './.git/*')
files+=(install.sh)
for f in "${files[@]}"; do bash -n "$f" 2>/tmp/bn.err && : || { t_fail "szintaxis: $f: $(head -1 /tmp/bn.err)"; }; done
t_ok "${#files[@]} fájl szintaxisa ellenőrizve"
if command -v shellcheck >/dev/null; then
  if shellcheck -S warning -x "${files[@]}" >/tmp/sc.out 2>&1; then t_ok "shellcheck"; else t_fail "shellcheck: $(head -20 /tmp/sc.out)"; fi
else
  printf '  (shellcheck nincs telepítve, kihagyva; a CI futtatja)\n'
fi
t_done
