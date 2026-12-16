*-----------------------------------------------------------------------
* TTKIVON.PRG - Pegazus tablak kivonata a TT tablet adatcserehez
* FoxPro 2.6 for DOS. Kodlap CP852, sorveg CRLF.
*
* Hivas:
*   DO TTKIVON WITH "C:\KIVONAT\"              && csak szerkezet, minden tabla
*   DO TTKIVON WITH "C:\KIVONAT\", 5, "CIKK,VEVO"  && + 5 mintarekord a ketto tablabol
*
* Parameterek:
*   m.cCel    celmappa (letezo, irhato; nem lehet a DbfPath)
*   m.nMinta  mintarekord tablankent (0 vagy elhagyva = csak szerkezet)
*   m.cLista  tablanevek vesszovel, kiterjesztes nelkul (elhagyva = mind)
*
* A DbfPath memoriavaltozobol dolgozik. A tablakat SHARED NOUPDATE
* modon nyitja (ha mar nyitva vannak: AGAIN), nem modosit es nem zar le
* semmit, amit nem o nyitott. Kimenet: KIVONAT.TXT a celmappaban
* (tabla, rekordszam, kodlap, mezok, indexek), mintanal tabla.DBF
* (+ .FPT) azonos neven.
*-----------------------------------------------------------------------
PARAMETERS cCel, nMinta, cLista

PRIVATE cPath, nDbf, nIdx, nH, i, j, nFld, cFile
PRIVATE cAls, cSor, lHiba, nHibaSz, cHibaUz, cOnErr
PRIVATE cSafety, cTalk, nOldSel, cKey
DIMENSION aDbf(1), aIdx(1), aFld(1)

*-- parameterek
IF PARAMETERS() < 1 .OR. TYPE("m.cCel") <> "C" .OR. EMPTY(m.cCel)
   WAIT WINDOW "Hivas: DO TTKIVON WITH celmappa [, mintaszam [, tablalista]]"
   RETURN
ENDIF
IF TYPE("m.nMinta") <> "N"
   m.nMinta = 0
ENDIF
IF TYPE("m.cLista") <> "C"
   m.cLista = ""
ENDIF
m.cLista = "," + UPPER(STRTRAN(m.cLista, " ", "")) + ","

IF TYPE("DbfPath") <> "C" .OR. EMPTY(DbfPath)
   WAIT WINDOW "A DbfPath valtozo nincs beallitva."
   RETURN
ENDIF
m.cPath = UPPER(ALLTRIM(DbfPath))
IF RIGHT(m.cPath, 1) <> "\"
   m.cPath = m.cPath + "\"
ENDIF
m.cCel = UPPER(ALLTRIM(m.cCel))
IF RIGHT(m.cCel, 1) <> "\"
   m.cCel = m.cCel + "\"
ENDIF
IF m.cCel == m.cPath
   WAIT WINDOW "A celmappa nem lehet azonos a DbfPath mappaval."
   RETURN
ENDIF

*-- kornyezet mentese
m.nOldSel = SELECT()
m.cOnErr  = ON("ERROR")
m.cSafety = SET("SAFETY")
m.cTalk   = SET("TALK")
SET SAFETY OFF
SET TALK OFF

m.nH = FCREATE(m.cCel + "KIVONAT.TXT")
IF m.nH < 0
   WAIT WINDOW "Nem hozhato letre: " + m.cCel + "KIVONAT.TXT"
   SET SAFETY &cSafety
   SET TALK &cTalk
   RETURN
ENDIF

IF USED("TTKX")
   USE IN TTKX
ENDIF
m.lHiba   = .F.
m.nHibaSz = 0
m.cHibaUz = ""
ON ERROR DO KivHiba WITH ERROR(), MESSAGE()

=FPUTS(m.nH, "TTKIVON kivonat  " + DTOC(DATE()) + " " + TIME())
=FPUTS(m.nH, "Verzio: " + VERSION())
=FPUTS(m.nH, "DbfPath: " + m.cPath)
=FPUTS(m.nH, "CPCURRENT: " + ALLTRIM(STR(CPCURRENT())) ;
   + "  SET POINT: " + SET("POINT") + "  SET DELETED: " + SET("DELETED") ;
   + "  SET EXACT: " + SET("EXACT"))
=FPUTS(m.nH, "")

*-- kulon indexfajlok a mappaban (a strukturalis CDX-en kivul ezek nem nyilnak meg)
=FPUTS(m.nH, "Indexfajlok a mappaban (IDX, NDX, CDX):")
FOR m.j = 1 TO 3
   m.cKey = SUBSTR("IDXNDXCDX", (m.j - 1) * 3 + 1, 3)
   m.nIdx = ADIR(aIdx, m.cPath + "*." + m.cKey)
   FOR m.i = 1 TO m.nIdx
      =FPUTS(m.nH, "  " + aIdx(m.i, 1))
   ENDFOR
