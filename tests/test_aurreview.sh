#!/usr/bin/env bash
# AUR-átnézés: a kapcsoló végigmegy a telepítőn (kérdés -> install.env -> lib -> aur_install), alapértelmezetten KI
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
grep -q 'AUR_REVIEW=0' src/steps/30-ask-basics.sh && t_ok "alapértelmezés: nincs átnézés" || t_fail "nincs alapértelmezés"
grep -q "I_AUR_REVIEW=%q" src/steps/47-chroot-prep.sh && t_ok "install.env átadja" || t_fail "install.env nem adja át"
grep -q 'I_AUR_REVIEW:=0' src/data/files/lib/bluelight/lib.sh && t_ok "lib.sh alapértéke 0" || t_fail "lib.sh alapérték hiányzik"
# aur_install: átnézéses ágban nincs --noconfirm a yay hívásán
rev=$(grep -n 'diffmenu=true' src/data/files/lib/bluelight/parts/10-aur.sh)
[[ -n $rev && $rev != *--noconfirm* ]] && t_ok "átnézéses yay-hívás: nincs --noconfirm" || t_fail "átnézéses ág hibás"
grep -q 'I_AUR_REVIEW=1' src/data/files/bin/bluelight-apps && t_ok "bluelight-apps támogatja" || t_fail "bluelight-apps nem támogatja"
t_done
