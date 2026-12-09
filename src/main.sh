#!/usr/bin/env bash
# Bluelight Arch telepítő – belépési pont.
#   main.sh [--config FÁJL] [--unattended] [--dry-run] [--save-config FÁJL] [--help]
set -Eeuo pipefail

BL_SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BL_ROOT=$(dirname "$BL_SRC")
BL_VERSION=$(tr -d '[:space:]' <"$BL_ROOT/VERSION" 2>/dev/null || echo dev)
export LANG=C.UTF-8

usage() {
  cat <<USAGE
Bluelight Arch telepítő v$BL_VERSION
  --config FÁJL        beállítások betöltése (KULCS=érték sorok; példa: docs/example.conf)
  --unattended         kérdések nélkül, a konfigból telepít (kell hozzá: --config, BL_PASSWORD vagy PASSWORD_HASH, WIPE_CONFIRM=yes)
  --dry-run            próba mód: a lemezt és a rendszert módosító parancsokat csak kiírja
  --save-config FÁJL   a megadott beállításokat elmenti (a jelszó nélkül)
  --version, --help
USAGE
}

CONFIG_FILE=""; SAVE_CONFIG=""
while (( $# )); do
  case $1 in
    --config)      CONFIG_FILE=${2:?hiányzik a fájlnév}; shift ;;
    --save-config) SAVE_CONFIG=${2:?hiányzik a fájlnév}; shift ;;
    --unattended)  BL_UNATTENDED=1 ;;
    --dry-run)     BL_DRY=1 ;;
    --version)     echo "$BL_VERSION"; exit 0 ;;
    -h|--help)     usage; exit 0 ;;
    *) echo "Ismeretlen kapcsoló: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
export BL_DRY BL_UNATTENDED
: "${BL_DRY:=0}" "${BL_UNATTENDED:=0}"

# shellcheck disable=SC1090
for f in "$BL_SRC"/lib/*.sh "$BL_SRC"/steps/*.sh; do source "$f"; done

trap 'on_err $? $LINENO "$BASH_COMMAND"' ERR

main() {
  : >"$BL_LOG"; : >"$BL_WARN"
  [[ -n $CONFIG_FILE ]] && cfg_load "$CONFIG_FILE"
  if (( ! BL_UNATTENDED )); then
    clear 2>/dev/null || true
    printf '%s  ARCH LINUX TELEPÍTŐ  ::  BLUELIGHT  (v%s)%s\n\n  Enter = indítás, Ctrl+C = kilépés\n' "$GRN" "$BL_VERSION" "$RST"
    read -r _
  fi
  step_preflight
  step_ask
  step_validate
  step_ask_disk
  [[ -n $SAVE_CONFIG ]] && cfg_save "$SAVE_CONFIG"
  step_confirm
  step_usb_notice
  BL_START=$SECONDS
  prog_init
  pbar 2  "Lemezek előkészítése";     step_disk
  pbar 8  "Alaprendszer (pacstrap)";  step_base
  pbar 60 "Rendszerbeállítás";        step_system
  pbar 100 "Kész"
  step_finish
}
main
