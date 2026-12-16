*------------------------------------------------------------------------------
*	TT tablet XML - f jl megnyit sa (Pegazus -> rendszer)
*------------------------------------------------------------------------------
* =TtxOpen(cTip,cRoot,nDb)
*	cTip	f jlt¡pus: "CK","KS","VV","CS","FH"
*	cRoot	gy”k‚relem: "Products","Stock","Customers","Packages","Users"
*	nDb		recordCount (a rekordok sz ma)
* A h¡v¢ PRIVATE-k‚nt deklar lja ‚s .F./"" ‚rt‚kkel ind¡tja:
*	m.nTtxH,m.cTtxTmp,m.cTtxXml,m.nTtxSzam,m.lTtxHiba,m.cTtxHiba,m.cTtxCtrl
* Siker: .T. A TTSORSZ rekordja z rolva marad a TtxClose()-ig, ¡gy a
* sorsz mban nincs lyuk ‚s k‚t g‚p nem kaphatja ugyanazt a sz mot.
* A munkaterletet a h¡v¢  ll¡tja vissza.
*------------------------------------------------------------------------------
param m.cTip,m.cRoot,m.nDb
private m.cDir,m.cSite,m.nProba,m.nCikl,m.cMost

m.nTtxH=-1
*----------------------------------------------------------
*	Telephely ‚s mappa
*----------------------------------------------------------
do case
case m.SzlaBef="D"
	m.cSite="DEB"
case m.SzlaBef="M"
	m.cSite="MSZ"
other
	=TtxMsg("TT XML: ismeretlen telephely (SZLABEF="+m.SzlaBef+")")
	return .f.
endcase
if type("m.TtXmlDir")#"C"
	=TtxMsg("TT XML: a global.ini-ben nincs TTXMLDIR (G_INI.PRG r‚gi?)")
	return .f.
endif
if empty(m.TtXmlDir)
	=TtxMsg("TT XML: a global.ini-ben nincs megadva a TTXMLDIR!")
	return .f.
endif
m.cDir=allt(m.TtXmlDir)
if right(m.cDir,1)#"\"
	m.cDir=m.cDir+"\"
endif
m.cDir=m.cDir+"PEGTT\"
*----------------------------------------------------------
*	Sorsz m: TTSORSZ.DBF (MAKEDBF hozza l‚tre)
*----------------------------------------------------------
if !file(DbfPath+"ttsorsz.dbf")
	=TtxMsg("TT XML: hi nyzik a TTSORSZ.DBF - futtassa a MAKEDBF-et!")
	return .f.
endif
if !used("ttsorsz")
	sele 0
	use (DbfPath+"ttsorsz") alias ttsorsz
endif
sele ttsorsz
locate for TIPUS=m.cTip
if !found()
	m.nProba=0
	do while !flock()
		m.nProba=m.nProba+1
		if m.nProba>20
			=TtxMsg("TT XML: a sorsz mt bla foglalt, pr¢b lja k‚s‹bb!")
			use in ttsorsz
			return .f.
		endif
		wait wind nowait "TT XML: sorsz mt bla foglalt, v rakoz s..."
		=inkey(1)
	enddo
	appe blank
	repl TIPUS with m.cTip, UTOLSO with 0
	unlock
endif
m.nProba=0
do while !rlock()
	m.nProba=m.nProba+1
	if m.nProba>20
		=TtxMsg("TT XML: a sorsz mt bla foglalt, pr¢b lja k‚s‹bb!")
		use in ttsorsz
		return .f.
	endif
	wait wind nowait "TT XML: sorsz mt bla foglalt, v rakoz s..."
	=inkey(1)
enddo
m.nTtxSzam=UTOLSO+1
m.cTtxXml=m.cDir+m.cTip+right("000000"+allt(str(m.nTtxSzam,6,0)),6)
m.cTtxTmp=m.cTtxXml+".TMP"
m.cTtxXml=m.cTtxXml+".XML"
if file(m.cTtxXml)
	=TtxMsg("TT XML: m r l‚tezik "+m.cTtxXml+" - a TTSORSZ sorsz ma lemaradt!")
	unlock
	use in ttsorsz
	return .f.
endif
if file(m.cTtxTmp)
	dele file (m.cTtxTmp)
endif
*----------------------------------------------------------
*	Vez‚rl‹karakterek list ja a TtxA()-hoz
*----------------------------------------------------------
m.cTtxCtrl=""
for m.nCikl=0 to 31
	m.cTtxCtrl=m.cTtxCtrl+chr(m.nCikl)
endfor
*----------------------------------------------------------
*	F jl ‚s fejl‚c
*----------------------------------------------------------
m.nTtxH=fcreate(m.cTtxTmp)
if m.nTtxH<0
	=TtxMsg("TT XML: nem hozhat¢ l‚tre "+m.cTtxTmp+" (FERROR="+allt(str(ferror()))+")")
	unlock
	use in ttsorsz
	return .f.
endif
m.cMost=dtos(date())
m.cMost=left(m.cMost,4)+"-"+subs(m.cMost,5,2)+"-"+right(m.cMost,2)+"T"+time()
=TtxSor('<?xml version="1.0" encoding="IBM852"?>')
=TtxSor("<"+m.cRoot+;
		' schemaVersion="1.6"'+;
		' site="'+m.cSite+'"'+;
		' generatedAt="'+m.cMost+'"'+;
		' recordCount="'+allt(str(m.nDb,10,0))+'">')
return !m.lTtxHiba
* EOF TtxOpen
