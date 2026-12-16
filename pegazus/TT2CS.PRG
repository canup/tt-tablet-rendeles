*------------------------------------------------------------------------------
*	TT tablet: CS - akci¢s csomagok XML (Pegazus -> rendszer), XSD 1.6
*------------------------------------------------------------------------------
* DO TT2CS
* Csak a ma ‚rv‚nyes csomagok (ERV01 <= ma <= ERV02), +89.
* A t‚tel r vev‹ n‚lkl, a CSOMELAD logik ja szerint, 1 csomagra:
*	 r = CSOMBODY.NETTO, ha 0, akkor a lista r (CIKKTRZS.ELADAR);
*	a "G" (ingyenes) t‚telek ‚s a CSOMKDV kedvezm‚nye ar nyosan sz‚tosztva.
* Kimarad a csomag, ha nincs t‚tele, ha valamelyik cikke nem megy ki a CK-ban
* (TtCkFlt), ha negat¡v a mennyis‚g, vagy ha a csomag ”sszege negat¡v lenne.
* Negat¡v t‚tel r (engedm‚nycikk, pl. s”r + "Engedm‚ny") megengedett (+91).
* Kimenet: TTXMLDIR\PEGTT\CSnnnnnn.XML
*------------------------------------------------------------------------------
private m.nTtxH,m.cTtxTmp,m.cTtxXml,m.nTtxSzam,m.lTtxHiba,m.cTtxHiba,m.cTtxCtrl
private m.cTmp,m.nDb,m.nKimar,m.cSor,m.lKesz,m.lDev,m.lJo,m.lCk,m.nTet,m.nCikl
private m.nSum,m.nGrat,m.nKdv,m.nMaxGrat,m.nAkc,m.nNorm,m.nKdvErt,m.nAkt
dime aTet(1,4)

store .f. to m.lTtxHiba,m.lKesz
store "" to m.cTtxTmp,m.cTtxXml,m.cTtxHiba,m.cTtxCtrl
store 0 to m.nTtxSzam,m.nDb,m.nKimar
m.nTtxH=-1
m.cTmp=Sajat+"TTCSTMP"
m.lDev=.f.
if type("m.Devil")="L"
	m.lDev=m.Devil
endif

if !m.lDev
	wait wind nowait "TT XML: csomagok ”ssze ll¡t sa..."
endif
close data
use cikktrzs alias ck order CKKOD noup
sele 0
use csombody alias csb order SORSZAM noup
sele 0
create dbf (m.cTmp);
		   (SORSZAM N(6,0),;
		    NEV     C(40),;
		    CKKOD   C(8),;
		    MENNY   N(6,0),;
		    NETTO   N(12,2))
use (m.cTmp) alias ttcs excl
sele 0
use csomhead alias csh order SORSZAM noup

