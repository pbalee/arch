# A felügyelet nélküli UI-logika és a segédfüggvények
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."
load_src
ui_input HOSTNAME "x" "x" "alap"
assert_eq "$(cfg_get HOSTNAME)" "alap" "alapérték, ha nincs megadva"
cfg_set USERNAME megadott
ui_input USERNAME "x" "x" "alap"
assert_eq "$(cfg_get USERNAME)" "megadott" "megadott érték nem íródik felül"
if ( ui_input KOTELEZO "x" "x" ) >/dev/null 2>&1; then t_fail "kötelező kulcs hiánya átment"; else t_ok "kötelező kulcs hiányára leáll"; fi
mapfile -t items < <(extras_items)
ui_checklist EXTRAS "x" "x" "${items[@]}"
assert_contains "$(cfg_get EXTRAS)" "office" "alapból bekapcsolt extra (office)"
assert_not_contains "$(cfg_get EXTRAS)" "ollama" "alapból kikapcsolt extra (ollama)"
assert_eq "$(part_path /dev/sda 1)" "/dev/sda1" "part_path: sda"
assert_eq "$(part_path /dev/nvme0n1 2)" "/dev/nvme0n1p2" "part_path: nvme"
assert_eq "$(part_path /dev/mmcblk0 1)" "/dev/mmcblk0p1" "part_path: mmc"
BL_PASSWORD=titok ui_password PASSWORD_HASH "x"
assert_contains "$(cfg_get PASSWORD_HASH)" '$6$' "jelszó SHA-512 hash-é alakul"
assert_not_contains "$(cfg_get PASSWORD_HASH)" "titok" "a nyers jelszó nem szerepel"
# érvényesség-ellenőrzés és javaslat (ékezetes felhasználónév)
if valid_username "Kristóf" >/dev/null; then t_fail "ékezetes felhasználónév átment"; else t_ok "ékezetes felhasználónév elutasítva"; fi
assert_eq "$(fix_username "Kristóf")" "kristof" "javaslat: Kristóf → kristof"
assert_eq "$(fix_username "Ödön Árvíztűrő")" "odonarvizturo" "javaslat: ékezetek és szóköz"
valid_username "pbalee" >/dev/null && t_ok "pbalee érvényes" || t_fail "pbalee érvénytelennek jelölve"
valid_username "root" >/dev/null && t_fail "root átment" || t_ok "root elutasítva"
valid_hostname "-rossz" >/dev/null && t_fail "kötőjellel kezdődő gépnév átment" || t_ok "kötőjellel kezdődő gépnév elutasítva"
cfg_set USERNAME "Kristóf"
if ( ui_input_v USERNAME "x" "x" "u" valid_username ) >/dev/null 2>&1; then t_fail "felügyelet nélkül hibás név átment"; else t_ok "felügyelet nélkül hibás névnél leáll"; fi
t_done
