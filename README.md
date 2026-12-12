# Bluelight Arch telepítő

Moduláris, tesztelhető, párbeszédes (dialog) Arch Linux telepítő UEFI-s és régi, BIOS-os (legacy) gépekre.
Az Arch telepítő ISO-ról indítva fut, a teljes folyamat 6–8 perc.

> Ez a **második generációs** telepítő. A régi, egy fájlos változat (v3.50) a
> [pbalee/arch-install](https://github.com/pbalee/arch-install) tárolóban marad, amíg minden funkció át nem költözik ide
> (lásd [docs/PORTING.md](docs/PORTING.md)).

## Indítás

Az Arch telepítő ISO-n, rootként:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/pbalee/arch/main/install.sh)
```

Rögzített kiadással (ajánlott éles gépen):

```bash
BL_REF=v0.1.0 bash <(curl -fsSL https://raw.githubusercontent.com/pbalee/arch/v0.1.0/install.sh)
```

Ellenőrzőösszeggel (a letöltött csomag SHA256-ja; eltérésnél leáll): `BL_SHA256=<hash>` – az indító kiírja a kapott hash-t.

## Mit tud

- KDE Plasma / GNOME / XFCE / csak parancssor, NVIDIA / AMD / Intel driver (automatikus felismerés)
- Új lemez, meglévő /home megtartása, vagy kézzel választott partíciók; ext4 / btrfs / xfs; GRUB + os-prober, témákkal
- UEFI és régi, BIOS-os (legacy) gépek; gépspecifikus kernelparaméterek (pl. Dell Latitude E5410)
- Pipálós extrák: LibreOffice, játékok (Steam…), VirtualBox, QEMU/KVM, Flatpak, Samba (Windows-hálózat), média, videó, FreeCAD,
  fejlesztés, Ollama, nyomtató, automatikus heti frissítés – utólag is: `bluelight-apps`
- Tűzfal (ufw), zram, sudo (root zárolva), magyar nyelv/billentyűzet alapból


## Fejlesztés

```bash
bash tests/run.sh                                   # tesztek (lemez/internet nélkül)
```

Szerkezet és elvek: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Biztonság

- A chroot-környezetfájl (install.env) a telepítés végén törlődik.
- Az ISO-t tartalmazó lemezre soha nem telepít; törlés előtt megerősítést kér.
- `curl | bash` kockázat csökkentése: rögzített kiadás (`BL_REF`) és `BL_SHA256`.

Licenc: lásd a tároló beállításait.


> **v0.2.0:** a telepítő a régi, bevált `arch-install` v3.50 moduláris újraírása (azonos funkciók és kinézet). Lásd `docs/ARCHITECTURE.md`.

> **v0.4.0 – régi gépek:** BIOS (legacy) módú telepítés is (GPT lemezen automatikus BIOS boot partícióval, új EFI partíciónál UEFI-s
> tartalékkal); hardverfelismerés (videókártya előre kijelölve, Broadcom wifi → `broadcom-wl-dkms`, régi Intelhez `libva-intel-driver`);
> gépspecifikus kernelparaméterek (pl. **Dell Latitude E5410 → `nomodeset`**, a GRUB-ból natív 1280x800-as felbontással), a live rendszer
> indításakor megadott paraméterek átvétele; a GRUB felbontása a kijelzőhöz igazodik (Full HD felett marad 1920x1080).
> Új gép felvétele: `src/config.sh` → `KPARAM_QUIRKS`.

> **v0.5.0 – automatikus frissítés:** új, választható extra (telepítőben és a bluelight-apps-ban is): „Automatikus frissítés
> (hetente)”. Egy systemd időzítő hetente egyszer csendben lefuttatja a `pacman -Syu`-t (előtte a kulcstartót) és a Flatpak-frissítést –
> csak hálózattal és töltőn (vagy 30% feletti akkuval), leállítás közben nem szakad félbe. Állapot: `/var/lib/bluelight/autoupdate-status`,
> napló: `/var/log/bluelight-autoupdate.log`. Alapból kikapcsolva; nem IT-s felhasználók gépére ajánlott.
> **v0.5.1:** asztali értesítés a frissítés elején és végén (kész / új kernel – újraindítás / hiba); ha éjjel futott, a következő
> bejelentkezéskor jelenik meg (egyszer).

> **v0.6.0 – Windows-hálózat és csiszolás:** Samba: a `Nyilvános` mappa megosztva (`\\gépnév\Nyilvános`), jobb klikkes
> megosztás a fájlkezelőben (Thunar / Nautilus / Dolphin), Windows 10/11 hálózati felfedezés (`wsdd`) + tűzfalportok (csak a helyi hálózatok felől: 192.168/16, 10/8, 172.16/12, fe80::/10, fd00::/8); a hálózati
> belépés a telepítéskor megadott felhasználónévvel és jelszóval. XFCE: Super+T terminál, Super+E saját mappa, Super+D asztal
> (mint GNOME alatt). Automatikus frissítés: egyetlen értesítés (a „kész” felváltja a „folyamatban”-t); btrfs gyökérnél
> frissítés előtti pillanatkép (`/.snapshots/autoupdate-*`, az utolsó 3 marad).
