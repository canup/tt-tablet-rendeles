


m.file=DbfPath+"DrhPiac.dbf"
if !file(m.file)
	crea dbf (m.file);
			 (NAGYKER   C(40),;
			  REGIO     C(40),;
			  DREHER_HL N(12,4),;
			  TOTAL_HL  N(12,4),;
			  IDOSZAK   C(6))
	index on IDOSZAK tag IDOSZAK addi
	close data	
endif

m.file=DbfPath+"DrhKisz.dbf"
if !file(m.file)
	crea dbf (m.file);
			 (NAGYKER    C(40),;
			  REGIO      C(40),;
			  KISZKOD    C(1),;
			  KISZERELES C(20),;
			  HL         N(12,4),;
			  IDOSZAK    C(6))
	index on IDOSZAK         tag IDOSZAK addi
	index on IDOSZAK+KISZKOD tag KULCS   addi
	close data	
endif

sele 0
m.file=DbfPath+"DrhZar.dbf"
if !file(m.file)
	crea dbf (m.file);
		   (PROGRAM   C(10),;
		    DATUM1    D,;
		    DATUM2    D,;
		    INFO      C(60),;
			CREATEDAT C(19))
	close data
endif

sele 0
m.file=DbfPath+"Cron.dbf"
if !file(m.file)
	crea dbf (m.file);
		   (ID       N(3,0),;
			TIMING   N(4,0),;
			RANSYS2  N(6,0),;
			RANDATE  D,;
			DAYS     C(7),;
			NOTE     C(40),;
			PROGNAME C(20))

	index on ID tag ID addi
	for cikl=1 to 999
		insert into cron (ID,DAYS) values (cikl,"YYYYYYY")
	endfor
	close data
endif	

m.file=DbfPath+'DrhCust.dbf'
* Dreher vev‹k  rsor szerinti besorol sai
if !file(m.file)
	crea dbf (m.file);
			 (VEVOKOD   C(5),;
			  ARSOR     N(1,0),;
			  DATE_FROM D,;
			  DATE_TO   D)
	index on VEVOKOD tag VEVOKOD addi
	close data
endif


m.file=DbfPath+'DrhXck.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (D_CKKOD  C(8),;
			  L_CKKOD  C(8),;
			  STATUS   C(1))
	index on D_CKKOD tag D_CKKOD addi
	index on L_CKKOD tag L_CKKOD addi
	close data
endif

m.file=DbfPath+"Freq.dbf"
if !file(m.file)
	crea dbf (m.file);
			 (TIPUS      C(1),;
			  FREQ       N(6),;
			  MEGJ       C(20),;
			  LAST_SYS2   N(6),;
			  LAST_DATE  D,;
			  FORCE      L)

	for cikl=65 to 90
		insert into freq (TIPUS,FREQ) values (chr(cikl),-999)
	endfor
	
	for cikl=0 to 9
		insert into freq (TIPUS,FREQ) values (str(cikl,1,0),-999)
	endfor
endif

m.file=DbfPath+'DrhP22.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (ID         N(8),;
			  IDOSZAK    C(6),;
			  VEVOKOD    C(5),;
			  DRHVEVOKOD C(10),;
			  CSOMAGKOD  C(7),;
			  CSOMAGNEV  C(40),;
			  SKU        C(10),;
			  CKNEV      C(40),;
			  MENNY      N(10,0),;
			  VEVONEV    C(40),;
			  BOLTNEV    C(40),;
			  BOLTCIM    C(60),;
			  ADOSZAM    C(20),;
			  SZLASZAM   C(12),;
			  KISZDAT    D,;
			  SUMNETTO   N(12,2))
	index on ID      tag ID      addi
	index on VEVOKOD tag VEVOKOD addi
	index on IDOSZAK tag IDOSZAK addi
	close data		  
endif
			  


m.file=DbfPath+'DrhUniq.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (ID        N(8),;
			  TELEPHELY C(5),;
			  CKKOD     C(8),;
			  SAP       C(8),;
			  NEV       C(40),;
			  DRHKOD    C(7),;
			  AKCMENNY  N(4,0),;
			  KARTON    N(4,0),;
			  BRAR      N(12,2),;
			  BRAKCAR   N(12,2),;
			  BRKEDV    N(12,2),;
			  VALIDFROM D,;
			  VALIDTO   D,;
			  STATUS    C(1))
	index on ID tag ID addi
	close data
endif	  

