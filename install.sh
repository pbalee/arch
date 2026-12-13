#!/usr/bin/env bash
# Bluelight Arch telepítő – indító (bootstrap)
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/pbalee/arch/main/install.sh)
#
# Letölti a telepítő forrását (alapból a main ágat), ellenőrzi, majd elindítja.
# Környezeti változók:
#   BL_REF=v0.1.0      egy konkrét kiadás/címke/ág (ajánlott éles használatnál)
#   BL_SHA256=<hash>   a letöltött csomag elvárt SHA256 összege (eltérésnél leáll)
#   BL_REPO=user/repo  másik repó (fejlesztéshez)
set -euo pipefail

REPO=${BL_REPO:-pbalee/arch}
REF=${BL_REF:-main}
URL="https://github.com/${REPO}/archive/${REF}.tar.gz"

die() { printf '\e[1;31m[HIBA]\e[0m %s\n' "$*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || die "Rootként futtasd (az Arch telepítő ISO-n alapból az)."
command -v curl >/dev/null && command -v tar >/dev/null || die "Hiányzik a curl vagy a tar."

WORK=$(mktemp -d /tmp/bluelight.XXXXXX)
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

printf 'Letöltés: %s\n' "$URL"
curl -fsSL --retry 4 --retry-delay 3 --retry-all-errors -o "$WORK/dl.tar.gz" "$URL" \
  || die "A telepítő letöltése nem sikerült (hálózat? hibás BL_REF: $REF?)."

if [[ -n ${BL_SHA256:-} ]]; then
  got=$(sha256sum "$WORK/dl.tar.gz" | cut -d' ' -f1)
  [[ $got == "$BL_SHA256" ]] || die "SHA256 eltérés! Várt: $BL_SHA256  Kapott: $got"
  echo "SHA256 rendben."
else
  printf 'SHA256 (tájékoztató): %s\n' "$(sha256sum "$WORK/dl.tar.gz" | cut -d' ' -f1)"
fi

tar -xzf "$WORK/dl.tar.gz" -C "$WORK" --strip-components=1 || die "A csomag kibontása nem sikerült."
[[ -f $WORK/src/main.sh ]] || die "Hibás csomag: nincs src/main.sh."
# Nem exec: így a kilépéskor a trap letörli az egész ideiglenes könyvtárat. A telepítő a kilépési kódját visszaadja.
bash "$WORK/src/main.sh" "$@"
