# Változásnapló

## v0.7 / v0.6.x –  biztonság, Windows-hálózat, tűzfal, Hanabi, napló
- **v0.8.0** Új extrák: **Xbox vezérlő (Bluetooth)** (alapból bepipálva: `disable_ertm=1` a Bluetooth-modulnak + bluez; hivatalos csomagok, nincs AUR) és **xpadneo** (AUR DKMS, alapból nincs bepipálva; rezgés, akkumulátor-kijelzés). Mindkettő a `bluelight-apps`-ból is kezelhető.
- **v0.7.9** A `libva-mesa-driver` kikerült a csomaglistából (AMD és hordozható mód): az Arch-ban már nincs külön csomag, a VA-API illesztő a `mesa`-ban van. Ettől a telepítés közben megjelenő „Nem található csomagok” figyelmeztetés eltűnik.
- **v0.7.8** **Hordozható mód** USB-s rendszerhez: új „Hordozható” tétel a Videókártya menüben (USB-s célnál a telepítő fel is ajánlja). Egyszerre települ az Intel + AMD + NVIDIA illesztő és mindkét mikrokód, az initramfs `autodetect` nélkül készül, a Clapper-indító futáskor dönt az NVIDIA-ról. Új: `tests/test_portable.sh`.
- **v0.7.7** Új extra: **Eszterga CNC Editor** (alapból bepipálva). A saját GitHub-kiadás kész Arch-csomagját (`legujabb` → `Eszterga-CNC-Editor-Arch.pacman`) tölti le és `pacman -U`-val telepíti; a `bluelight-apps`-ból is telepíthető/eltávolítható.
- **v0.7.6** Telepítés USB-s meghajtóra: a lemez- és partíciólista `[USB]` jelölést kapott; USB-s célnál a GRUB csak a meghajtó fallback útvonalára (`EFI/BOOT/BOOTX64.EFI`) kerül `--removable --no-nvram` módban, így a belső rendszer `GRUB` nevű UEFI-bejegyzése megmarad. A telepítő és a README elmagyarázza, mi történik. Új: `tests/test_usb.sh`.
- **(v0.7.5 után, csak dokumentáció)** a README „Indítás” része a wifi-hez csatlakozást is leírja (`iwctl`).
- **v0.7.5** A saját GLava ne frissüljön az AUR-os verzióra: a PKGBUILD `epoch=1`-et kapott, a telepítő pedig `IgnorePkg = glava` sort tesz a `/etc/pacman.conf`-ba (a pacman és a yay is betartja). Továbbá: Clapper NVIDIA + Wayland alatt: az alkalmazás lejátszáskor összeomlott (GStreamer-GL `gstglcolorconvert.c: code should not be reached`). A `GST_GL_PLATFORM=glx` „Failed to create GL context” hibát adott, a `GDK_DISABLE=gl` (szoftveres GTK-rajzolás) működik. NVIDIA videókártyánál a telepítő egy `/usr/local/bin/clapper` indítószkriptet tesz fel, amely így indítja a Clappert (a Hanabit és más programokat nem érinti). Ezen felül NVIDIA:
- **v0.7.4** Az AUR-csomagok választható PKGBUILD-átnézése (v0.7.0) kikerült: a telepítő nem kérdez rá, az `I_AUR_REVIEW` változó és a `tests/test_aurreview.sh` megszűnt. Az AUR-csomagok felügyelet nélkül települnek, az építés előtti figyelmeztetés marad.
- **v0.7.3** GLava: a `glava_abort` / `glava_return` a fejlécben `extern` lett (a GCC 10+ `-fno-common` miatt „multiple definition” linkelési hiba volt). A PKGBUILD a fork `2cee755` commitjára mutat.
- **v0.7.2** GLava: a forkban (`80c5961`) a `glfft` forrásai hiányzó `#include <cstdint>` / `<stdexcept>` / `<cstdio>` sorokat kaptak, mert a GCC 16 már nem húzza be őket magától (`uint8_t was not declared`). A PKGBUILD erre a commitra mutat.
- **v0.7.1** GLava javítás: a build `meson`-t igényel, ami az AUR-os PKGBUILD makedepends-éből hiányzott (egy tiszta rendszeren `meson: Nincs ilyen fájl` hibával állt meg); a PKGBUILD most `meson` + `ninja` build-függőséget kér, és helyi `v1.6.3` címkét hoz létre (a meson a verziót a `git describe`-ból veszi).
- **(v0.7.0 után, csak dokumentáció)** a README a rögzített kiadást ajánlja, a `BL_SHA256` opcionális, haladóknak szóló megjegyzés.
- **v0.7.0** Választható AUR-átnézés: ha a kijelölt extrák között van AUR-os, a telepítő rákérdez (alapból NEM), hogy átnézed-e a PKGBUILD-eket. Igen esetén a yay `--diffmenu`-vel, `--noconfirm` nélkül, interaktívan fut (a függőségeknél is). A `bluelight-apps` is felajánlja. Új: `tests/test_aurreview.sh`.
- **v0.6.11** A GLava `glad` almodulja is a `pbalee/glava` forkba került (vendorolva, `Dav1dde/glad` c33992f), a PKGBUILD a fork `ed3f9a5` commitjára mutat: a GLava építéséhez nincs külső repó.
- **v0.6.10** A GLava forrása a saját `pbalee/glava` fork (az upstream `wacossusca34/glava` másolata), ugyanazon a rögzített commiton (`094dec9`).
- **v0.6.9** A GLava nem az AUR-ból jön: saját PKGBUILD (`src/data/files/pkgbuilds/glava/`) építi a `wacossusca34/glava` v1.6.3 **rögzített commitját** (`094dec9`). Forkhoz a PKGBUILD-ben a `_repo`/`_commit` cserélendő.
- **v0.6.8** A RustDesk a hivatalos `extra` tárolóból települ (nem AUR `rustdesk-bin`), így aláírt, forrásból épített csomag; a szolgáltatás csak akkor kapcsol be, ha a csomag hozott ilyet.
- **v0.6.7** Lemezvédelem: a végső ellenőrzés előtt már nincs globális `swapoff -a` (az idegen, aktív swap így látszik a védelemnek; csak a telepítő saját swapját kapcsolja le); a bootstrap (`install.sh`) már nem `exec`-el, így az ideiglenes könyvtár törlődik; AUR-figyelmeztetés a telepítés közben; README-példa v0.6.7.
- **v0.6.6** Biztonsági audit: csatolt / swapként használt lemez soha nem választható célnak (`dev_in_use`), és törlés előtt
  `assert_targets_safe` újraellenőrzi; a megerősítő ablak a lemez típusát és sorozatszámát is mutatja; SolidCraft ellenőrzőösszeg
  nélkül nem települ. Új: `docs/SECURITY.md`, `tests/test_disksafe.sh`.
