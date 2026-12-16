*------------------------------------------------------------------------------
*	TT tablet XML - egy attrib£tum: ' nev="ertek"'
*------------------------------------------------------------------------------
* TtxA(cNev,cErtek[,lKell])
*	cErtek	karakteres ‚rt‚k (sz mot a TtxN() alak¡t  t)
*	lKell	.T. = k”telez‹ attrib£tum: res ‚rt‚kn‚l is ki¡rja
* A sz¢k”z”ket lev gja, a vez‚rl‹karaktereket (chr(0)-chr(31)) t”rli, ‚s
* csak az ”t megengedett helyettes¡t‚st haszn lja.
* A r‚gi DOS-kioszt s£ µ-t (chr(143), CP852-ben ) rendes µ-ra (chr(181)) cser‚li.
* Elhagyhat¢ attrib£tumn l res ‚rt‚kre "" a v lasz (az attrib£tum hi nyzik).
*------------------------------------------------------------------------------
param m.cNev,m.cErtek,m.lKell
private m.cKi

if param()<3
	m.lKell=.f.
endif
m.cKi=allt(chrtran(m.cErtek,m.cTtxCtrl,""))
m.cKi=chrtran(m.cKi,chr(143),chr(181))	&& r‚gi (CWI) µ -> CP852 µ; CP852-ben a 143 = 
if empty(m.cKi) and !m.lKell
	return ""
endif
m.cKi=strt(m.cKi,"&","&amp;")
m.cKi=strt(m.cKi,"<","&lt;")
m.cKi=strt(m.cKi,">","&gt;")
m.cKi=strt(m.cKi,'"',"&quot;")
m.cKi=strt(m.cKi,"'","&apos;")
return " "+m.cNev+'="'+m.cKi+'"'
* EOF TtxA
