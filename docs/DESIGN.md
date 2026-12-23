# Tervezési és megvalósítási leírás

Ez a dokumentum azt mutatja be, **mit hogyan és miért** valósítottunk meg a Bluelight Arch telepítőben. Nem használati
útmutató (az a [README](../README.md)), hanem a „miért így" gyűjteménye: a döntések, az alternatívák, a kódminták és
a menet közben összeszedett tanulságok. Aki új funkciót ad hozzá, vagy hibát keres, innen megérti a gondolkodásmódot.

Az ilyen jellegű dokumentumot angolul *design document*-nek vagy *architecture documentation*-nek hívják, a
döntéseket külön rögzítő változata az *ADR* (Architecture Decision Record). Itt a kettőt egyben adjuk.

## Tartalom

1. [Célok és alapelvek](#1-célok-és-alapelvek)
2. [Előzmények: miért a régi scriptet portoltuk](#2-előzmények-miért-a-régi-scriptet-portoltuk)
3. [Az indítás: bootstrap](#3-az-indítás-bootstrap)
4. [Szerkezet: host és chroot](#4-szerkezet-host-és-chroot)
5. [Hibakezelés: miért nincs `set -e`](#5-hibakezelés-miért-nincs-set--e)
6. [Felhasználói felület és beviteli ellenőrzés](#6-felhasználói-felület-és-beviteli-ellenőrzés)
7. [Lemezkezelés](#7-lemezkezelés)
8. [Hardverfelismerés és régi gépek](#8-hardverfelismerés-és-régi-gépek)
9. [Szó szerinti fájlok](#9-szó-szerinti-fájlok)
10. [Az extrák katalógusa](#10-az-extrák-katalógusa)
11. [AUR-csomagok: az ideiglenes építő felhasználó](#11-aur-csomagok-az-ideiglenes-építő-felhasználó)
12. [A célrendszeren maradó könyvtár és a `bluelight-apps`](#12-a-célrendszeren-maradó-könyvtár-és-a-bluelight-apps)
13. [Biztonság: tűzfal, hálózat, jogosultságok](#13-biztonság-tűzfal-hálózat-jogosultságok)
14. [Automatikus frissítés](#14-automatikus-frissítés)
15. [Külső kiegészítő javítása: a Hanabi esete](#15-külső-kiegészítő-javítása-a-hanabi-esete)
16. [Naplózás](#16-naplózás)
17. [Tesztelés](#17-tesztelés)
18. [Buktatók és tanulságok](#18-buktatók-és-tanulságok)
19. [Új funkció hozzáadása: receptek](#19-új-funkció-hozzáadása-receptek)

---

## 1. Célok és alapelvek

A telepítő célja: egy Arch ISO-ról, párbeszédes felületen, pár perc alatt **használatra kész, szépen beállított**
asztali rendszert kapni, ismételhetően, a saját gépeimre (és a családtagokéra).

Az alapelvek, amelyekhez minden döntésnél visszatértünk:

| Alapelv | Mit jelent a gyakorlatban |
|---|---|
| **Bevált kód az alap** | A működő, éles gépeken kipróbált megoldást portoltuk, nem írtuk újra a nulláról. |
| **Kis, érthető egységek** | Egy fájl egy feladat. A hosszú, egy fájlos script helyett modulok. |
| **Tiszta függvények, ahol lehet** | A számolás és a döntés (pl. melyik videókártya, mekkora a partíció) lemez és hálózat nélkül tesztelhető. |
| **Adat és kód szétválasztva** | Ami lista (extrák, kernelparaméterek), az adat; ami logika, az kód. |
| **Ne bízzunk a bemenetben** | Amit a felhasználó beír, azt beíráskor ellenőrizzük, és sosem megy `eval`-ba. |
| **Hibára felkészülten, de nem pánikolva** | A kritikus lépés hibánál leáll; a mellékes (pl. egy téma letöltése) figyelmeztet, és megy tovább. |
| **Utólag is használható** | Amit a telepítő feltesz, azt a `bluelight-apps` utólag is fel/le tudja venni. |

## 2. Előzmények: miért a régi scriptet portoltuk

A projekt egy egyetlen, 2700 soros `install.sh`-ból indult ([pbalee/arch-install](https://github.com/pbalee/arch-install),
v3.50). Működött, bevált, és jól is nézett ki. Hibakereséskor, bővítéskor viszont egyre nehezebb volt benne eligazodni.

Az első új változat (v0.1) saját megvalósítás volt. Ebből két tanulság lett:

- Az újraírás **elveszítette a régi finomhangolásokat** (kinézet, apró javítások), amiket a régi script hónapok alatt
  összegyűjtött.
- Egy valós teszten gyorsan kiderült, hogy a „tisztább" új kód apró, de fontos részleteket nem tud (pl. egy függőségi ütközés
  az élő ISO-n, ékezetes felhasználónév).

A döntés ezért: **a régi scriptet vesszük alapnak, és csak szétbontjuk részekre**. Ehhez egy kis konvertert írtunk, ami
a régi fájlt modulokra vágta (függvényhatárok mentén), a hosszú, szó szerinti szövegeket (konfigfájlok, szkriptek) pedig
külön fájlokba emelte. Ennek bizonyítékát a teszt adja: a függvények és a csomaglisták **egyeznek a régivel**
(400 kombináción ellenőriztük, lásd [10. fejezet](#10-az-extrák-katalógusa)).

## 3. Az indítás: bootstrap

Az ISO-n nincs git és nincs telepített kód, ezért egyetlen sort kell futtatni:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/pbalee/arch/main/install.sh)
```

A `install.sh` csak egy **indító**: letölti a repo tar-csomagját egy ideiglenes mappába, kibontja, és átadja neki a
vezérlést. Így a valódi telepítő több fájlból állhat, mégis egy sorral indul.

```bash
REPO=${BL_REPO:-pbalee/arch}
REF=${BL_REF:-main}
URL="https://github.com/${REPO}/archive/${REF}.tar.gz"
...
curl -fsSL --retry 4 --retry-delay 3 --retry-all-errors -o "$WORK/dl.tar.gz" "$URL"
...
bash "$WORK/src/main.sh" "$@"      # nem exec, hogy a kilépési trap törölje a $WORK-öt
```

Miért így?

- **Rögzíthető verzió.** `BL_REF=v0.6.7` esetén mindig ugyanazt a (tesztelt) kódot kapod, nem azt, ami épp a `main` ágon van.
- **Ellenőrzőösszeg (opcionális).** `BL_SHA256=<hash>`: eltérésnél leáll. Szándékosan nem kötelező: a hash kiadásonként más, kézzel beírni kényelmetlen, saját gépekhez a rögzített címke (`BL_REF`) elég. A hash minden futáskor kiíródik tájékoztatásul.
- **Újrapróbálkozás.** `--retry-all-errors`: egy átmeneti hálózati hiba ne állítsa le az egészet.
- **Nincs `exec`.** A bootstrap szülőfolyamatként megvárja a telepítőt, így a `trap ... EXIT` a végén letörli az egész ideiglenes könyvtárat (kibontott forrással együtt), és a telepítő kilépési kódját adja tovább. (Korábban `exec` volt, ami miatt a takarítás nem futott le.)

## 4. Szerkezet: host és chroot

A telepítés két világban fut:

- **host**: az ISO élő rendszere. Itt kérdezünk, particionálunk, `pacstrap`-pel telepítjük az alaprendszert.
- **chroot**: az `arch-chroot /mnt` után, az újonnan telepített rendszerben. Itt állítjuk be a nyelvet, a felhasználót,
  a GRUB-ot, az AUR-csomagokat, a témákat.

```
install.sh                      indító (bootstrap)
src/main.sh                     főfolyamat
src/config.sh                   átírható beállítások (időzóna, alapnevek, kernelparaméter-javítások)
src/lib/                        alapsegédek (00-core), dialog-burkolók (20-ui)
src/steps/                      a host oldali lépések, sorrendben (10-, 15-, 20-, ... 60-)
src/chroot/                     a célrendszerben futó modulok (00-common ... 90-phase2, main.sh)
src/data/files/                 szó szerinti fájlok, a célra másolt könyvtár, extras.conf
tests/                          tesztek
```

A fájlnevek számelőtagja adja a **betöltési sorrendet**. A `main.sh` így tölti be őket:

```bash
for f in "$BL_SRC"/config.sh "$BL_SRC"/lib/*.sh "$BL_SRC"/steps/*.sh; do source "$f"; done
```

A főfolyamat ezért olvasható, mint egy szkript-vázlat:

```bash
main() {
  : > "$LOG_FILE"
  set_console; banner; read -r _
  preflight
  detect_hardware
  ask_basics; ask_software; ask_disk; confirm_all
  usb_notice
  INSTALL_START=$SECONDS
  prog_init
  pbar 2  "Lemezek előkészítése";  prepare_disks
  pbar 8  "Alaprendszer telepítése (pacstrap)"; install_base
  pbar 45 "Rendszerbeállítás";     configure_system
  pbar 100 "Kész";                 finish
}
```

### A host és a chroot közötti híd

A chrootba **nem** adunk át változókat környezeten át, hanem egy fájlt (`/root/install.env`) írunk, amit a chroot
beforrásol. A `printf '%q'` biztonságosan idézi az értékeket (szóköz, idézőjel, `$` sem okoz gondot):

```bash
printf 'I_HOST=%q\n' "$HOSTNAME_"
printf 'I_USER=%q\n' "$USERNAME_"
printf 'I_DE=%q\n'   "$DE"
...
} > /mnt/root/install.env
chmod 600 /mnt/root/install.env
```

Ezután a host a célrendszerre másolja a chroot-modulokat, a közös könyvtárat és a szó szerinti fájlokat, a chroot pedig
két fázisban fut le:

```bash
arch-chroot /mnt /root/bluelight-chroot/main.sh phase1   # alapbeállítás: idő, nyelv, felhasználó, GRUB, szolgáltatások
...  (a jelszavakat a host állítja be chpasswd-vel)
arch-chroot /mnt /root/bluelight-chroot/main.sh phase2   # AUR, témák, extrák, asztali környezet finomhangolása
```

**Miért két fázis?** A `phase1` az, ami nélkül a rendszer nem indul (ha hibázik, megkérdezzük, folytassuk-e). A `phase2` a
„szépítés": AUR-csomagok, témák, GitHub-letöltések. Ezek hálózatfüggők és hibára hajlamosak, ezért hibájuk **nem** teszi
használhatatlanná a rendszert, csak figyelmeztetés lesz belőlük. A telepítés végén az `install.env` és a chroot-modulok törlődnek.

## 5. Hibakezelés: miért nincs `set -e`

Egy telepítőnél a `set -e` (hiba esetén azonnali kilépés) kétélű: egy jelentéktelen hiba (pl. egy téma nem tölthető le)
az egész telepítést leállítaná. A mi kódunk ezért `set -uo pipefail`-t használ, **`-e` nélkül**, és a hibákat tudatosan kezeli:

```bash
warn() { printf '%s [!]%s %s\n' "$YEL" "$RST" "$*" >&2; printf '%s\n' "$*" >> "$WARN_FILE"; }
die()  { prog_end 2>/dev/null; printf '\n%s [HIBA]%s %s\n' "$RED" "$RST" "$*" >&2; exit 1; }
must() { "$@" || die "Sikertelen parancs: $*  (napló: $LOG_FILE)"; }
```

A használatuk szabálya:

| Eszköz | Mikor | Példa |
|---|---|---|
| `must <parancs>` | ha a hiba után nincs értelme folytatni | `must sgdisk --zap-all "$TARGET"` |
| `warn "szöveg"` | ha a lépés nem sikerült, de a rendszer használható | `warn "A Hanabi telepítése nem sikerült."` |
| `die "szöveg"` | ha helyreállíthatatlan a helyzet | `die "A pacstrap háromszor is hibázott"` |

A `warn` kiírja a hibát, **és** a `warnings.txt`-be is gyűjti, így a telepítés végén egy összefoglalót tudunk mutatni.
Ha nincs figyelmeztetés, a fájl nem is jön létre (ezért hiányzik egy hibátlan telepítés után).

A `set -u` (nem definiált változó = hiba) viszont bekapcsolva marad: ez fogja meg az elgépelt változóneveket, és
megakadályozza az olyan veszélyes hibákat, mint a `rm -rf "$DIR/"` üres `$DIR`-rel. A törléseket ezen felül védjük is:

```bash
rm -rf "${SRC_DIR_LAST:-/nonexistent}"
```

## 6. Felhasználói felület és beviteli ellenőrzés

A felület a `dialog` programra épül (menük, jelölőnégyzetek, beviteli mezők). A burkoló függvények (`menu`, `ask`, `yn`,
`msg`…) a `src/lib/20-ui.sh`-ban vannak, így a hívó kód rövid marad:

```bash
DE=$(menu "Asztali környezet" "Milyen asztali környezetet szeretnél?" \
    xfce  "XFCE   - könnyű, gyors, Whisker menü (alapértelmezett)" \
    gnome "GNOME  - modern, letisztult" \
    kde   "KDE Plasma - testreszabható" \
    none  "Nincs  - csak konzolos rendszer") || cancel
```

### Folyamatjelző

A telepítés közben a képernyő felső sora a címsor, az alsó egy százalékos sáv, a kettő között görgetődik a napló. Ezt
terminál-vezérlőkódokkal (görgetési tartomány + kurzor mentése/visszaállítása) oldjuk meg, külső program nélkül:

```bash
pbar() {   # pbar <százalék> <felirat>
  ...
  printf '\e7\e[%d;1H\e[0;97;44m %3d%% \e[0m\e[42m%*s\e[44m%*s\e[0m ... \e8' ...
}
```

### Ellenőrzés beíráskor

A hibás bemenetet **ott** kell elkapni, ahol beírják, nem három lépéssel később, egy összeomlásban. A felhasználónévnél
ez különösen fontos volt: egy ékezetes név (pl. „Kristóf") a későbbi lépésekben összeomlást okozott volna.

```bash
[[ $HOSTNAME_ =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]] && break
[[ $USERNAME_ =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && break
```

Érvénytelen név esetén a telepítő nem dobja ki a felhasználót, hanem **újrakérdez, és javaslatot ad** (az ékezeteket
átírja: „Kristóf" → „kristof"). A kernelparaméterek mezője is csak biztonságos karaktereket enged, mert az érték az
`/etc/default/grub` idézőjelei közé és `sed`-be kerül:

```bash
kparams_valid() { [[ $1 =~ ^[A-Za-z0-9_.,=:/+-]*([[:space:]]+[A-Za-z0-9_.,=:/+-]+)*[[:space:]]*$ ]]; }
```

## 7. Lemezkezelés

Három mód van: **új lemez** (mindent töröl), **meglévő /home megtartása**, és **kézi partícióválasztás**.
A közös szabály: a telepítő **soha nem érinti az ISO-t tartalmazó lemezt**, és a törlés előtt összegzést mutat, megerősítést kér (az alapértelmezett válasz a „nem").

```bash
live_disk_name() {
  local src
  src=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)
  [[ -n $src ]] && lsblk -no PKNAME "$src" 2>/dev/null | head -n1
}
```

A lemezlista ebből szűri ki a live lemezt (és a zram, loop, optikai eszközöket).

### A /home megtartása: tiszta aritmetika

A legkényesebb rész: a lemezen a `/home` marad, a körülötte lévő többi partíció törlődik és újra létrejön. A méretek
számolását **külön, tiszta függvénybe** tettük, amely csak számokat kap és ad, így lemez nélkül is tesztelhető:

```bash
keephome_math() {
  local lss=$1 hs512=$2 hl512=$3 disk_bytes=$4
  local gib=$(( 1073741824 / lss )) align=$(( 1048576 / lss ))
  ...
  ESP_S=$align
  ESP_E=$(( ESP_S + ESP_SIZE_GIB * gib - 1 ))
  ROOT_S=$(( ESP_E + 1 ))
  ROOT_E=$(( h_start - 1 ))
  ...
}
```

A logikai szektorméretet (512 vagy 4096 bájt) is kezeli, a partíciókat 1 MiB-re igazítja.

### BIOS (legacy) gépek

A régi gépeknél (pl. a 16 éves Dell laptop) a GRUB-nak GPT lemezen **BIOS boot partíció** kell. A telepítő ezt a lemez
elején lévő szabad résbe teszi (a GPT-tábla és az első partíció közé), meglévő partícióhoz nem nyúl. A „van-e elég hely"
kérdést ismét egy tiszta függvény dönti el:

```bash
bios_gap_range() {   # <első használható szektor> <legkisebb partíció-kezdet> <logikai szektorméret>
  local first=$1 minstart=$2 lss=$3 align end
  align=$(( 1048576 / lss ))
  end=$(( (minstart < align ? minstart : align) - 1 ))
  (( (end - first + 1) * lss >= 262144 )) || return 1      # legalább 256 KiB kell
  printf '%s %s' "$first" "$end"
}
```

## 8. Hardverfelismerés és régi gépek

A felismerő függvények **tiszták**: szöveget kapnak (pl. az `lspci` kimenetét), és szöveget adnak vissza. A tesztek
ezért valódi hardver nélkül, kitalált kimenettel is ellenőrzik őket.

```bash
gpu_from_lspci() {   # lspci -nn kimenetéből: nvidia > amd > intel > other
  ...
    case ${BASH_REMATCH[1]} in
      10de) best=nvidia ;;
      1002) [[ $best == nvidia ]] || best=amd ;;
      8086) [[ $best == other ]] && best=intel ;;
    esac
}
```

Hibrid gépeknél (pl. Intel + NVIDIA) az erősebb gyártó nyer. A felismert driver a menüben **előre ki van jelölve**, de
átírható.

### Gépspecifikus javítások: adatként

Ami egy konkrét gépnél kell (pl. a Dell Latitude E5410 régi Intel videója `nomodeset`-et igényel), az **adat**, nem kód:

```bash
declare -gA KPARAM_QUIRKS=(
  ["Latitude E5410"]="nomodeset"
)
```

A telepítő a DMI terméknévből (`/sys/class/dmi/id/product_name`) felismeri a gépet, és felajánlja a paramétert (a kérdésnél
átírható). Új gép felvétele egyetlen sor. A live rendszer kernelparancssorából is átveszi a gépspecifikus paramétereket
(`nomodeset`, `acpi=…`, `i915.*`…), mert amivel az ISO elindult a gépen, az valószínűleg a telepített rendszernek is kell.

A kommentben rögzítettük a **kipróbálás eredményét** is („az `acpi=noirq` a 7.x kernelen nem elég, kipróbálva
2026-12"). Ez a fajta megjegyzés a jövőbeli énünknek szól: miért pont ez az érték.

### A GRUB felbontása

A GRUB-témák Full HD-ra készültek, ezért ha a kijelző legalább 1920×1080, marad az; kisebb kijelzőn a natív felbontást
használjuk (ez volt a régi laptop felbontási gondjának megoldása):

```bash
gfxmode_for() {   # <fb0/virtual_size>
  ...
  if (( w >= 1920 && h >= 1080 )); then printf '1920x1080,auto'; else printf '%sx%s,auto' "$w" "$h"; fi
}
```

## 9. Szó szerinti fájlok

A régi script tele volt hosszú `cat > fájl <<'EOF'` blokkokkal (konfigfájlok, kis szkriptek). Ezeket külön fájlba emeltük
(`src/data/files/…`), és egy egysoros segéd másolja a helyükre:

```bash
put_file() { cat "$BL_FILES/$1" > "$2"; }   # put_file <forrás a files/ alatt> <cél>
```

```bash
put_file samba/smb.conf /etc/samba/smb.conf
put_file gnome/00-bluelight.dconf /etc/dconf/db/local.d/00-bluelight
```

Előnyök:

- A konfigfájl **valódi fájl**, szerkesztőben színezve látszik, és külön `bash -n`-nel ellenőrizhető.
- A kód rövidebb és olvashatóbb: a logika és a szöveg nem keveredik.
- A változót nem tartalmazó (idézett) heredocok így **szó szerint** egyeznek a régivel; a változót tartalmazók (`<<EOF`)
  a kódban maradtak, mert ott a behelyettesítés a lényeg.

A tesztek ellenőrzik, hogy minden `put_file` hivatkozás létező fájlra mutat.

## 10. Az extrák katalógusa

Az extra csomagok és szolgáltatások (LibreOffice, Steam, Samba, Hanabi…) eredetileg **három helyen** voltak
felsorolva: a telepítő jelölőnégyzet-listájában, a csomaglistában és a `bluelight-apps` katalógusában. Új extra
felvételekor mindhármat módosítani kellett, és könnyű volt elrontani.

Most **egyetlen fájl** (`src/data/files/extras.conf`) az igazság forrása. Egy sor egy extra:

```
# id | cím | súgó | alap | pacman | AUR | ellenőrző | alk.-cím | post | unpost | jelzők
flipclock|Képernyőkímélő: Flip óra|Lapozós óra magyar dátummal...|on|||flipclock-hack|Flip óra (lapozós óra képernyőkímélő, saját GitHub)|install_flipclock||host,apps
```

| Mező | Jelentése |
|---|---|
| `alap` | alapból bepipált-e (`on`/`off`) |
| `pacman`, `AUR` | a települő csomagok |
| `ellenőrző` | csomagnév vagy útvonal: ebből látja a `bluelight-apps`, hogy fent van-e |
| `post` / `unpost` | a telepítés utáni / eltávolítás előtti függvény neve |
| `jelzők` | `host` (a telepítő listájában), `apps` (a `bluelight-apps`-ban), `m=a+b` (összevont tétel) |

Egy közös értelmező (`parts/05-catalog.sh`) olvassa be, ugyanazt használja a host, a chroot és a `bluelight-apps`:

```bash
catalog_load() {
  while IFS='|' read -r id title help def pac aur check label post unpost flags; do
    [[ -z $id || $id == \#* ]] && continue
    CAT_IDS+=("$id")
    C_TITLE[$id]=$title; C_PAC[$id]=$pac; C_AUR[$id]=$aur; ...
  done < "$1"
}
```

Az összevont tétel (`devtools` = `godot` + `androidsdk`) a tagjaik csomagjainak uniója: a telepítőben egy pipa,
a `bluelight-apps`-ban két külön tétel.

**A kivételek a kódban maradtak**, mert nem adatok, hanem logika: ami a videókártyától (`ollama-cuda` csak NVIDIA-n) vagy a
asztali környezettől (XScreenSaver csak XFCE alatt) függ.

### Hogyan bizonyítottuk, hogy semmi sem változott?

A katalógusra átállás előtt elmentettük a régi kód által előállított csomaglistát **400 kombinációra** (4 asztali
környezet × 4 videókártya × 25 kijelölés), majd az új kóddal is előállítottuk, és halmazként összevetettük: azonos.
Ugyanez igaz az AUR-listára és a `bluelight-apps` mind a 18 tételére. A későbbi módosításoknál a `tests/test_catalog.sh`
őrzi az épséget (mezőszám, egyedi azonosítók, a hivatkozott függvények léteznek).

## 11. AUR-csomagok: az ideiglenes építő felhasználó

Az AUR-csomagot (`makepkg`) nem szabad rootként építeni. A telepítő ezért létrehoz egy **ideiglenes `builder`
felhasználót**, jelszó nélküli sudo-val, és a végén törli:

```bash
builder_up() {
  useradd -m -d /var/tmp/builder -s /bin/bash builder
  echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/99-builder
  chmod 440 /etc/sudoers.d/99-builder
  ...
}
builder_down() {
  runuser -u builder -- gpgconf --kill all >/dev/null 2>&1     # a gpg-agent nélkül a userdel elbukna
  pkill -u builder; sleep 1; pkill -9 -u builder
  userdel -rf builder; rm -f /etc/sudoers.d/99-builder
}
```

Tervezési döntések:

- **A builder home-ja a `/var/tmp`-ben van, nem a `/home` alatt.** A meglévő `/home` megtartásakor így a builder
  semmit nem szennyez a felhasználói adatok között.
- **A tisztítás a kritikus rész.** Egy rajta maradt háttérfolyamat (`gpg-agent`) megakadályozta a törlést, és a
  builder a sudo-jogával ott maradt. Ezért a törlés előtt kifejezetten leállítjuk a folyamatait.
- **A `yay` oldja fel az AUR-függőségeket** (pl. a ProtonUp-Qt python-moduljait), nem kézzel soroljuk fel őket.
- **Újrapróbálkozás.** Az AUR és a GitHub néha átmenetileg hibát ad (503). Csomagonként háromszor próbálkozunk, szünettel, és
  csak akkor szólunk, ha a csomag végül sincs fent:

```bash
for try in 1 2 3; do
  runuser -l builder -c "... yay -S --noconfirm --needed ... $pkg" && { ok=1; break; }
  pacman -Q "$pkg" >/dev/null 2>&1 && { ok=1; break; }
  (( try < 3 )) && { echo "  (újrapróbálom 20 mp múlva: $pkg, $try/3)"; sleep 20; }
done
(( ok )) || pacman -Q "$pkg" >/dev/null 2>&1 || warn "AUR-csomag nem települt: $pkg"
```

A saját GitHub-projektek (wxscreensaver, Flip óra) ugyanígy, `git clone` + `makepkg -si` módon települnek, 180 másodperces
időkorláttal, hogy egy lefagyott letöltés ne akassza meg a telepítést. Az **Eszterga CNC Editor** kész Arch-csomag (`Eszterga-CNC-Editor-Arch.pacman`) a
saját repó `legujabb` kiadásából: a telepítő letölti (újrapróbálkozással), ellenőrzi, hogy a csomag neve `eszterga-cnc-editor`-e, és `pacman -U`-val
telepíti; a függőségeit (gtk3, nss, alsa-lib…) a pacman a hivatalos tárolóból hozza.

## 12. A célrendszeren maradó könyvtár és a `bluelight-apps`

A telepítés után a rendszeren marad egy kis könyvtár, amelyet a `bluelight-apps` és a későbbi szkriptek használnak:

```
/usr/local/lib/bluelight/lib.sh        közös függvények (builder_up, aur_install, ...)
/usr/local/lib/bluelight/parts/*.sh    témánként (katalógus, AUR, extrák, KVM, nyomtató, automatikus frissítés)
/usr/local/share/bluelight/files/      a szó szerinti fájlok és az extras.conf
/usr/local/bin/bluelight-apps          utólagos telepítő/eltávolító
```

A `bluelight-apps` ugyanazt a katalógust olvassa, mint a telepítő, ezért **amit a telepítő feltesz, azt utólag is
kezelni tudja**. Ha egy extrához `post` függvény tartozik (pl. a nyomtató beállítása), azt is lefuttatja.

A GRUB-téma utólagos cseréje ugyanitt van. Ez a telepítéskori témából indul, a témát GitHubról tölti le, a
`/etc/default/grub`-ot módosítja, majd `grub-mkconfig`-ot futtat.

## 13. Biztonság: tűzfal, hálózat, jogosultságok

**Tűzfal (ufw).** Bejövő forgalom tiltva, kimenő engedve. Két szabálycsoport kivétel:

- a torrentkliens portja (45682) bárhonnan, mert a partnerek az internetről jönnek;
- a Samba és a Windows-hálózat-felfedezés portjai **csak a helyi (magán) hálózatokról**:

```bash
for net in "${LAN_NETS[@]}"; do            # 192.168/16, 10/8, 172.16/12, fe80::/10, fd00::/8
  for r in "139,445 tcp" "137:138 udp" "3702 udp" "5357 tcp"; do
    ufw allow from "$net" to any port "${r% *}" proto "${r#* }" ...
  done
done
```

A Samba így a lakásban látszik, az internet felől zárva marad.

> **Buktató:** először a szabályokat a `user.rules` fájlba írtuk nyers sorokkal. Az `ufw` ezeket sem mutatta a
> `ufw status`-ban, sem nem töltötte be. A megoldás: a szabályokat az `ufw allow` paranccsal vesszük fel, **még a
> bekapcsolás előtt** (kikapcsolt ufw-nál ez csak a szabályfájlokat írja, így a chrootban is működik), és csak utána
> állítjuk `ENABLED=yes`-re.

**Jogosultságok.** A felhasználó a `wheel` csoporttal kap sudo-t (`/etc/sudoers.d/10-wheel`), emellett a szükséges
csoportokba kerül (`storage`, `audio`, `video`, `libvirt`, `sambashare`…). A root jelszavát is bekéri a telepítő.

**Lemezvédelem.** Három réteg, hogy ne törlődjön rossz lemez:

1. a célok listájából kimarad a live ISO lemeze, a zram/loop/optikai eszköz, és minden **csatolt vagy swapként használt** lemez/partíció (`dev_in_use`);
2. a megerősítő ablak kiírja a lemez modelljét és sorozatszámát, az alapértelmezett válasz „nem";
3. közvetlenül a romboló lépések előtt `assert_targets_safe` újra ellenőriz, és hibánál `die`.

```bash
dev_in_use() { lsblk -nro MOUNTPOINTS "$1" 2>/dev/null | grep -q '[^[:space:]]'; }   # csatolva VAGY [SWAP]
...
release_own_mounts      # csak a telepítő SAJÁT maradványai (/mnt, saját swap)
assert_targets_safe     # ... és csak utána az ellenőrzés
```

> **Buktató:** az első változat az ellenőrzés előtt `swapoff -a`-t futtatott, így az idegen, aktív swap láthatatlanná
> vált a védelem számára. Most csak a telepítő által bekapcsolt swapot oldja fel (`/run/bluelight-swap` listából);
> minden más aktív swap megállítja a törlést. A sorrendet a `test_disksafe.sh` őrzi.

A részletes áttekintés (külső források, maradó kockázatok): [SECURITY.md](SECURITY.md).

**Jelszavak.** A jelszó csak a memóriában van, és `chpasswd`-nak megy a csővezetéken, nem parancssori argumentumként
(az `ps` listában látszana).

**A telepítés végén törlődik** az `install.env` és a chroot-modulok.

## 14. Automatikus frissítés

Választható extra (alapból ki), nem informatikus felhasználók gépére. Egy systemd időzítő hetente egyszer lefuttatja a
`pacman -Syu`-t (előtte a kulcstartó frissítésével) és a Flatpak-frissítést. A tervezési szempontok:

- **Óvatosság:** csak hálózattal és töltőn (vagy 30% feletti akkuval) fut; a pacman zárolását tiszteletben tartja; ha a
  frissítés kézi beavatkozást kérne, a pacman alapértelmezett „nem" válasza miatt nem csinál semmit (a napló jelzi).
- **Visszaállíthatóság:** btrfs gyökérnél frissítés előtt **pillanatkép** készül (`/.snapshots/autoupdate-*`), az utolsó 3 marad.

```bash
snapshot() {
  [[ $(findmnt -no FSTYPE / 2>/dev/null) == btrfs ]] || return 0
  ...
  if btrfs subvolume snapshot -r / "$d/autoupdate-$(date +%F_%H%M)"; then
    while read -r old; do btrfs subvolume delete "$old"; done < <(ls -1d "$d"/autoupdate-* | sort | head -n -3)
  fi
}
```

- **Tájékoztatás:** asztali értesítés a frissítés végén (kész / új kernel, újraindítás kell / hiba). Egyetlen értesítés
  marad: a „kész" felváltja a „folyamatban"-t. Ha éjjel futott, a következő bejelentkezéskor jelenik meg, **egyszer**
  (a felhasználó home-jában egy jelölőfájl mutatja, hogy látta-e).
- **Tesztelhetőség:** az állapotfájl helye felülírható környezeti változóval (`BL_AU_STATUS`), így a teszt nem nyúl a rendszerhez.

## 15. Külső kiegészítő javítása: a Hanabi esete

A Hanabi egy GNOME-kiterjesztés élő (videó) háttérképhez. Nincs rajta az extensions.gnome.org-on, forrásból kell építeni, és a
GNOME 51-gyel nem kompatibilis (a `Shell.GLSLEffect` osztály, amit a lekerekített sarkokhoz használ, megszűnt). A
megoldás három rétegű, és **a telepítő önmagát védi**:

1. **Ág a GNOME-verzió szerint** (50-től a `main`, régebbinél a `javascript`).
2. **A verzió beírása a metadata-ba**, különben a Shell „nem kompatibilis"-nak veszi.
3. **Egy kis javítófájl** (`patches/hanabi-no-glsl.patch`), amely tartalék osztályt ad, ha a `GLSLEffect` hiányzik
   (a videó működik, csak a lekerekített sarok marad el):

```ts
export const RoundedCornersEffect = !(Shell as any).GLSLEffect ? GObject.registerClass(
    class RoundedCornersEffect extends Clutter.Effect {
        setBounds(_bounds: number[]): void {}
        ...
    }
) : GObject.registerClass(
    class RoundedCornersEffect extends Shell.GLSLEffect { ... }
```

Ha a javítás egyszer nem alkalmazható (a Hanabi forrása megváltozott), a telepítő figyelmeztet, és **a telepítés megy
tovább**. Az építéshez ideiglenesen kellő eszközöket (`meson`, `nodejs`, `npm`) a végén eltávolítja, ha nem voltak ott előtte.
A kiterjesztés telepítve lesz, de **nincs bekapcsolva**: ezt a felhasználó dönti el.

A tanulság: külső kód módosítását a lehető legkisebb, **egy helyen** tartott, ellenőrizhetően alkalmazható javítással oldjuk
meg, és a hibája ne vigye magával az egész telepítést.

## 16. Naplózás

A hosszabb parancsok `script` alatt futnak, így a kimenetük színesen jelenik meg a képernyőn **és** naplózódik is:

```bash
run_logged() { script -qefa -c "$(printf '%q ' "$@")" "$LOG_FILE"; }
```

A nyers napló viszont terminálvezérlő-kódokkal és a pacman folyamatjelzőivel van tele (egy telepítésnél ~8,8 MB), ami
olvashatatlan. A telepítés végén ezért két változat kerül a célrendszerre:

- `/var/log/arch-install.log`: **tisztított** (kb. 0,5 MB): a vezérlőkódok, folyamatjelzők, git-állapotsorok és az üres
  sorok nélkül, a lépéssorokkal (`->`), figyelmeztetésekkel és hibákkal;
- `/var/log/arch-install.raw.log.gz`: a nyers napló tömörítve, ha mégis kellene.

```bash
clean_log() {
  sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g; ... s/\x1b8/\n/g' "$1" \
    | tr '\r' '\n' \
    | grep -vE '\[[-Cco ]{8,}\] *[0-9]+%|^(remote: )?(Counting|Compressing|Receiving|Resolving|Enumerating) (objects|deltas)|...' \
    | sed '/^[[:space:]]*$/d' | uniq > "$2"
}
```

A telepítés végén az időtartam is bekerül a naplóba. Ha a telepítés közben egy lépés hibázik (pl. a Hanabi építése),
a napló az érintett kimenet **utolsó 60 sorát** is tartalmazza, hogy a hiba oka kiderüljön.

## 17. Tesztelés

A tesztek (`bash tests/run.sh`) **nem igényelnek root-ot, lemezt vagy internetet**. Ez a tiszta függvények és az
adatvezérelt szerkezet közvetlen előnye.

| Teszt | Mit ellenőriz |
|---|---|
| `test_syntax.sh` | minden modul szintaxisa (`bash -n`); a Python-szkript `py_compile`-lal |
| `test_modules.sh` | a várt függvények léteznek, nincs duplikált definíció, a `put_file` hivatkozások létező fájlokra mutatnak |
| `test_catalog.sh` | az `extras.conf` épsége (mezőszám, egyedi azonosítók, létező függvények), a csomaglista a katalógusból áll össze |
| `test_portable.sh` | hordozható mód: a csomaglistában minden GPU-illesztő és mindkét mikrokód, az `autodetect` kikerül az initramfs-hookok közül |
| `test_usb.sh` | USB-s cél felismerése, `[USB]` jelölés, GRUB NVRAM nélkül, hordozható mód felajánlása |
| `test_hardware.sh` | videókártya- és wifi-felismerés, kernelparaméterek, GRUB-felbontás, a BIOS boot partíció helyének számítása |
| `test_chroot.sh` | az `install.env` és a fájlok előkészítése egy hamis célkönyvtárba |
| `test_cleanlog.sh` | a naplótisztítás: a lényeges sorok megmaradnak, a zaj kiszűrődik |
| `test_disksafe.sh` | lemezvédelem: csatolt lemez / aktív swap felismerése (stubbolt `lsblk`), nem létező cél elutasítása, a védelem sorrendje, a bootstrap `exec`-mentessége |

A teszt-segéd rövid, de elég:

```bash
t_ok()   { printf '  \e[32mok\e[0m   %s\n' "$1"; }
t_fail() { printf '  \e[31mHIBA\e[0m %s\n' "$1"; T_FAIL=$((T_FAIL+1)); }
assert_eq() { if [[ $1 == "$2" ]]; then t_ok "$3"; else t_fail "$3 (várt: '$2', kapott: '$1')"; fi; }
```

A GitHub Actions minden pusholásnál lefuttatja a teszteket (és a `shellcheck`-et a hibaszintű találatokra).

### Amit a teszt nem fed le

A valódi telepítést (lemez, hálózat, AUR, GitHub) a gépen kell kipróbálni. Ezért **minden nagyobb változtatás után egy
valódi telepítés** (virtuális gépen, majd éles gépen) és a napló átnézése következik. Ez a munkamenet sokat ért: így derült
ki például a Hanabi GNOME 51-es hibája, ami a tesztekben nem látszott.

## 18. Buktatók és tanulságok

Ezek a menet közben kijavított hibák, a kódban érvényesülő szabályokkal együtt.

| Hiba | Ok | Tanulság |
|---|---|---|
| A pacman függőségi hibát adott az ISO-n | az élő ISO-n az `openssl` telepítése ütközést okozott | az ISO-n csak a feltétlenül kellő csomagot telepítsük; teszt védi a lista tartalmát |
| Ékezetes felhasználónévnél összeomlás | a név később a rendszerparancsokba került | beíráskor ellenőrizni, javaslatot adni, nem kidobni |
| `invalid proportional value '74.4%'` a GRUB-témánál | a `theme.txt`-ben csak egész százalék megengedett | a témaleíró értékeit egészre kerekíteni |
| A `builder` felhasználó nem törlődött, a `sudo` hibázott | a `gpg-agent` háttérfolyamat megmaradt | törlés előtt a felhasználó folyamatait le kell állítani |
| A `hp-setup` megakadt a bővítmény-frissítésnél | a csomag és a bővítmény verziója eltért | az `hplip.state` fájlban a verziót szinkronizálni |
| Az `ufw` szabályai nem jelentek meg | nyers sorokat írtunk a `user.rules`-ba | mindig a program saját parancsán (`ufw allow`) át konfiguráljunk |
| A `sed y/…/` az ékezetes átírásnál hibázott | a `y` parancs csak UTF-8 területi beállítással kezeli az ékezeteket | `LC_ALL=C.UTF-8` használata a teszt alatt |
| A Hanabi nem töltött be GNOME 51 alatt | a `Shell.GLSLEffect` megszűnt | külső kód módosítása kis, ellenőrizhető javítással |
| A napló olvashatatlan volt (8,8 MB) | vezérlőkódok, folyamatjelzők | a nyers naplót külön, a tisztítottat külön tárolni |
| A tag-push a fejlesztői környezetben tiltott | a hálózati proxy blokkolja | a kiadás címkéjét a GitHub felületén kell létrehozni |

A legfontosabb általános tanulságok:

1. **Valódi gépen kipróbálni** minden jelentős változást; a tesztek a logikát védik, a valóság a többit mutatja meg.
2. **Kis lépésekben haladni**, és minden lépés után ellenőrizni (a katalógusra átállásnál a 400 kombináció összevetése).
3. **Hibát a keletkezési helyén kezelni**: beíráskor ellenőrizni, a mellékes hibát figyelmeztetéssé szelídíteni.
4. **A napló is termék**: ha nem olvasható, a hibakeresés lassú.

## 19. Új funkció hozzáadása: receptek

### Új extra felvétele (pl. egy új program)

1. Új sor az `src/data/files/extras.conf`-ban (id, cím, súgó, alap, csomagok, ellenőrző, jelzők).
2. Ha a telepítés után külön lépés kell (szolgáltatás indítása, konfig), írj egy `post` függvényt a
   `src/data/files/lib/bluelight/parts/20-extras.sh`-ban, és add meg a nevét a sorban.
3. Ha külön eltávolító lépés kell, `unpost` függvény a `bluelight-apps`-ban.
4. Ha a telepítés csak bizonyos asztali környezetnél vagy videókártyánál kell, azt kivételként a kódban kezeld (lásd
   `ollama-cuda`, `hanabi`).
5. `bash tests/run.sh` – a katalógusteszt jelzi az elírást.

### Új gép kernelparaméterrel

Egy sor a `src/config.sh` `KPARAM_QUIRKS` tömbjében, a DMI terméknévvel (`cat /sys/class/dmi/id/product_name`):

```bash
["Latitude E5410"]="nomodeset"
```

### Új konfigfájl

Tedd a `src/data/files/` alá, és másold a helyére `put_file <forrás> <cél>`-lal. A teszt ellenőrzi a hivatkozást.

### Új szolgáltatás a chrootban

Egy függvény a megfelelő `src/chroot/*.sh` modulban, hívás a `phase1`-ből vagy a `phase2`-ből. Ha a hibája nem teszi
használhatatlanná a rendszert, `warn`-nal jelezz, ne `die`-jal.

### Kiadás

1. `VERSION` emelése, bejegyzés a [CHANGELOG](CHANGELOG.md)-ba.
2. Valódi telepítés (VM, majd éles gép), napló átnézése.
3. Címke a GitHub felületén (`v0.x.y`), és az indítás a címkével: `BL_REF=v0.x.y`.
