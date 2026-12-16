*------------------------------------------------------------------------------
*	TT tablet: KS - k‚szlet XML (Pegazus -> rendszer), XSD 1.5
*------------------------------------------------------------------------------
* DO TT2KS
* Ugyanazok a cikkek, mint a CK-ban (TtCkFlt), quantity = int(max(0,KESZLET)).
* Kimenet: TTXMLDIR\PEGTT\KSnnnnnn.XML
*------------------------------------------------------------------------------
private m.nTtxH,m.cTtxTmp,m.cTtxXml,m.nTtxSzam,m.lTtxHiba,m.cTtxHiba,m.cTtxCtrl
private m.cTmp,m.nDb,m.cSor,m.lKesz,m.lDev

store .f. to m.lTtxHiba,m.lKesz
store "" to m.cTtxTmp,m.cTtxXml,m.cTtxHiba,m.cTtxCtrl
store 0 to m.nTtxSzam
m.nTtxH=-1
m.cTmp=Sajat+"TTKSTMP"
m.lDev=.f.
if type("m.Devil")="L"
	m.lDev=m.Devil
endif

if !m.lDev
	wait wind nowait "TT XML: k‚szlet ”ssze ll¡t sa..."
endif
close data
use cikktrzs alias ck order CKKOD noup
copy to (m.cTmp) fields CKKOD,KESZLET for TtCkFlt()
use (m.cTmp) alias ttks excl
m.nDb=reccount()

if TtxOpen("KS","Stock",m.nDb)
	sele ttks
	scan
		m.cSor="<Item"+;
			TtxA("productId",CKKOD,.t.)+;
			TtxA("quantity",TtxN(int(max(0,KESZLET)),0),.t.)+;
			"/>"
		if !TtxSor(m.cSor)
			exit
		endif
	endscan
	=TtxSor("</Stock>")
	m.lKesz=TtxClose(.t.)
else
	=TtxClose(.f.)
endif

close data
if file(m.cTmp+".dbf")
	dele file (m.cTmp+".dbf")
endif
wait clear
if m.lKesz and !m.lDev
	wait wind "TT XML k‚sz: "+m.cTtxXml+" ("+allt(str(m.nDb))+" t‚tel)" time 3
endif
return
* EOF TT2KS
