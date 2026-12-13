#!/usr/bin/env bash
# Lemezvédelem: dev_in_use + assert_targets_safe (lsblk stubbal, valódi lemez nélkül)
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
source src/config.sh
source src/lib/00-core.sh 2>/dev/null
source src/steps/20-disk-lib.sh
source src/steps/40-disk.sh
die() { echo "DIE: $*" >&2; exit 1; }   # az igazi die is kilép

FAKE_MP=""
lsblk() { [[ $* == *MOUNTPOINTS* ]] && printf '%s\n' "$FAKE_MP"; }

FAKE_MP=$'\n\n'
dev_in_use /dev/sdz && t_fail "üres csatolási pont = használatban" || t_ok "nincs csatolva -> szabad"
FAKE_MP=$'/run/archiso/bootmnt\n'
dev_in_use /dev/sdz && t_ok "csatolt lemez használatban" || t_fail "csatolt lemez nem lett felismerve"
FAKE_MP=$'\n[SWAP]'
dev_in_use /dev/sdz && t_ok "aktív swap használatban" || t_fail "swap nem lett felismerve"

# assert_targets_safe: nem blokkeszköz -> elutasít
MODE=new; TARGET=/nem/letezik
( assert_targets_safe ) 2>/dev/null && t_fail "nem létező cél átment" || t_ok "nem létező cél elutasítva"
MODE=existing; ESP_PART=/nem/letezik1; ROOT_PART=/nem/letezik2
( assert_targets_safe ) 2>/dev/null && t_fail "nem létező partíció átment" || t_ok "nem létező partíció elutasítva"
# Sorrend: a végső ellenőrzés előtt nincs globális swapoff (különben az idegen aktív swap láthatatlan lenne)
body=$(declare -f prepare_disks)
[[ $body != *"swapoff -a"* ]] && t_ok "prepare_disks: nincs swapoff -a" || t_fail "prepare_disks: swapoff -a maradt"
[[ $body == *release_own_mounts*assert_targets_safe* ]] && t_ok "sorrend: saját maradványok -> ellenőrzés" || t_fail "rossz sorrend"
# Bootstrap: nincs exec (különben a takarító trap nem fut)
! grep -qE '^exec ' install.sh && t_ok "install.sh: nincs exec, a trap lefut" || t_fail "install.sh: exec van"
t_done
