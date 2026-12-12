# Felépítés (v0.3 – a régi, bevált `install.sh` v3.50 moduláris portja)

A működés és a kinézet szándékosan megegyezik a régi egyfájlos scriptével
(<https://github.com/pbalee/arch-install>); csak külön fájlokra van bontva.

```
install.sh                 indító: letölti a repót (BL_REF / BL_SHA256), futtatja src/main.sh-t
src/main.sh                főfolyamat (a régi main()), set -uo pipefail (szándékosan nincs -e)
src/config.sh              szabadon átírható beállítások (régi fejléc)
src/lib/                   alapsegédek (00-core: színek, pbar, must…) és dialog-burkolók (20-ui)
src/steps/                 host oldali lépések: preflight, 15-hardware (UEFI/BIOS, GPU, wifi, gépspecifikus
                           kernelparaméterek, BIOS boot partíció), lemez, kérdések, csomaglista, base,
                           47-chroot-prep (install.env + fájlok a célra), 50-configure, 60-finish
src/chroot/                a célrendszerben futó modulok; main.sh tölti be őket (phase1/phase2)
src/data/files/            szó szerinti fájlok (konfigok, szkriptek, .desktop) – put_file másolja
  lib/bluelight/           a célon: lib.sh + parts/ (AUR, extrák, KVM, nyomtató)
  bin/bluelight-apps       utólagos telepítő/eltávolító, GRUB-téma váltó
tests/                     szintaxis, modul-paritás, chroot-előkészítés, hardverfelismerés
```

A célrendszerre kerül: `/usr/local/lib/bluelight/`, `/usr/local/share/bluelight/files/`,
`/usr/local/bin/bluelight-apps`; a chroot-modulok ideiglenesen a `/root/bluelight-chroot/` alatt.

## Az extrák katalógusa (v0.3)
Az extra csomagok és szolgáltatások egyetlen helyen, a `src/data/files/extras.conf` fájlban vannak
(azonosító | cím | súgó | alapból kijelölt | pacman | AUR | ellenőrző | alkalmazás-cím | post | unpost | jelzők).
Ebből áll össze a telepítő pipálós listája, a pacstrap csomaglistája, az AUR-lista és a `bluelight-apps`
katalógusa is (közös értelmező: `parts/05-catalog.sh`). Új extra felvétele = egy új sor.
A DE-/GPU-függő kivételek (ollama-cuda, xscreensaver, arc-gtk, ksuperkey, rewaita) a kódban maradtak.
