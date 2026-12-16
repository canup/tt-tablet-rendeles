*------------------------------------------------------------------------------
*	TT tablet: VV - vev‹t”rzs XML (Pegazus -> rendszer), XSD 1.6
*------------------------------------------------------------------------------
* DO TT2VV
* Minden vev‹, akinek van k¢dja, a neve nem "-"-vel kezd‹dik, ‚s egyel‹re
* csak akinek van ad¢sz ma (+87).
* address = cim(IRSZAM,VAROS,UTCA)
* Kimenet: TTXMLDIR\PEGTT\VVnnnnnn.XML
*------------------------------------------------------------------------------
private m.nTtxH,m.cTtxTmp,m.cTtxXml,m.nTtxSzam,m.lTtxHiba,m.cTtxHiba,m.cTtxCtrl
private m.cTmp,m.nDb,m.cSor,m.lKesz,m.lDev

store .f. to m.lTtxHiba,m.lKesz
store "" to m.cTtxTmp,m.cTtxXml,m.cTtxHiba,m.cTtxCtrl
store 0 to m.nTtxSzam
m.nTtxH=-1
m.cTmp=Sajat+"TTVVTMP"
m.lDev=.f.
if type("m.Devil")="L"
	m.lDev=m.Devil
endif

if !m.lDev
	wait wind nowait "TT XML: vev‹t”rzs ”ssze ll¡t sa..."
endif
close data
use vevo alias ve order VEVOKOD noup
copy to (m.cTmp) fields VEVOKOD,NEV,IRSZAM,VAROS,UTCA;
	for left(NEV,1)#"-" and !empty(VEVOKOD) and !empty(ADOSZAM)
use (m.cTmp) alias ttvv excl
m.nDb=reccount()

if TtxOpen("VV","Customers",m.nDb)
	sele ttvv
	scan
		m.cSor="<Customer"+;
			TtxA("id",VEVOKOD,.t.)+;
			TtxA("name",NEV,.t.)+;
			TtxA("address",cim(IRSZAM,VAROS,UTCA),.t.)+;
			"/>"
		if !TtxSor(m.cSor)
			exit
		endif
	endscan
	=TtxSor("</Customers>")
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
	wait wind "TT XML k‚sz: "+m.cTtxXml+" ("+allt(str(m.nDb))+" vev‹)" time 3
endif
return
* EOF TT2VV
