#!/usr/bin/env bash
# clean_log: a vezérlőkódok, folyamatjelzők, git-állapotsorok kiszűrése; a lényeges sorok megmaradnak.
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh; source src/lib/00-core.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
printf '\e[1;32m  -> Lépés\e[0m\n( 1/9) installing foo                [C o  o  o  o  o  o  o  o  ]   0%%\r( 1/9) installing foo   [-----------------------] 100%%\n\e7  50%%     Cím\e8useradd: warning: home exists\nremote: Counting objects:  50%% (1/2)\n==> FIGYELMEZTETÉS: valami\n\n\n' > $T/raw
clean_log $T/raw $T/out
grep -q -- '-> Lépés' $T/out && t_ok "lépéssor megmarad" || t_fail "lépéssor elveszett"
grep -q 'useradd: warning' $T/out && t_ok "ESC8 után új sor, üzenet megmarad" || t_fail "useradd sor"
grep -q 'FIGYELMEZTETÉS' $T/out && t_ok "figyelmeztetés megmarad" || t_fail "figyelmeztetés"
! grep -qE $'installing foo|Counting objects|\x1b' $T/out && t_ok "folyamatjelzők és vezérlőkódok kiszűrve" || t_fail "zaj maradt"
t_done
