# Pegazus oldal (FoxPro 2.6 for DOS)

Az XML-adatcsere Pegazus oldali programjai. Kódlap CP852, sorvég CRLF (a `.gitattributes` védi).
Minden fájl a Pegazus programmappájába kerül, a meglévő PRG-k mellé.

## Közös XML-író (1. kör)

| Fájl | Feladat |
|---|---|
| `TTXOPEN.PRG` | sorszám a `TTSORSZ.DBF`-ből (rekordzárral a lezárásig), `.TMP` létrehozása, XML-deklaráció és fejléc (`site`: SzlaBef D = DEB, M = MSZ) |
| `TTXSOR.PRG` | egy sor kiírása CRLF-fel, 1000 bájtos korlát |
| `TTXA.PRG` | attribútum: szóközvágás, vezérlőkarakterek törlése, az öt helyettesítés; elhagyható attribútum üresen kimarad |
| `TTXN.PRG` | szám tizedesponttal (`SET POINT TO ','` mellett is) |
| `TTXCLOSE.PRG` | lezárás, átnevezés `.XML`-re, a sorszám rögzítése csak sikeres átnevezés után |
| `TTXMSG.PRG` | hibaüzenet: DEVIL alatt a naplóba, egyébként ablakban |
| `TTCKFLT.PRG` | közös cikkszűrő (CK, KS, CS): TIPUS=1, név nem „-”, van kód, ár ≥ 0 |
| `TT2CK.PRG` | CK cikktörzs (`DO TT2CK`) |
| `TT2KS.PRG` | KS készlet, `int(max(0,KESZLET))` |
| `TT2VV.PRG` | VV vevők, cím a `cim()`-mel |
| `TT2CS.PRG` | CS csomagok: ma érvényesek, tételár a CSOMELAD logikájával vevő nélkül (+89) |
| `TT2FH.PRG` | FH tabletek a TABLET.DBF-ből (ARJOG, MAXKDV, AKTIV) |
| `TT2ALL.PRG` | mind az öt; a DEVIL óránként hívja (`Cron(8)`) |

## Módosított Pegazus-fájlok (`modositott/`, alap: PRG1_44v)

- `G_INI.PRG`: `m.TtXmlDir` (global.ini: `TTXMLDIR=`), pl. `TTXMLDIR=N:\TTXML\`; a fájlok a `PEGTT\` almappába kerülnek.
- `MAKEDBF.PRG`: `TTSORSZ.DBF` (TIPUS C2, UTOLSO N6); új telepítésnél a `TABLET.DBF` már az új mezőkkel jön létre.
- `DBFELL.PRG`: `MezoBe` a TABLET.DBF három új mezőjére (ARJOG C1, MAXKDV N6,2, AKTIV N1).
- `TABLCONF.PRG`: a „Tablet config” BROWSE-ban az új mezők (J, Max%, A).
- `DEVIL.PRG`: a Dreher-jelentések után `if Cron(8)` → `do TT2ALL`.

## Telepítés sorrendje

1. `G_INI.PRG` és `MAKEDBF.PRG` cseréje, az új `TT*.PRG` fájlok bemásolása.
2. **Csak ezután** a `TTXMLDIR=` sor a global.ini-be (a régi G_INI minden gépen „Nem értelmezhető INI paraméter” üzenetet adna).
3. `DO MAKEDBF` (létrehozza a `TTSORSZ.DBF`-et).
4. `DO TT2CK`, majd a kész `CKnnnnnn.XML` ellenőrzése: `xmllint` + `xml/check.py`.

## 2. kör telepítése

1. A `TT*.PRG` fájlok és a `modositott/` fájlok bemásolása.
2. A Pegazus indításakor a `DbfEll` felveszi a TABLET.DBF új mezőit (ha kérdez: „Rendben, most lehet”).
3. „Tablet config”: minden használt tabletnél **AKTIV = 1** és az árjog beállítása. Új mezőnél az AKTIV 0, vagyis a tablet letiltott, amíg nincs beállítva.
4. Cron: a `y:\cron\D\cron` és `y:\cron\M\cron` táblába a 8-as ID felvétele (minden DEVIL-futáskor mehet).
5. Menü (MAIN.MNX, Menu Builder): Kommunikáció / Tablet alá „Törzsek átadása (XML)” → `do TT2ALL`.
