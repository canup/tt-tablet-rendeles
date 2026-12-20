# TT tablet rendelés – döntésnapló

A D-0XX+1…+58 döntések a „01 ERP rendszer offline mód megvalósítása” chatben vannak; innentől ez a fájl vezeti a naplót.

> Számozási ütközés: a chatben a +57 a „nincs felugró ablak a megjegyzéshez” döntés volt. A „jelzések a rendelés XML-jébe” döntés ezért itt +57b néven szerepel.

| Szám | Döntés | Dátum |
|---|---|---|
| +57b | A rendelés jelzései (flags) a rendelés XML-jébe kerülnek: `Order@flags`, szóközzel elválasztott kódok, kötött sorrendben. Egyik sem tartja vissza a rendelést. | 2026-12-15 |
| +59 | Nincs webes admin. A rendelés beérkezéskor rögtön RN XML-be kerül, ellenőrzés nélkül; minden döntés a Pegazusban. | 2026-12-15 |
| +60 | A felhasználókat a Pegazus adja: `FHnnnnnn.XML`, teljes lista (felhasználónév, név, árjog none / limited + % / free, aktív, ~~PIN~~). Módosította: +80 (PIN nincs), +81 (felhasználónév és név helyett `tabletNo`). | 2026-12-15 |
| +61 | ~~Első belépés és jelszócsere egyszer használható belépőkóddal.~~ Felváltotta: +71. | 2026-12-15 |
| +62 | Csak státuszriport marad: csak olvasható, sima HTTP a belső hálózaton, belépés nélkül, + szövegfájl a `\TTXML\` mappában (`STATUSZ.TXT`). A tablet API csak Tailscale-en át érhető el. | 2026-12-15 |
| +63 | A státuszriportot mai Windows-os gépekről nézik, XP-hez nem kell igazodni. | 2026-12-15 |
| +64 | A beállítások (szinkronszínek, qtyWarn, closedWarnDays stb.) konfigurációs fájlban vannak a NAS-on. | 2026-12-15 |
| +65 | A tablet szinkronkor jelenti a lezárt, el nem küldött rendeléseinek számát; ez megjelenik a riportban. | 2026-12-15 |
| +66 | Adatbázis: SQLite (a DS216+II 1 GB memóriája miatt, bővítés nélkül), egy alkalmazáskonténerben. Szerver: Node.js + better-sqlite3. A specifikáció 2. fejezetében a „PostgreSQL” átírandó. | 2026-12-15 |
| +67 | Pénz egész fillérben (707,87 Ft = 70787), áfa és kedvezmény-százalék századszázalékban (27 % = 2700), a szerveren és a tableten is. A bruttó egész számos képlettel, 0,5-től felfelé kerekítve; az XML-ben változatlanul pont tizedesjellel. | 2026-12-15 |
| +68 | A rendelésszámot a tablet adja az első lezáráskor: `TT-ÉÉÉÉHHNN-NNN` (pl. `01-20261215-001`). TT = tabletszám, a tablet beállítása (telepítéskor adja meg a rendszergazda); NNN tabletenként naponta 001-től. A szerver szinkronkor megadja a tablet aznapi legnagyobb beérkezett sorszámát, így újratelepítés után sem ismétlődik szám. A riport mutatja a hiányzó számokat. A szerver által adott `T-ÉÉÉÉ-NNNNNN` szám megszűnik. | 2026-12-15 |
| +69 | Újraküldés: az elküldött rendelés a tabletről újraküldhető ugyanazzal az azonosítóval és számmal; a következő RN fájlba újra bekerül, a Pegazus a már ismert rendelésszámot kihagyja. | 2026-12-15 |
| +70 | Elküldött rendelés törlésével a rendszer nem foglalkozik: lemondás telefonon, a Pegazusban. | 2026-12-15 |
| +71 | ~~Belépés felhasználónévvel és PIN-nel (4–6 számjegy). A PIN-t a Pegazus adja (FH `pin`); jelszó és egyszer használható belépőkód nincs. Új PIN vagy letiltás a következő szinkronnál kijelentkeztet; PIN nélkül nem lehet belépni („PIN-re vár”). Próbálkozáskorlát nincs, a PIN a szerveren nyíltan, a tableten lenyomatként tárolódik (a rendszer feltörése nem cél).~~ Felváltotta: +80. | 2026-12-15 |
| +72 | Exporthiba: a rendszer minden exportfutáskor magától újrapróbálja kiírni a rendelést, korlát nélkül; addig a státuszriport mutatja, az első hibánál e-mail a rendszergazdának. | 2026-12-15 |
| +73 | A rendelés szerverállapotai: `received` (beérkezett, a következő exportfutásra vár) → `exported` (RN fájlban, végállapot); hiba esetén `error`, sikeres újrapróbálás után `exported`. | 2026-12-15 |
| +74 | Exportfutás: a rendelés beérkezése azonnal elindít egy futást (a „beérkezett” állapot csak másodpercekig tart); hiba esetén a rendszer 5 percenként újrapróbálja (konfigurációs fájlban állítható). | 2026-12-15 |
| +75 | Tabletszám: a tablet az első indításkor bekéri (a rendszergazda adja meg), később csak rejtett beállításban módosítható; a módosítás a már lezárt rendelések számát nem érinti. | 2026-12-15 |
| +76 | ~~Az offline belépés 14 napos érvényessége PIN-nel is marad;~~ (megszűnt: +80, nincs korlát) állapotnevek a tableten és a leírásokban: Beérkezett / Átadva / Exporthiba. | 2026-12-15 |
| +77 | A +65-ös jelentés a darabszám mellett a lezárt, el nem küldött rendelések **számait** is tartalmazza. A riport a hiányzó számokat két csoportban mutatja: „A tableten vár” (egy tablet jelentette) és „Ismeretlen”. A szerver a tablet aznapi legnagyobb sorszámát a beérkezett **és a jelentett** számokból adja, a jelentés frissítése előtt számolva, így egy elveszett tablet jelentett számai újratelepítés után sem ismétlődnek. | 2026-12-15 |
| +78 | A tablet „Beállítások” képernyője (fogaskerék a belépőképernyőn és a fejlécben) rendszergazda-PIN-nel nyílik; a prototípusban beégetve: 12358. Itt állítható a tabletszám (+75), és ide kerül minden későbbi tablet-beállítás. Első indításkor a tabletszám-képernyő PIN nélkül jön fel. Élesben a rendszergazda-PIN a konfigurációs fájlból jöjjön, ne a forráskódból. | 2026-12-15 |
| +79 | Egy tablet – egy képviselő, nincs csere. Elveszett vagy cserélt tablet helyett új tablet jön, **új tabletszámmal**. A szerver minden jelentett rendelésszámot megőriz (nem cseréli le): „A tableten vár” = a képviselő legutóbbi jelentésében szerepel; „Ismeretlen” = nem érkezett be és most senki nem jelenti (látszik, mikor jelentették utoljára). A legnagyobb sorszám így a feldolgozás sorrendjétől független; a +77 „a jelentés frissítése előtt számolva” szabálya ezzel teljesül. A hiányzó számok tartománya a legnagyobb beérkezett **vagy jelentett** számig tart. | 2026-12-16 |
| +80 | **A tablet a képviselő; belépés csak helyi PIN-nel.** A szerver felé a tabletszám azonosít: ~~az FH-ban `username` = tabletszám (pl. `"03"`); név, árjog, aktív marad~~ (pontosította: +81), a `pin` megszűnik. A PIN-t (4–6 számjegy) a rendszergazda állítja be a tablet Beállítások képernyőjén (rendszergazda-PIN-nel); a tablet csak a lenyomatát tárolja és helyben ellenőrzi, a szerver nem látja; elfelejtett PIN esetén a rendszergazda újat ad. Az offline belépésnek nincs időkorlátja. Letiltás: FH `active="0"` → a szerver a következő szinkronnál elutasítja a tabletet, a tablet zárol. Azonos tabletszám elleni védelem (különben ütköző rendelésszám, amit a Pegazus csendben kihagy, +69): a tablet telepítéskor véletlen eszközazonosítót készít és minden szinkronkor küldi; a szerver a számot az első eszközhöz köti, másik eszközt ugyanazzal a számmal elutasít és a riportban mutat; a rendszergazda tudatosan felülírhatja. A szerver felé a hitelesítést a hálózati hozzáférés adja (Tailscale vagy csak telephelyi WiFi – nyitott: „Szinkron helye”). Megszűnik: „PIN-re vár”, PIN-csere miatti kijelentkeztetés, `token_version`. | 2026-12-16 |
| +81 | **Nincs felhasználónév és név.** FH: `User@tabletNo` (pontosan 2 számjegy, `00` tiltva), `priceRight`, `maxDiscountPct`, `active`; a `username` és a `name` megszűnik. RN: az `Order@salesRep` és `salesRepName` megszűnik – a képviselőt a Pegazus a vevőből tudja, a tabletszám a rendelésszámban van, a nevet a Pegazus társítja a tablethez. A tablet és a riport a tabletszámot mutatja („03-as tablet”). Eszközkötés felülírása (+80): a NAS konfigurációs fájljában (a riport mutatja az elutasított eszköz azonosítóját); újratelepítés vagy böngészőadat-törlés után ez kell. A megrendelő megerősítette (2026-12-16): 4–6 jegyű PIN név nélkül elég; elég a státuszoldal, admin nem kell. | 2026-12-16 |
| +82 | **Elutasításkor teljes zár.** Ha a szerver elutasítja a tabletet (letiltás, ismeretlen tabletszám vagy másik eszköz), a tablet minden esetben teljesen zárol: belépni sem lehet. A lezárt, el nem küldött rendelések megmaradnak; a zárolt tablet a zárképernyőről tovább próbál szinkronizálni, és ha a szerver újra elfogadja (újraengedélyezés vagy `rebind`), a zár feloldódik. | 2026-12-16 |
| +83 | **Első indítás egy lépésben:** a rendszergazda egy képernyőn adja meg a tabletszámot és a képviselő PIN-jét (rendszergazda-PIN nélkül); PIN nélkül a tablet nem enged belépni. Később mindkettő csak a Beállításokban módosítható. | 2026-12-16 |
| +84 | **Rendelés kartonra.** Cikkenként opcionális kartonméret (CK: pl. `Product@unitsPerCarton="24"`, hiánya = nincs karton). A kartonos cikk rendelhető db-ra és kartonra is; soronként egy egység (db vagy karton), vegyes mennyiség nincs; ami nem egész karton, azt db-ra rendelik (db → karton váltás csak osztható mennyiségnél). Az RN fájlba csak db megy (1 karton = 24 db, `quantity="24"`). Kartonár-kedvezmény nincs: az ár db-ra szól, ~~a kartonár csak kijelzés~~ (módosította: +92, kartonár nem jelenik meg). Felületen „karton” (a „csomag” a CS fájlé). Pontosította: +85, +92. | 2026-12-16 |
| +85 | **Karton – pontosítás.** A kartonméret a cikk saját egységében értendő (db, cs, kg, üv …), bármely egységű cikknek lehet; a `check.py` nem vizsgálja az egységet. A mennyiség mindenhol (tablet, szerver, RN) a cikk egységében tárolódik, a karton csak a rendelés módja és kijelzés. Egy cikk egy sor: a „+ karton” a meglévő sorhoz ad egy kartonnyit, az egység nem vált magától. Ha a CK-ban változik vagy megszűnik a kartonméret, a piszkozat kartonos sora karton marad, ha az új mérettel is egész karton, különben egységre vált (a mennyiség nem változik); a lezárt rendelés pillanatképe marad. Kijelzés: a karton jele a listákban „#” („2 # (24 db)”, készlet „5 # + 10 cs”), a gombokon és a kapcsolón kiírva „karton”. A `qtyWarn` és az `over_stock` a cikk egységében számol. A szerver tárolja a sor egységét (`order_unit`) és a kartonméret pillanatképét. | 2026-12-16 |
| +86 | **Az XML-formátum elfogadva.** A Pegazus fejlesztője (a projektben dolgozik) elfogadta az XSD 1.4-et (FH tabletszámmal, RN képviselő nélkül) és az 1.5-öt (CK kartonméret). A specifikáció 4. fejezetéből a „(javaslat)” jelölés, a 12. fejezetből a jóváhagyás nyitott kérdése kikerül. A Pegazus oldali (FoxPro) megvalósítás ebben a projektben, külön körben készül. | 2026-12-16 |
| +87 | **Pegazus oldal – adatforrások (FoxPro).** Telephely: `m.SzlaBef` `D` = DEB (Debrecen), `M` = MSZ (Mátészalka); telephelyenként külön Pegazus és NAS. CK: `CIKKTRZS`, ha `TIPUS=1`, a `NEV` nem „-”-vel kezdődik ~~és az `ELADAR` nem negatív (a negatív árú „Engedmény” levonó tételek nem mennek ki, 2026-12-16 az első éles CK-fájl alapján)~~ (módosította: +91, az engedménycikk is kimegy); `id`=CKKOD, `name`=NEV, `unit`=MEGYSB, `category`=FOCSOP, `netPrice`=ELADAR, `purchaseNetPrice`=BESZAR, `vatRate`=AFA, `unitsPerCarton`=KARTON (ha ≥ 2; a kartonméret helye ezzel eldőlt, meglévő mező). KS: `KESZLET`. VV: `VEVO`, ha a `NEV` nem „-”-vel kezdődik és egyelőre csak ha van `ADOSZAM` (canup, 2026-12-16), a cím a Pegazus `cim()` függvényével. FH: a meglévő `TABLET.DBF` (NO = tabletszám) új mezőkkel. A DEVIL háttérfolyamat óránként fut. | 2026-12-16 |
| +88 | **RN fogadása új táblába.** A régi CSV-s tabletkezelés (`DTA2TBL2`, `TBLORDER`, `TBLORDER.DBF`) változatlanul tovább működik; az XML-rendelések új táblába kerülnek, új menüpontokkal a régiek mellett. Az ár szigorúan a képviselő által a tableten rögzített ár; a régi `TblNetto` újraszámolása (egyedi ár, akciós ár) nem fut. | 2026-12-16 |
| +89 | **CS: csak a ma érvényes csomagok** (`CSOMHEAD.ERV01` ≤ ma ≤ `ERV02`); jövőbeli csomag nem megy ki (óránkénti küldéssel az első napján megjelenik), az XSD nem változik. A tétel `netUnitPrice` értéke vevő nélkül számolt ár: `CSOMBODY.NETTO`, ha 0, akkor a listaár (`ELADAR`), a `G` (ingyenes) tételek és a `CSOMKDV` szétosztásával, a `CSOMELAD` logikája szerint. Beolvasáskor a `PackageLine` ára a mérvadó (+88), a Pegazus annak arányában bontja tételekre. | 2026-12-16 |
| +90 | **Figyelmeztetés beérkezett rendelésről.** Ha a `\TTXML\TTPEG\` mappában feldolgozatlan RN fájl van, a Pegazus a menüpontok közötti váltáskor (a MAIN főciklusában) figyelmeztető ablakot dob fel, csak azokon a gépeken, ahol a gépenkénti PROGRAM.ini-ben `TTFIGY=ON`. Újra akkor jelez, ha a fájlok száma nőtt, vagy ha az adott gépen 15 perce nem jelzett. Csak üzenet, a beolvasást a felhasználó indítja. | 2026-12-16 |
| +91 | **Engedménycikk negatív árral (XSD 1.6).** A Pegazus negatív árú „Engedmény” cikkei (CK000001-ben 129 db) a CK-ban és a KS-ben is kimennek; a CS-ben a csomag tétele lehet negatív egységárú (pl. 6 sör + 1 „Engedmény 1# Kőbányai” −888,19), és ezért a csomag nem marad ki. Indok (canup): a tételár nem olvasztható bele a többi tételbe, mert így beszerzési ár alá mehetne az egységár; a képviselő csomagnál eddig is két sort írt be (a sört és az engedményt), ott a negatív egységár nem hiba. Szabályok: a negatív listaárú cikk engedménycikk, önállóan nem rendelhető, a tablet cikklistájában és keresésében nem jelenik meg, csak csomag tételeként; a beszerzési ár, a csomag összege és az RN minden ára nem negatív; az engedménytételt a készletfigyelés (`packageAvailable`, `over_stock`) nem nézi. A bruttó kerekítése előjelszimmetrikus (bruttó(−x) = −bruttó(x), a 0,5 abszolút értékben felfelé, mint a FoxPro `ROUND()`); nem negatív árnál a +67 képlete változatlan. A Pegazus 1.6-os fájljait a szerver 1.6-os sémájával együtt kell élesíteni. | 2026-12-16 |
| +92 | **Kartonár nem jelenik meg.** A tablet sehol nem mutat kartonárat (pl. „1 # = 12 816 Ft”); az ár a cikk egységére szól, a kartonnak nincs külön ára és kedvezménye. A rendelés és az RN nem változik. Eldöntötte: canup (2026-12-20); a „Kartonár kijelzése” nyitott kérdés ezzel lezárva. | 2026-12-20 |

## Átvezetés (+91, engedménycikk)

| Hol | Mit | Állapot |
|---|---|---|
| XSD 1.6, minták, `xml-mintak.md` | új `SignedMoney` típus: `Product@netPrice`, CS `Item@netUnitPrice` negatív lehet; `schemaVersion` 1.6; minta: engedménycikk (CK, KS) és „Olaj karton engedménnyel” csomag (CS-02) | kész (2026-12-16) |
| `check.py` | a csomag tételeinek összege nem negatív | kész (2026-12-16) |
| `schema.sql` 2.4 | `price_net_f`, `package_items.unit_net_f`, `order_package_items.unit_net_f` negatív lehet; cikksor nem állhat engedménycikkre (`list_net_unit_f >= 0`); előjelszimmetrikus bruttó a `products`, `package_prices`, `order_package_items` képletében; `over_stock` megjegyzés | kész (2026-12-16) |
| `tablet-db.js` 1.6 | `isDiscountProduct`, `listableProducts`, `newProductLine` elutasítja, `packageAvailable` kihagyja, `grossPrice` szimmetrikus, `filler` negatívval | kész (2026-12-16) |
| Pegazus (FoxPro) | `TTCKFLT`: az `ELADAR>=0` feltétel ki; `TT2CS`: csak a negatív összegű csomag marad ki; `TTXOPEN`: `schemaVersion="1.6"` | kész (2026-12-16), FoxPro alatt még nem futott |
| Szerver (import, export) | CS-import: negatív összegű csomag elutasítása; `over_stock` számításából az engedménytétel ki | a szerverkód megírásakor |
| Prototípus | engedménycikk („Engedmény sörös csomaghoz”, −300 Ft) a cikklistában és a keresésben nem látszik; új csomag „Sörös csomag engedménnyel” (CS-07: 6 sör + 1 engedmény, 1794 Ft); a készletnél az engedménytétel nem számít; szimmetrikus bruttó; `S.v` 8 → 9 | kész (v1.4, 2026-12-16) |
| Specifikáció | 4. fejezet (XSD 1.6), árazás és csomag fejezetek: engedménycikk | Claude-doksi, nincs a repóban – átvezetendő |

## Átvezetés (+84, karton)

| Hol | Mit | Állapot |
|---|---|---|
| XSD 1.5, `minta/CK000001.XML`, `xml-mintak.md`, `check.py` | `Product@unitsPerCarton` (opcionális, ≥ 2); a `check.py` nem változott (a ≥ 2-t az XSD ellenőrzi) | kész (2026-12-16) |
| Pegazus fejlesztője | egyeztetés: kartonméret a CK fájlban (XSD 1.5, az 1.4-gyel együtt; visszafelé kompatibilis, csak egy új opcionális attribútum) | kész: elfogadva (2026-12-16, +86) |
| Pegazus oldal (FoxPro) | CK kiírása kartonmérettel (`CIKKTRZS.KARTON`, +87), FH tabletszámmal (+80/+81), RN beolvasása | folyamatban: adatforrások rögzítve (+87…+89) |
| `schema.sql` 2.3 | `products.units_per_carton`; tételsor: `order_unit`, `units_per_carton` (pillanatkép), `cartons` (generált) | kész (2026-12-16) |
| `tablet-db.js` 1.5 | tételsor egysége, átváltás, oszthatóság, kijelzés, CK-import utáni igazítás | kész (2026-12-16) |
| Prototípus | cikklista „+ karton” és „24 db/#”, kosársor `db \| karton` kapcsoló, „2 # (48 db)”, készlet „5 # + 10 cs” | kész (v1.3, 2026-12-16) |
| Specifikáció, felhasználói áttekintő | specifikáció 4., 5., 7., 9., 10., 12. fejezet: CK kartonméret, XSD 1.5 minta, rendelés kartonra és kijelzése, kartonméret változása, árazás, `over_stock` és nagy mennyiség a cikk egységében, XSD elfogadva (+86), kartonár nincs (+92; a 12. fejezeti nyitott kérdés helyett a 7. fejezetben); áttekintő: rendelés lépései, készlet, árak, iroda (kartonméret) | kész javaslatként, elfogadásra vár (specifikáció rev 147, áttekintő rev 30; +92: 2026-12-20) |

## Megvalósítás (2026-12-16, karakterkódolás)

- A Pegazus adataiban a nagy Á helyenként régi (CWI) kóddal, `chr(143)`-ként áll, ami CP852-ben „Ć” (VV000003: 35, CK000002: 27 előfordulás, pl. „Ćrpád”, „Ćllateledel”). A `TTXA` kiírás előtt `chr(181)`-re (CP852 Á) cseréli; a Pegazus adatai nem változnak. Más CWI-s betű az első éles fájlokban nem fordult elő.

## Megvalósítás (2026-12-16, Pegazus 2. kör, +87, +89)

- `pegazus/`: `TT2KS`, `TT2VV`, `TT2CS`, `TT2FH`, `TT2ALL`, közös cikkszűrő `TTCKFLT` (a `TT2CK` is ezt használja). TABLET.DBF új mezői: `ARJOG` C1 (N/L/F), `MAXKDV` N6,2, `AKTIV` N1 (a `DbfEll` veszi fel `MezoBe`-vel; új mezőnél 0 = letiltva). DEVIL: `Cron(8)` → `TT2ALL` óránként. Csomag: ha valamelyik cikke nem megy ki a CK-ban, az egész csomag kimarad (canup, 2026-12-16). Negatív készlet 0-ként megy. FoxPro alatt még nem futott.

## Megvalósítás (2026-12-16, Pegazus 1. kör, +87)

- `pegazus/`: közös XML-író (`TTXOPEN`, `TTXSOR`, `TTXA`, `TTXN`, `TTXCLOSE`, `TTXMSG`) és `TT2CK` (CK cikktörzs); `modositott/G_INI.PRG` (`TTXMLDIR`), `modositott/MAKEDBF.PRG` (`TTSORSZ.DBF`). A sorszám rekordzárral, csak sikeres átnevezés után nő (nincs lyuk). A kimenet formáját Python-szimulációval ellenőriztük (xmllint + check.py); FoxPro alatt még nem futott.

## Megvalósítás (2026-12-16, +84, +85)

- Prototípus v1.3 (`S.v` 7 → 8) – mintaadatban a cikkek kb. 45%-ának van kartonja (6–24, bármely egységnél; étolaj 15, tej 12, cukor 10, zsugoros ásványvíz 8, tea nincs); cikklista: „12 db/#”, készlet „23 # + 4 db”, „+ karton” gomb; kosársor: `db | karton` kapcsoló (db → karton csak osztható mennyiségnél, különben üzenet), „5 # = 60 db”, léptetés és beírás kartonban; a `qtyWarn` és a „készlet felett” a cikk egységében; listákban „5 # (60 db) × …”, lezáráskor „ebből 5 #”; szinkronkor és lezárt rendelés módosításakor a piszkozat kartonos sorai igazodnak; demó: a „Pegazus-import” az étolaj kartonméretét 15 ↔ 12 között váltja. Böngészőben végigjátszva (Playwright, 19 lépés, 1280 és 600 px), oldalhiba nélkül.

- XSD 1.5 – `Product@unitsPerCarton` (`CartonSize`: 2–99999, opcionális, a `vatRate` után); `schemaVersion="1.5"` minden mintában; a CK-mintában az étolaj 15-ös, a tej 12-es kartonnal. Minden minta érvényes (xmllint + check.py), az 1-es kartonméretet az XSD elutasítja.
- `schema.sql` 2.3 – `products.units_per_carton`; `order_lines.order_unit` (`unit` / `carton`), `units_per_carton` (csak kartonos sornál), `cartons` (generált); CHECK: karton csak cikksornál, egész kartonnal; a sorösszeg és az `order_totals` nem változik; tesztelve: 97 próba.
- `tablet-db.js` 1.5 – `cartonSize`, `isCartonLine`, `canBeCartons`, `newProductLine`, `addToLine`, `lineCount`, `stepLine`, `setLineCount`, `setLineUnit`, `formatLineQty`, `formatStock`, `reconcileCartons`; a `replaceDataset` a cikktörzs cseréje után igazítja a piszkozatokat és visszaadja a változásokat; Dexie-verzióváltás nem kellett; tesztelve: 60 próba.

## Megvalósítás (2026-12-16, +80, +81)

- XSD 1.4 – FH `User@tabletNo` (`TabletNo` típus: 01–99), `username`, `name`, `pin` ki; RN `salesRep`, `salesRepName` ki; `OrderNo` első két jegye nem lehet `00`; `schemaVersion="1.4"` minden mintában; `check.py` ellenőrzi a tabletszámot (FH és rendelésszám). Minden minta érvényes (xmllint + check.py).
- `schema.sql` 2.2 – `users` helyett `tablets` (kulcs: `tablet_no`), eszközkötés (`device_id`, `device_bound_at`, `device_rebound_at`), `device_rejects` (okok: `other_device`, `unknown_tablet`, `inactive`); `orders.submitted_by`, `reported_order_nos.reported_by` (tabletszám); riport: `report_tablets`, `report_device_rejects`; a szinkronkérés ellenőrzésének lépései (felülírás a konfigurációs fájl `rebind` értékével) a séma megjegyzésében; tesztelve: 84 próba.
- `tablet-db.js` 1.4 – Dexie 4-es verzió (az `auth` store megszűnik, a `userId` mezők törlődnek, piszkozat és lezárt rendelés megmarad); `setLocalPin` / `checkLocalPin` / `hasLocalPin`; `getDeviceId`, `syncIdentity`; `setRights` / `getRights`; `setSyncRejected` / `getSyncRejected` / `clearSyncRejected`; `offlineLoginDays` ki; tesztelve: 37 próba (az 1.3 → 1.4 átalakítással együtt).

## Megvalósítás (2026-12-16)

- `schema.sql` 2.1 – jelentett számok (`reported_order_nos`, megőrizve), `tablet_day_max_seq`, `report_order_no_gaps` két csoporttal (`gap_group`, `reported_by`, `last_reported_at`); tesztelve: 60 próba.
- `tablet-db.js` 1.3 – `pendingReport`: `tabletNo`, `orderNos`.

## Megvalósítás (2026-12-15)

- `claude/schema.sql` 2.0 – SQLite, a fenti döntésekkel; a tételsorok egy táblában (`order_lines`), az RN-fájl soraival egyezően, a csomag tartalma pillanatképként (`order_package_items`); riportnézetek; tesztelve: `claude/teszt/test_schema.py` (45 próba).
- `claude/tablet-db.js` 1.2 – fillér, PIN, tabletszám és rendelésszám, `writerNote`, jelentés; tesztelve: `claude/teszt/test_tablet_db.mjs`.
- XSD 1.3, minták, `check.py` (rendelésszám napjának ellenőrzése).
- Prototípus v1.1 (`prototipus/index.html`, artifact 8f764237-…) – +66…+78: PIN-es belépés, tabletszám-képernyő és Beállítások rendszergazda-PIN-nel, rendelésszám az első lezáráskor, „Újraküldés”, állapotok (Beérkezett / Átadva / Exporthiba, 5 perces újrapróbálás), fillér alapú árszámítás (a tablet-db.js képleteivel), riportban hiányzó számok két csoportban és „PIN-re vár”; demósáv: „FH: új PIN”, „Exporthiba be/ki”, „Újratelepítés”. Böngészőben végigjátszva, oldalhiba nélkül.

## Átvezetés (+66…+78)

| Hol | Mit | Állapot |
|---|---|---|
| Specifikáció | 2–7., 9–12. fejezet: SQLite, PIN, tabletszám, XSD 1.3, rendelésszám, újraküldés, fillér, állapotok, riport, beállítások (exportújrapróbálás 5 perc), 12. fejezet rendezve | kész (rev 85) |
| Specifikáció | +77, +79 (jelentett számok, megőrzés, két csoport a riportban; egy tablet – egy képviselő), +78 (Beállítások rendszergazda-PIN-nel); 12. fejezet: takarítás nyitott kérdés | kész (rev 90, 2026-12-16) |
| Specifikáció ábrái | 9. fejezet állapotábra: „Beérkezés” → „Beérkezett”, „Exportálva” → „Átadva”, újraküldés nyíl; 2. fejezet ábra: „6 komponens” → egy alkalmazáskonténer + SQLite | kész javaslatként, elfogadásra vár (specifikáció rev 125, 2026-12-20) |
| Felhasználói áttekintő | belépés PIN-nel, rendelésszám, újraküldés, állapotnevek, iroda: PIN, hiányzó számok | kész (rev 20) |
| Prototípus | PIN-es belépés, tabletszám-képernyő, Beállítások, rendelésszám a lezáráskor, „Újraküldés” gomb, fillér alapú árszámítás, riportban hiányzó számok és „PIN-re vár”; `S.v` 5 → 6 | kész (v1.1, 2026-12-15) |
| `tablet-db.js` / `schema.sql` | +77, +79: `pendingReport` a számokat és a tabletszámot is adja; `reported_order_nos` tábla, `tablet_day_max_seq` nézet, `report_order_no_gaps` két csoporttal; a feldolgozás lépései a séma megjegyzésében | kész (1.3 / 2.1, 2026-12-16) |
| Prototípus | riport: a hiányzó számok tartománya a legnagyobb jelentett számig (+79) | kész (v1.2, 2026-12-16) |
| Szerver (szinkron végpont) | a jelentés feldolgozása a `schema.sql` megjegyzése szerint | a szerverkód írásakor |
| Szerver (rendelés fogadása, +84) | a sor `orderUnit` / `unitsPerCarton` mezője → `order_unit` / `units_per_carton`; az RN-be csak a `quantity` | a szerverkód írásakor |

## Átvezetés (+80, +81)

| Hol | Mit | Állapot |
|---|---|---|
| Repó | `docs/dontesnaplo.md` frissítése ebből a fájlból (+60, +71, +76, +80, +81) | kész (2026-12-16) |
| XSD 1.4, `minta/FH000001.XML`, `minta/RN000001.XML`, `xml-mintak.md`, `check.py` | FH: `username`, `name`, `pin` ki, `tabletNo` be (`[0-9]{2}`, `00` tiltva); RN: `salesRep`, `salesRepName` ki | kész (2026-12-16) |
| Pegazus fejlesztője | egyeztetés: XSD 1.4 (FH kulcsa a `tabletNo`, név és PIN nélkül; RN-ben nincs képviselő) | kész: elfogadva (2026-12-16, +86) |
| `schema.sql` 2.2 | `tablets` (kulcs a tabletszám); `username`, `display_name`, `pin`, `token_version`, `last_tablet_no` ki; eszközkötés és elutasított eszközök; „PIN-re vár” ki; ütköző eszköz a riportban; tesztek | kész (2026-12-16) |
| `tablet-db.js` 1.4 | helyi PIN beállítása (rendszergazda) és ellenőrzése, `offlineUntil` ki, eszközazonosító (meta), belépés csak PIN-nel, `userId` ki, árjog és elutasítás a meta-ban; tesztek | kész (2026-12-16) |
| Szerver konfigurációs fájl | eszközkötés felülírása (`rebind`: `tabletNo` → eszközazonosító) | a szerverkód írásakor |
| Specifikáció | 2–6., 10–12. fejezet: belépés, FH, Beállítások (PIN beállítása), letiltás és teljes zár (+82), első indítás (+83), azonos tabletszám, eszközkötés felülírása, elutasított eszközök a riportban, XSD 1.4 minta | kész (rev 104, 2026-12-16) |
| Felhasználói áttekintő | belépés csak PIN-nel, PIN a rendszergazdától, név helyett tabletszám, letiltás, újratelepítés, iroda: „PIN-re vár” ki | kész (rev 24, 2026-12-16) |
| Prototípus | belépés csak PIN-nel, PIN beállítása a Beállításokban, első indítás tabletszám + PIN (+83), név helyett tabletszám, zárképernyő (+82), „PIN-re vár” és „FH: új PIN” ki; demó: „FH: 01 letiltása”, „Másik tablet 01-es számmal”, „Konfig: rebind”, újratelepítés → elutasítás; riport: Tabletek, Elutasított eszközök; `S.v` 6 → 7 | kész (v1.2, 2026-12-16) |

## Nyitott kérdések

| Téma | Kérdés | Állapot |
|---|---|---|
| Szinkron helye | Csak a telephelyi WiFi-n (megszokás, ellenőrzés), vagy távolról is (Tailscale)? Csak telephelyen: HTTPS saját domainnel + Let's Encrypt (DNS-alapú igénylés, nyitott port nélkül), napi alapú lámpák (zöld: ma, sárga: tegnap, piros: régebben); a távoli elérés később bekapcsolható. Feltétel: a webcím később nem változhat, mert a tablet a helyi adatokat (el nem küldött rendelések) a címhez kötve tárolja; a távoli elérés ezért a saját domainen, Tailscale-útvonallal jöjjön. Kérdések a megrendelőnek: naponta visszajárnak-e a képviselők, mennyi késés fér bele; szabály vagy megszokás az ellenőrzés; elfogadható-e, hogy elveszett tablettel a napi rendelések elvesznek. Érinti: D-0XX+47, specifikáció 6. és 11. fejezet, státuszriport színei, prototípus küszöbei, tablet-db.js `syncLevel`; a +80 óta a szerver felé történő hitelesítést is (PIN nélkül a hálózati hozzáférés véd). | 2026-12-16: a megrendelő szerint **kell VPN-es távoli elérés** (a `syncLevel` idő alapú marad) – nyitott még: a végleges webcím (saját domain vagy Tailscale-név) |
| STATUSZ.TXT | Kódolása: CP852 (FoxPro) vagy UTF-8 (Jegyzettömb)? | nyitott |
| Jelentett számok takarítása | Maradjanak örökre, vagy N nap után törlődjenek (N a konfigurációs fájlban)? Évente legfeljebb néhány ezer sor. | nyitott, egyelőre nincs takarítás |
| Státuszriport címe | A NAS neve és portja a belső hálózaton. | nyitott |
