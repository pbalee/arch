#!/usr/bin/env bash
# Bluelight közös függvények: a telepítő (chroot) és a bluelight-apps is ezt használja.
# A hívó definiálja: say(), warn(), has(); és az I_USER változót (a cél felhasználó).
: "${I_GH_USER:=pbalee}"
: "${I_SC_URL:=https://github.com/bherbruck/solidcraft/releases/latest/download}"
export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60

# A telepítő által a célrendszerre másolt, szó szerinti fájlok (konfigok, szkriptek)
BL_FILES=${BL_FILES:-/usr/local/share/bluelight/files}
put_file() { cat "$BL_FILES/$1" > "$2"; }   # put_file <forrás a files/ alatt> <cél>

# A részek betöltése (aur, extrák, kvm, nyomtató)
for _bl_part in /usr/local/lib/bluelight/parts/*.sh; do
  # shellcheck disable=SC1090
  source "$_bl_part"
done
unset _bl_part
