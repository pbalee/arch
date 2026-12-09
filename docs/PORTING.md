# Átviteli lista: a régi telepítőből (pbalee/arch-install, v3.50) az újba

Jelölések: `[x]` kész az újban · `[ ]` még nem · `[-]` szándékosan kimarad

## Alap
- [x] Előellenőrzés (root, UEFI, internet, reflector, kulcsok)
- [x] Alapkérdések (gépnév, felhasználó, jelszó, időzóna, nyelv, billentyűzet)
- [x] Asztali környezet választás: KDE / GNOME / XFCE / nincs
- [x] Videókártya felismerés és driver (NVIDIA / AMD / Intel / egyéb)
- [x] Teljes lemez törlése: EFI 1 GiB + rendszerlemez (ext4 / btrfs / xfs)
- [x] pacstrap újrapróbálással, fstab, pacman beállítás (Color, ILoveCandy, ParallelDownloads, multilib)
- [x] Idő, locale, gépnév, felhasználó, sudo, root zárolása
- [x] GRUB (UEFI) + os-prober + NVIDIA paraméterek, removable tartalék-telepítés
- [x] ufw (bejövő tiltva), Samba- és virbr0-szabályok, zram
- [x] Szolgáltatások, kijelentkezéskezelő (sddm / gdm / lightdm)
- [x] Folyamatjelző sáv, pendrive-kihúzási üzenet (memóriából futó ISO-nál a telepítés előtt)
- [x] Felügyelet nélküli mód és próba mód (új)

## Lemezkezelés (a régi script erőssége – ezt kell következőnek visszahozni)
- [ ] „Meglévő partíciók” mód (tetszőleges partíció kiválasztása, formázás nélküli /home)
- [ ] „/home megtartása” mód (partíciók újraépítése a /home érintése nélkül, UUID-ellenőrzéssel)
- [ ] Külön /home, swap-partíció opciók
- [ ] Extra meghajtók felvétele az fstabba (/Games, /Download)
- [ ] Minden fájlrendszer támogatása a célrendszerhez (f2fs, jfs, nilfs2 …)

## Extrák (csomagon felüli részek)
- [x] Csomagos extrák: office, gaming, kvm, vbox, flatpak, samba, media, video, freecad, devtools, ollama
- [ ] AUR-keretrendszer (ideiglenes `builder` felhasználó, yay, újrapróbálás, **gpg-agent leállítása**)
- [ ] AUR-os extrák: yay, google-chrome, brave, rustdesk (+szolgáltatás), glava, losslesscut, protonup-qt (a python-steam függőségeként), rewaita
- [ ] Nyomtató: HP LaserJet M1005 (cups, hplip, hplip-plugin, **hplip.state verzió-igazítás**, első belépési segéd)
- [ ] KVM utómunka (bluelight-vm, libvirt hálózat), VirtualBox csoport
- [ ] wxscreensaver, Terep2, SolidCraft, Godot Android SDK, Ollama-szolgáltatás
- [ ] Windows-/QEMU-teszt VM létrehozása

## Kinézet
- [ ] KDE „modern sötét” kinézet (Plasma panel/dock elrendezés, SDDM téma)
- [ ] GNOME: témák, bővítmények, dconf
- [ ] XFCE: profil, sötét téma, képernyőkímélő
- [ ] GRUB témák (blackice, bunnyram) + utólagos váltás
- [ ] Alias-ok, fastfetch, fish/bash beállítások (`/etc/skel`)
- [ ] qBittorrent alapbeállítás + 45682-es port a tűzfalban
- [ ] Audacious skin, Winamp, firefox-kiegészítők

## Utólagos eszközök
- [ ] `bluelight-apps` (pipálós telepítő/eltávolító, GRUB téma gomb)
- [ ] `bluelight-vm`, `bluelight-printer`, rem/alias parancsok

## Szándékosan kimarad
- [-] Artix-változat (felfüggesztve)
- [-] A régi, egy fájlos `install.sh` heredoc-szerkezete
