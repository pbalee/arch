# shellcheck shell=bash
install_base() {
  step "Csomaglisták összeállítása és pacstrap"
  build_package_list
  filter_packages
  
  local n=0
  until run_logged pacstrap -K /mnt "${FINAL[@]}"; do
    n=$((n+1))
    (( n >= 3 )) && die "A pacstrap háromszor is hibázott (napló: $LOG_FILE)."
    warn "pacstrap hiba, újrapróbálom ($n/3)..."
    sleep 5
  done

  step "fstab generálás és extra lemezek"
  must genfstab -U /mnt > /mnt/etc/fstab
  if has drives; then
    must mkdir -p /mnt/Games /mnt/Download
    cat >> /mnt/etc/fstab <<EOF
UUID=${GAMES_UUID} /Games ext4 defaults,noatime,nofail,x-gvfs-show,x-gvfs-name=Games 0 2
UUID=${DOWNLOAD_UUID} /Download ntfs3 defaults,noatime,uid=1000,gid=1000,umask=022,nofail,x-gvfs-show,x-gvfs-name=Downloads 0 0
EOF
  fi

  tune_pacman /mnt/etc/pacman.conf
  sed -i "s/^#\?MAKEFLAGS=.*/MAKEFLAGS=\"-j$(nproc)\"/" /mnt/etc/makepkg.conf
}
