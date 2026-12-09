#!/usr/bin/env bash
# A chroot-on belül fut (arch-chroot /mnt ...). Egymás után hívja a cs_* lépéseket.
set -Eeuo pipefail
D=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck disable=SC1090
source "$D/lib/00-core.sh"; source "$D/lib/10-config.sh"; source "$D/env.sh"
BL_DATA="$D/data"
for f in "$D"/chroot/[0-9]*.sh; do source "$f"; done
trap 'on_err $? $LINENO "$BASH_COMMAND"' ERR

has() { [[ " ${CFG[EXTRAS]:-} " == *" $1 "* ]]; }

cs_locale_time
cs_users
cs_boot
cs_firewall_zram
cs_services
cs_extras
ok "A rendszerbeállítás kész."
