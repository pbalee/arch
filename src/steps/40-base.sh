# shellcheck shell=bash
# 4. lépés: csomaglista összeállítása, pacstrap, fstab.

cpu_ucode() {
  grep -q GenuineIntel /proc/cpuinfo 2>/dev/null && { echo intel-ucode; return; }
  grep -q AuthenticAMD /proc/cpuinfo 2>/dev/null && { echo amd-ucode; return; }
  return 0
}

# Az összes telepítendő csomag, soronként
build_package_list() {
  local P="$BL_SRC/data/packages" e
  local -a files=("$P/base.list" "$P/filesystems.list" "$P/de/${CFG[DE]}.list" "$P/gpu/${CFG[GPU]}.list")
  for e in ${CFG[EXTRAS]:-}; do files+=("$P/extras/$e.list"); done
  { cpu_ucode; pkg_read "${files[@]}"
    has ollama && [[ ${CFG[GPU]} == nvidia ]] && echo ollama-cuda
  } | grep -v '^$' || true
}

step_base() {
  step "Csomaglista összeállítása"
  local -a final
  mapfile -t final < <(build_package_list | pkg_filter)
  (( ${#final[@]} > 0 )) || die "Üres csomaglista."
  say "${#final[@]} csomag települ."
  printf '%s\n' "${final[@]}" >"${BL_PKGLIST:-/tmp/bluelight-packages.txt}"

  step "Alaprendszer telepítése (pacstrap)"
  retry 3 5 run_logged pacstrap -K /mnt "${final[@]}" || die "A pacstrap háromszor is hibázott (napló: $BL_LOG)."

  step "fstab"
  if (( BL_DRY )); then echo "DRY: genfstab -U /mnt > /mnt/etc/fstab"; else genfstab -U /mnt >/mnt/etc/fstab || die "fstab-generálás sikertelen."; fi
  if (( ! BL_DRY )); then
    tune_pacman /mnt/etc/pacman.conf
    sed -i "s/^#\?MAKEFLAGS=.*/MAKEFLAGS=\"-j$(nproc)\"/" /mnt/etc/makepkg.conf
  fi
}