*----------------------------------------------------------
*	Csomagonk‚nt: t‚telek t”mbbe, ellen‹rz‚s,  rsz m¡t s
*----------------------------------------------------------
sele csh
scan for ERV01<=date() and ERV02>=date() and !empty(NEV)
	m.nTet=0
	m.lJo=.t.
	sele csb
	=seek(csh.SORSZAM)
	scan while SORSZAM=csh.SORSZAM
		if empty(CKKOD) or MENNY=0
			loop
		endif
		if MENNY<0 or !seek(CKKOD,"ck")
			m.lJo=.f.
			exit
		endif
		sele ck
		m.lCk=TtCkFlt()
		sele csb
		if !m.lCk
			m.lJo=.f.
			exit
		endif
		m.nTet=m.nTet+1
		dime aTet(m.nTet,4)
		aTet(m.nTet,1)=CKKOD
		aTet(m.nTet,2)=MENNY
		aTet(m.nTet,3)=iif(NETTO=0,ck.ELADAR,NETTO)
		aTet(m.nTet,4)=STATUS
	endscan
	sele csh
	if !m.lJo or m.nTet=0
		m.nKimar=m.nKimar+1
		loop
	endif

	*------------------------------------------------------
	*	Kedvezm‚ny (CSOMELAD, 1 csomag, vev‹ n‚lkl)
	*------------------------------------------------------
	m.nSum=0
	m.nGrat=0
	for m.nCikl=1 to m.nTet
		m.nSum=m.nSum+aTet(m.nCikl,2)*aTet(m.nCikl,3)
		if aTet(m.nCikl,4)="G"
			m.nGrat=m.nGrat+aTet(m.nCikl,2)*aTet(m.nCikl,3)
		endif
	endfor
	m.nGrat=m.nGrat+csh.CSOMKDV
	m.nKdv=0
	if m.nGrat>0 and m.nSum>0
		m.nKdv=round((m.nSum-m.nGrat)/m.nSum,2)
	endif
	m.nMaxGrat=m.nGrat
	if m.nKdv>0
		for m.nCikl=1 to m.nTet
			m.nAkc=round(aTet(m.nCikl,3)*m.nKdv,2)
			m.nNorm=aTet(m.nCikl,2)*aTet(m.nCikl,3)
			m.nKdvErt=aTet(m.nCikl,2)*m.nAkc
			if (m.nNorm-m.nKdvErt)>m.nMaxGrat
				m.nKdvErt=m.nNorm-m.nMaxGrat
				m.nAkc=round(m.nKdvErt/aTet(m.nCikl,2),0)
			endif
			if aTet(m.nCikl,3)#m.nAkc
				aTet(m.nCikl,3)=m.nAkc
				m.nMaxGrat=m.nMaxGrat-(m.nNorm-m.nAkc*aTet(m.nCikl,2))
			endif
		endfor
	endif
	m.nSum=0
	for m.nCikl=1 to m.nTet
		m.nSum=m.nSum+aTet(m.nCikl,2)*aTet(m.nCikl,3)
	endfor
	if round(m.nSum,2)<0
		m.nKimar=m.nKimar+1
		loop
	endif

	sele ttcs
	for m.nCikl=1 to m.nTet
		appe blank
		repl SORSZAM with csh.SORSZAM,;
			 NEV     with csh.NEV,;
			 CKKOD   with aTet(m.nCikl,1),;
			 MENNY   with aTet(m.nCikl,2),;
			 NETTO   with aTet(m.nCikl,3)
	endfor
	m.nDb=m.nDb+1
	sele csh
endscan

*----------------------------------------------------------
*	Ki¡r s
*----------------------------------------------------------
if TtxOpen("CS","Packages",m.nDb)
	sele ttcs
	m.nAkt=-1
	scan
		if SORSZAM#m.nAkt
			if m.nAkt>=0
				=TtxSor("</Package>")
			endif
			m.nAkt=SORSZAM
			=TtxSor("<Package"+;
				TtxA("id",allt(str(SORSZAM,6,0)),.t.)+;
				TtxA("name",NEV,.t.)+;
				">")
		endif
		m.cSor="<Item"+;
			TtxA("productId",CKKOD,.t.)+;
			TtxA("quantity",TtxN(MENNY,0),.t.)+;
			TtxA("netUnitPrice",TtxN(NETTO,2),.t.)+;
			"/>"
		if !TtxSor(m.cSor)
			exit
		endif
	endscan
	if m.nAkt>=0
		=TtxSor("</Package>")
	endif
	=TtxSor("</Packages>")
	m.lKesz=TtxClose(.t.)
else
	=TtxClose(.f.)
endif

close data
if file(m.cTmp+".dbf")
	dele file (m.cTmp+".dbf")
endif
wait clear
if m.lKesz
	if m.lDev
		if m.nKimar>0
			=DevilAct("TT2CS: "+allt(str(m.nKimar))+" csomag kimaradt")
		endif
	else
		wait wind "TT XML k‚sz: "+m.cTtxXml+" ("+allt(str(m.nDb))+" csomag"+;
			iif(m.nKimar>0,", "+allt(str(m.nKimar))+" kimaradt","")+")" time 3
	endif
endif
return
* EOF TT2CS