m.file=DbfPath+'PackHead.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (ID         N(8,0),;
			  KOD        C(7),;
			  NEV        C(40),;
			  AKCKART    N(4,0),;
			  CSOMAGKEDV N(12,2),;
			  VALIDFROM  D,;
			  VALIDTO    D,;
			  STATUS     C(1))
	index on ID tag ID addi
	close data
endif	  

m.file=DbfPath+'PackRow.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (ID        N(8,0),;
			  CKKOD     C(8),;
			  DRHKOD    C(7),;
			  SAP       C(8),;
			  NEV       C(40),;
			  BRAR      N(12,2),;
			  BRAKCAR   N(12,2),;
			  BRKEDV    N(12,2),;
			  KARTON    N(4,0),;
			  MINDB     N(4,0),;
			  STATUS    C(1))
	index on ID tag ID addi
	index on str(ID,8,0)+SAP tag KULCS addi
	close data
endif	  


sele 0
crea dbf (Sajat+"CkTmp");
		 (CKKOD     C(8),;
		  DRHKOD    C(10),;
		  SAP       C(8),;
		  DARAB     N(4,0),;
		  CSOMAGNEV C(40),;
		  CIKKNEV   C(40),;
		  KEDVEZM   N(8,0),;
		  LITER     N(6,2),;
		  DATUM1    D,;
		  DATUM2    D)
use (Sajat+"CkTmp") alias Tmp excl
index on DARAB tag DARAB addi desce
set order to 

m.file=DbfPath+'DrhPack.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (CKKOD  C(8),;
			  DRHKOD    C(10),;
			  SAP       C(8),;
			  DARAB     N(4,0),;
			  CSOMAGNEV C(40),;
			  CIKKNEV   C(40),;
			  KEDVEZM   N(8,0),;
			  LITER     N(6,2),;
			  DATUM1    D,;
			  DATUM2    D)
	close data
endif

m.file=DbfPath+'DevStop.dbf'		
if !file(m.file)
	crea dbf (m.file);
			 (DEVIL   C(10),;
			  PARANCS C(10),;
			  DATUM   D,;
			  IDO     C(8),;
			  NEV     C(10),;
			  STATUS  C(5))
	appe blank
	repl NEV with "DEVIL"
	close data
endif

m.file=DbfPath+'Devil.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (DATUM   D,;
			  IDO     C(8),;
			  ACTION  C(20))
	close data
endif

m.file=DbfPath+'Nyitoklt.dbf'		&& Nap nyit¢k‚szletek
if !file(m.file)
	crea dbf (m.file);
			 (CKKOD     C(8),;
			  DATUM     D,;
			  KESZLET   N(12,3),;
			  TRANZIT   N(12,3),;
			  BESZAR    N(12,2),;
			  ELADAR    N(12,2),;
			  AFA       N(2,0),;
			  CREATEDAT C(19))
	index on CKKOD+dtos(DATUM) tag KULCS addi
	index on DATUM             tag DATUM addi
	index on CKKOD             tag CKKOD addi
endif


m.file=DbfPath+'ekaer.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SZLASZAM C(10),;
			 SZALLITO C(10),;
			 VEVOKOD C(5),;
			 CKKOD C(8),;
			 MENNY N(12,2),;
			 NETTO N(12,2),;
			 DATUM D)
	index on VEVOKOD  tag VEVOKOD  addi
	index on DATUM    tag DATUM    addi
	index on SZLASZAM tag SZLASZAM addi
	index on SZALLITO tag SZALLITO addi
	use
endif

*m.file=DbfPath+'DrhPack.dbf'
*if !file(m.file)
*	crea dbf (m.file);
*			 (ID         N(8,0),;
*			  CKKOD      C(8),;
*			  PACKETCODE C(7),;
*			  PACKETNAME C(50),;
*			  DARAB      N(6,0),;
*			  KISZERELES N(8,2),;
*			  VTER       N(6,0),;
*			  ERV_TOL    D,;
*			  ERV_IG     D)
*	index on ID    tag ID    addi
*	index on CKKOD tag CKKOD addi
*endif

m.file=DbfPath+'DrhCk.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (CKKOD   C(8),;
			  NEV     C(40),;
			  NAGYKER C(10),;
			  SKU     C(10))
	index on CKKOD  tag CKKOD addi
	index on sys(15,magyar,NEV) tag NEVSOR addi
endif

m.file=DbfPath+'DrhVe.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (VEVOKOD C(5),;
			  NEV     C(40),;
			  DREHER  C(10))
	index on VEVOKOD tag VEVOKOD addi
	index on sys(15,magyar,NEV) tag NEVSOR addi
endif

