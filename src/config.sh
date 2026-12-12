# shellcheck shell=bash
# Beállítások – szabadon átírhatók (a régi script fejléce)
############################ BEÁLLÍTÁSOK – szabadon átírhatod ###################
GH_USER="pbalee"
GH_REPO="arch-install"
GH_BRANCH="main"
XFCE_PROFILE_URL="https://raw.githubusercontent.com/${GH_USER}/${GH_REPO}/${GH_BRANCH}/xfce-backup.tar.gz"

DEFAULT_HOSTNAME="bluelight"
DEFAULT_USER="pbalee"
TIMEZONE="Europe/Budapest"
MAIN_LOCALE="hu_HU.UTF-8"
KEYMAP="hu"
CONSOLE_FONT="ter-122b"
AUDACIOUS_SKIN="Winamp3_Classified_v5.5.wsz"   # a repó "Winamp Skins/" mappájából (üres/hiányzó = az első .wsz)
SOLIDCRAFT_URL="https://github.com/bherbruck/solidcraft/releases/latest/download"
MIRROR_COUNTRIES="Hungary,Austria,Slovakia,Czechia,Germany,Romania"   # reflector tükrök

ESP_SIZE_GIB=1          # EFI/boot partíció mérete (új partíciózásnál)
DEFAULT_ROOT_GIB=75     # root alapméret, ha külön /home is lesz

# Extra meghajtók (opcionális, fstab-ba kerülnek, nofail-lel)
GAMES_UUID="9471a888-07ec-45ed-b516-eb6aa1513a64"   # ext4, /Games
DOWNLOAD_UUID="7460557760554152"                    # ntfs, /Download

BACKTITLE="Arch Linux Telepítő  ::  BLUELIGHT SYSTEM"

# Gépspecifikus kernelparaméterek: DMI terméknév (/sys/class/dmi/id/product_name) -> paraméterek.
# A telepítő felismeri a gépet, és ezeket ajánlja fel (a kérdésnél átírhatók).
declare -gA KPARAM_QUIRKS=(
  # Arrandale/Ironlake: az új kernelekkel (7.x) az i915 betöltésekor lefagy. Az acpi=noirq csak a régi (5.10) kernelen
  # segített, ezért marad a nomodeset (1280x800 a GRUB-ból, szoftveres rajzolás). Kipróbálva: 2026-12, kernel 7.3.
  ["Latitude E5410"]="nomodeset"
)