ENDFOR
=FPUTS(m.nH, "")

*-- tablak
m.nDbf = ADIR(aDbf, m.cPath + "*.DBF")
IF m.nDbf > 1
   =ASORT(aDbf)
ENDIF
FOR m.i = 1 TO m.nDbf
   m.cFile = UPPER(aDbf(m.i, 1))
   m.cAls  = LEFT(m.cFile, AT(".", m.cFile) - 1)
   IF .NOT. m.cLista == ",," .AND. AT("," + m.cAls + ",", m.cLista) = 0
      LOOP
   ENDIF
   WAIT WINDOW "Kivonat: " + m.cFile NOWAIT

   =FPUTS(m.nH, "=== " + m.cFile + "  (" + ALLTRIM(STR(aDbf(m.i, 2))) ;
      + " bajt, " + DTOC(aDbf(m.i, 3)) + ")")

   *-- megnyitas csak olvasasra; ha a fajl mar nyitva van, AGAIN
   m.lHiba = .F.
   USE (m.cPath + m.cFile) IN 0 ALIAS TTKX SHARED NOUPDATE
   IF m.lHiba .AND. m.nHibaSz = 3
      m.lHiba = .F.
      USE (m.cPath + m.cFile) AGAIN IN 0 ALIAS TTKX NOUPDATE
   ENDIF
   IF m.lHiba .OR. .NOT. USED("TTKX")
      =FPUTS(m.nH, "  NEM NYITHATO: " + ALLTRIM(STR(m.nHibaSz)) + " " + m.cHibaUz)
      =FPUTS(m.nH, "")
      IF USED("TTKX")
         USE IN TTKX
      ENDIF
      LOOP
   ENDIF
   SELECT TTKX

   =FPUTS(m.nH, "  Rekord: " + ALLTRIM(STR(RECCOUNT())) ;
      + "  Kodlap: " + ALLTRIM(STR(CPDBF())))

   m.nFld = AFIELDS(aFld)
   FOR m.j = 1 TO m.nFld
      m.cSor = "  " + PADR(aFld(m.j, 1), 11) + aFld(m.j, 2) ;
         + STR(aFld(m.j, 3), 5)
      IF aFld(m.j, 4) > 0
         m.cSor = m.cSor + "," + ALLTRIM(STR(aFld(m.j, 4)))
      ENDIF
      =FPUTS(m.nH, m.cSor)
   ENDFOR

   m.j = 1
   DO WHILE .NOT. EMPTY(TAG(m.j))
      =FPUTS(m.nH, "  Index " + PADR(TAG(m.j), 11) + KEY(m.j))
      m.j = m.j + 1
   ENDDO

   *-- mintarekordok (lista nelkul MINDEN tablabol!)
   IF m.nMinta > 0
      SET ORDER TO 0
      GO TOP
      m.lHiba = .F.
      COPY NEXT m.nMinta TO (m.cCel + m.cFile)
      IF m.lHiba
         =FPUTS(m.nH, "  MINTA HIBA: " + ALLTRIM(STR(m.nHibaSz)) + " " + m.cHibaUz)
      ELSE
         =FPUTS(m.nH, "  Minta: " + ALLTRIM(STR(m.nMinta)) + " rekord -> " ;
            + m.cCel + m.cFile)
      ENDIF
   ENDIF

   USE IN TTKX
   =FPUTS(m.nH, "")
ENDFOR

=FPUTS(m.nH, "Vege.")
=FCLOSE(m.nH)
WAIT CLEAR

*-- kornyezet visszaallitasa
IF EMPTY(m.cOnErr)
   ON ERROR
ELSE
   ON ERROR &cOnErr
ENDIF
SET SAFETY &cSafety
SET TALK &cTalk
SELECT (m.nOldSel)
WAIT WINDOW "Kesz: " + m.cCel + "KIVONAT.TXT" TIMEOUT 5
RETURN

*-----------------------------------------------------------------------
* Hibakezelo: nem all le, csak feljegyzi a hibat; a program a hibas
* sor utan folytatodik (ON ERROR), a hivo a m.lHiba-t vizsgalja.
*-----------------------------------------------------------------------
PROCEDURE KivHiba
PARAMETERS nSz, cUz
m.lHiba   = .T.
m.nHibaSz = m.nSz
m.cHibaUz = m.cUz
RETURN