m.file=DbfPath+'DrhKlt.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (CKKOD   C(8),;
			  KESZLET N(10,0),;
			  DATUM   D,;
			  STATUS  C(1))
	index on CKKOD  tag CKKOD addi
	index on DATUM  tag DATUM addi
	index on dtos(DATUM)+CKKOD tag EGYEDI addi
endif

m.file=DbfPath+'DrhLog.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (DATUM     D,;
			  STATUS    C(1),;
			  OWN_R     N(3,0),;
			  CREATEDAT C(19))
	index on DATUM  tag DATUM  addi
	index on STATUS tag STATUS addi
	index on dtos(DATUM)+STATUS tag EGYEDI addi
endif

m.file=DbfPath+'szlalock.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SZLASZAM C(10))
	appe blank
	use
endif

m.file=DbfPath+'ol_work.dbf'
if !file(m.file)
	crea dbf (m.file);
			(LASTTRANS C(19))
	appe blank
	repl LASTTRANS with DateTime()
	use
endif


m.file=DbfPath+'kltvalt.dbf'
if !file(m.file)
	crea dbf (m.file);
			(CKKOD C(8),;
			 TIPUS C(1),;
			 BIZONYLAT C(10),;
			 PARTNER C(5),;
			 DATUM D,;
			 IDO C(8),;
			 DOLGOZO N(3,0),;
			 MH N(3,0),;
			 KESZLET N(11,3),;
			 TRANZIT N(11,3))
	index on CKKOD tag CKKOD addi
	index on TIPUS tag TIPUS addi
	index on DATUM tag DATUM addi
	use
endif			 

m.file=DbfPath+'SzlevSz.dbf'
if !file(m.file)
	crea dbf (m.file);
			(USERNO N(3,0),;
			 SZALLITO C(10))
	for cikl=1 to 99
		appe blank
	endfor
	use
endif

*------------------------------------------------
* 			JASA / FASA l‚trehoz sa
*------------------------------------------------
m.JasaFile=DbfPath+'jasa'+left(dtos(date()),4)+'.dbf'
if !file(m.JasaFile)
	sele 0
	crea dbf (m.JasaFile);
			(SZALLITO C(10),;
			 SZLASZAM C(10),;
			 VEVOKOD C(5),;
			 DATUM D,;
			 TARTALOM M)
	index on VEVOKOD tag VEVOKOD addi
	index on SZLASZAM tag SZLASZAM addi
	index on SZALLITO tag SZALLITO addi
	use
endif
*------------------------------------------------

m.file=Sajat+'FtpFiles.dbf'
if !file(m.file)
	crea dbf (m.file);
			 (FILENAME C(12),;
			  LEN N(10,0),;
			  STATUS C(1))
	use
endif

m.file=DbfPath+'CsomHead.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SORSZAM N(6,0),;
			 ERV01 D,;
			 ERV02 D,;
			 NEV C(40),;
			 CSOMKDV N(8,0),;
			 STATUS C(1))
	index on SORSZAM tag SORSZAM addi
	index on ERV01 tag ERV01 addi
	index on ERV02 tag ERV02 addi
endif

m.file=DbfPath+'CsomBody.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SORSZAM N(6,0),;
			 CKKOD C(8),;
			 MENNY N(6,0),;
			 NETTO N(10,2),;
			 STATUS C(1))
	index on SORSZAM tag SORSZAM addi
endif

m.file=DbfPath+'CsomSum.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SORSZAM N(6,0),;
			 VEVOKOD C(5),;
			 MENNY N(4,0),;
			 DATUM D,;
			 OWN_R N(4,0))
endif

m.file=DbfPath+'Elorend.dbf'
if !file(m.file)
	crea dbf (m.file);
			(VEVOKOD  C(5),;
			 CKKOD    C(8),;
			 MENNY    N(6,0),;
			 NETTO    N(10,2),;
			 STATUS   C(1),;
			 SZALLITO C(10),;
			 DATUM    D,;
			 SZALLDAT D,;
			 MHELY    N(3,0),;
			 OWN_R    M(3,0),;
			 AZON     C(1),;
			 K1       N(1,0),;
			 K2       N(1,0),;
			 K3       N(1,0),;
			 K4       N(1,0),;
			 K5       N(1,0))

	index on VEVOKOD  tag VEVOKOD addi
	index on CKKOD    tag CKKOD addi
	index on SZALLITO tag SZALLITO addi
	use
endif


