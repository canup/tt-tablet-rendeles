*------------------------------------------------------------------------------
*	TT tablet XML - f†jl lez†r†sa, †tnevezÇs .TMP -> .XML, sorsz†m rîgz°tÇse
*------------------------------------------------------------------------------
* =TtxClose(lOk) -> .T. ha a .XML f†jl elkÇszÅlt
*	lOk	.F. = a h°v¢ megszak°totta: a .TMP tîrlãdik, a sorsz†m nem nã
* Hiba esetÇn (m.lTtxHiba) a .TMP tîrlãdik, a sorsz†m nem nã, Åzenet megy.
* A TTSORSZ-t lez†rja Çs bez†rja; a munkaterÅletet a h°v¢ †ll°tja vissza.
*------------------------------------------------------------------------------
param m.lOk
private m.lKesz

m.lKesz=.f.
if m.nTtxH>=0
	=fclose(m.nTtxH)
	m.nTtxH=-1
endif
if m.lOk and !m.lTtxHiba
	if !file(m.cTtxXml)
		rename (m.cTtxTmp) to (m.cTtxXml)
	endif
	if file(m.cTtxXml) and !file(m.cTtxTmp)
		sele ttsorsz
		repl UTOLSO with m.nTtxSzam
		m.lKesz=.t.
	else
		m.lTtxHiba=.t.
		m.cTtxHiba="Az †tnevezÇs nem sikerÅlt: "+m.cTtxTmp
	endif
endif
if !m.lKesz and file(m.cTtxTmp)
	dele file (m.cTtxTmp)
endif
if used("ttsorsz")
	sele ttsorsz
	unlock
	use
endif
if m.lTtxHiba
	=TtxMsg("TT XML hiba: "+m.cTtxHiba)
endif
return m.lKesz
* EOF TtxClose
