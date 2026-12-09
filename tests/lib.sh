# Közös tesztsegéd
T_FAIL=0
t_ok()   { printf '  \e[32mok\e[0m   %s\n' "$1"; }
t_fail() { printf '  \e[31mHIBA\e[0m %s\n' "$1"; T_FAIL=$((T_FAIL+1)); }
assert_eq() { if [[ $1 == "$2" ]]; then t_ok "$3"; else t_fail "$3 (várt: '$2', kapott: '$1')"; fi; }
assert_contains() { if [[ $1 == *"$2"* ]]; then t_ok "$3"; else t_fail "$3 (nem tartalmazza: '$2')"; fi; }
assert_not_contains() { if [[ $1 != *"$2"* ]]; then t_ok "$3"; else t_fail "$3 (tartalmazza: '$2')"; fi; }
t_done() { exit $(( T_FAIL > 0 )); }
# a forrás betöltése tesztekhez (main nélkül)
load_src() {
  BL_SRC="$PWD/src"; BL_ROOT="$PWD"; BL_VERSION=test
  export BL_LOG=$(mktemp) BL_WARN=$(mktemp) BL_DRY=1 BL_UNATTENDED=1
  # shellcheck disable=SC1090
  for f in "$BL_SRC"/lib/*.sh "$BL_SRC"/steps/*.sh; do source "$f"; done
}