m.file=DbfPath+'tablet.dbf'
if !file(m.file)
	crea dbf (m.file);
			(NO     N(3,0),;
			 NEV    C(30),;
			 ID     C(20),;
			 STATUS C(1),;
			 ARJOG  C(1),;
			 MAXKDV N(6,2),;
			 AKTIV  N(1,0))
	for cikl=1 to 99
		appe blank
	 	repl NO with m.cikl
	endfor
	use
endif

m.file=DbfPath+'TblOrder.dbf'
if !file(m.file)
	crea dbf (m.file);
			(NO        C(3),;
			 ORDERNO   C(8),;
			 VEVOKOD   C(5),;
			 CKKOD     C(8),;
			 MENNY     N(12,2),;
			 NETTO     N(12,2),;
			 STATUS    C(1),;
			 DATUM     D,;
			 OWN_R     N(3,0),;
			 CREATEDAT C(19))
	index on NO+ORDERNO tag KULCS  addi
	index on STATUS     tag STATUS addi
	index on DATUM      tag DATUM  addi
	use
endif

* TT tablet XML: f jlsorsz mok t¡pusonk‚nt (TTXOPEN/TTXCLOSE, +87)
m.file=DbfPath+'TtSorsz.dbf'
if !file(m.file)
	crea dbf (m.file);
			(TIPUS  C(2),;
			 UTOLSO N(6,0))
	use
endif

m.file=DbfPath+'Unnep.dbf'
if !file(m.file)
	crea dbf (m.file);
			(DATUM D,;
			 TOROLT L)
	index on DATUM tag DATUM addi
	use
endif

m.file=DbfPath+'szlabef.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SZLABEF C(1))
endif
use (m.file)
if recc()=0
	appe blank
	=valasz('Örd be a sz mla-el‹tagot!')
	brow fields SZLABEF:H='?':P='!' color scheme 10
endif

m.file=DbfPath+'modos.dbf'
if !file(m.file)
	crea dbf (m.file);
			(SZALLITO C(10),;
			 CKKOD C(8),;
			 MENNY N(12,2),;
			 NETTO N(10,2),;
			 CKNETTO N(10,2),;
			 DATUM D,;
			 UINEV C(20))
	index on DATUM tag DATUM addi
	index on CKKOD tag CKKOD addi
	index on SZALLITO+CKKOD tag KULCS addi
	use
endif

m.file=DbfPath+'JovKorl.dbf'
* J”ved‚ki korl tok
if !file(m.file)
	crea dbf (m.file);
			(TIPUS N(1),;
			 JOVNEV C(20),;
			 KORLAT N(6,0),;
			 JOVMENNY N(6,0))
	use (file) alias uj
	insert into uj (TIPUS,KORLAT,JOVNEV) values (1,50,'S”r')
	insert into uj (TIPUS,KORLAT,JOVNEV) values (2,10,'Alkoholterm‚k')
	insert into uj (TIPUS,KORLAT,JOVNEV) values (3,90,'Bor')
	insert into uj (TIPUS,KORLAT,JOVNEV) values (4,40,'Pezsg‹')
	use
endif

m.file=DbfPath+'Vevony.dbf'
if !file(m.file)
	crea dbf (m.file);
			(FILENEVE C(24),;
			 IDOSZAK C(8),;
			 SORSZAM N(2,0),;
			 DATUM D,;
			 IDO C(5),;
			 USER C(20),;
			 JELENTES M)
	index on IDOSZAK tag IDOSZAK addi
	index on IDOSZAK+str(SORSZAM,2,0) tag SORREND addi
	index on SORSZAM tag SORSZAM addi
	insert into vevony (IDOSZAK,SORSZAM) values ('VPOP0804',1)
	insert into vevony (IDOSZAK,SORSZAM) values ('VPOP0805',1)
	insert into vevony (IDOSZAK,SORSZAM) values ('VPOP0806',1)
endif			 
close data

m.file=DbfPath+'zaroklt.dbf'
if !file(m.file)
	crea dbf (m.file);
			(CKKOD  C(8),;
			 DATUM  D,;
			 BESZ   N(8,0),;
			 EL_KK  N(8,0),;
			 EL_NK1 N(8,0),;
			 EL_NK2 N(8,0),;
			 EL_NK3 N(8,0),;
			 EL_NK4 N(8,0),;
			 ZARO1  N(8,0),;
			 ZARO2  N(8,0),;
			 ZARO3  N(8,0),;
			 ZARO4  N(8,0))
	index on DATUM tag DATUM addi
	index on CKKOD tag CKKOD addi
	index on dtos(DATUM)+CKKOD tag ZAROKLT addi
endif

close data

* EOF MakeDbf