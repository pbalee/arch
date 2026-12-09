T_FAIL=0
t_ok()   { printf '  \e[32mok\e[0m   %s\n' "$1"; }
t_fail() { printf '  \e[31mHIBA\e[0m %s\n' "$1"; T_FAIL=$((T_FAIL+1)); }
assert_eq() { if [[ $1 == "$2" ]]; then t_ok "$3"; else t_fail "$3 (várt: '$2', kapott: '$1')"; fi; }
t_done() { exit $(( T_FAIL > 0 )); }