- **v0.6.5** Olvasható telepítési napló (vezérlőkódok és folyamatjelzők nélkül: ~8,8 MB → ~0,5 MB), a nyers napló tömörítve
  (`arch-install.raw.log.gz`); a Hanabi építési naplója hiba esetén bekerül a naplóba.
- **v0.6.4** Hanabi: tartalék-javítás GNOME 51-hez (nincs `Shell.GLSLEffect`).
- **v0.6.3** Új extra: Hanabi élő háttérkép (GNOME), telepítve, de nincs bekapcsolva.
- **v0.6.2** Samba/wsdd tűzfalszabályok csak a helyi (magán) hálózatokról.
- **v0.6.1** Tűzfal: a szabályok `ufw allow`-val kerülnek be (a nyers `user.rules` sorokat az ufw nem mutatta/töltötte be).
- **v0.6.0** Samba/Windows-hálózat (`\\gépnév\Nyilvános`, jobb klikkes megosztás, `wsdd`), XFCE gyorsbillentyűk
  (Super+T/E/D), egyetlen frissítési értesítés, btrfs-pillanatkép frissítés előtt.

## v0.5.x – Automatikus frissítés
- **v0.5.1** Asztali értesítés a frissítés elején és végén; éjjel futott frissítésnél a következő bejelentkezéskor, egyszer.
- **v0.5.0** Választható heti automatikus frissítés (systemd időzítő): csak hálózattal és töltőn (vagy 30% feletti akkuval).

## v0.4.x – Régi gépek
- **v0.4.2** Dell Latitude E5410: `nomodeset` (az `acpi=noirq` a 7.x kernelen nem elég).
- **v0.4.1** Szöveges VGA-módban kisebb konzolbetű; a kernelparaméter-ablak nem állítja le a telepítőt.
- **v0.4.0** BIOS (legacy) telepítés, hardverfelismerés, gépspecifikus kernelparaméterek, GRUB-felbontás a kijelzőhöz.

## v0.3.x – Adatvezérelt extrák
- **v0.3.1** Flip óra (`pbalee/flipclock-hack`) alapból felkerülő extra.
- **v0.3.0** Egyetlen `extras.conf` a telepítő listájához, csomaglistákhoz, AUR-hoz és a `bluelight-apps` katalógushoz.

## v0.2.0 – A régi script moduláris portja
A régi, bevált `install.sh` (v3.50, [pbalee/arch-install](https://github.com/pbalee/arch-install)) sorról sorra átvéve,
modulokra bontva. Azonos funkciók és kinézet.

## v0.1.x – Alap
Bootstrap, szerkezet, tesztek, CI. A v0.1 saját megvalósítása a v0.2-ben a régi, bevált kód portjára cserélődött.
