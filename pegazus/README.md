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
| `TT2CK.PRG` | CK cikktörzs (`DO TT2CK`) |

## Módosított Pegazus-fájlok (`modositott/`, alap: PRG1_44v)

- `G_INI.PRG`: `m.TtXmlDir` (global.ini: `TTXMLDIR=`), pl. `TTXMLDIR=N:\TTXML\`; a fájlok a `PEGTT\` almappába kerülnek.
- `MAKEDBF.PRG`: `TTSORSZ.DBF` (TIPUS C2, UTOLSO N6).

## Telepítés sorrendje

1. `G_INI.PRG` és `MAKEDBF.PRG` cseréje, az új `TT*.PRG` fájlok bemásolása.
2. **Csak ezután** a `TTXMLDIR=` sor a global.ini-be (a régi G_INI minden gépen „Nem értelmezhető INI paraméter” üzenetet adna).
3. `DO MAKEDBF` (létrehozza a `TTSORSZ.DBF`-et).
4. `DO TT2CK`, majd a kész `CKnnnnnn.XML` ellenőrzése: `xmllint` + `xml/check.py`.
