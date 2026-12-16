*------------------------------------------------------------------------------
*	TT tablet: CK - cikktîrzs XML (Pegazus -> rendszer), XSD 1.6
*------------------------------------------------------------------------------
* DO TT2CK
* Teljes lista: TIPUS=1, a nÇv nem "-"-vel kezdãdik, van cikk¢d, az †r nem
* negat°v (az "EngedmÇny" levon¢ tÇtelek kimaradnak) (+87); kîzîs sz˚rã: TtCkFlt().
* unitsPerCarton = KARTON, ha 2 Çs 99999 kîzÇ esã egÇsz; kÅlînben hi†nyzik.
* Kimenet: TTXMLDIR\PEGTT\CKnnnnnn.XML (.TMP-bãl †tnevezve).
*------------------------------------------------------------------------------
private m.nTtxH,m.cTtxTmp,m.cTtxXml,m.nTtxSzam,m.lTtxHiba,m.cTtxHiba,m.cTtxCtrl
private m.cTmp,m.nDb,m.cSor,m.lKesz,m.lDev

store .f. to m.lTtxHiba,m.lKesz
store "" to m.cTtxTmp,m.cTtxXml,m.cTtxHiba,m.cTtxCtrl
store 0 to m.nTtxSzam
m.nTtxH=-1
m.cTmp=Sajat+"TTCKTMP"
m.lDev=.f.
if type("m.Devil")="L"
	m.lDev=m.Devil
endif

if !m.lDev
	wait wind nowait "TT XML: cikktîrzs îssze†ll°t†sa..."
endif
close data
use cikktrzs alias ck order CKKOD noup
copy to (m.cTmp) fields CKKOD,NEV,MEGYSB,FOCSOP,ELADAR,BESZAR,AFA,KARTON;
	for TtCkFlt()
use (m.cTmp) alias ttck excl
m.nDb=reccount()

if TtxOpen("CK","Products",m.nDb)
	sele ttck
	scan
		m.cSor="<Product"+;
			TtxA("id",CKKOD,.t.)+;
			TtxA("name",NEV,.t.)+;
			TtxA("unit",MEGYSB,.t.)+;
			TtxA("category",FOCSOP)+;
			TtxA("netPrice",TtxN(ELADAR,2),.t.)+;
			TtxA("purchaseNetPrice",TtxN(BESZAR,2),.t.)+;
			TtxA("vatRate",TtxN(AFA,2),.t.)+;
			iif(KARTON=int(KARTON) and between(KARTON,2,99999),;
				TtxA("unitsPerCarton",TtxN(KARTON,0)),"")+;
			"/>"
		if !TtxSor(m.cSor)
			exit
		endif
	endscan
	=TtxSor("</Products>")
	m.lKesz=TtxClose(.t.)
else
	=TtxClose(.f.)		&& z†rol†s felold†sa, fÇlkÇsz .TMP tîrlÇse
endif

close data
if file(m.cTmp+".dbf")
	dele file (m.cTmp+".dbf")
endif
wait clear
if m.lKesz and !m.lDev
	wait wind "TT XML kÇsz: "+m.cTtxXml+" ("+allt(str(m.nDb))+" cikk)" time 3
endif
return
* EOF TT2CK
