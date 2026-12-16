*------------------------------------------------------------------------------
*	TT tablet XML - sz m sz”vegk‚nt, tizedesponttal
*------------------------------------------------------------------------------
* TtxN(nSzam,nTized) -> pl. TtxN(707.874,2) = "707.87", TtxN(15,0) = "15"
* A pegazus SET POINT TO ','-t  ll¡t: ha az STR() vessz‹t adna, pontra cser‚li.
*------------------------------------------------------------------------------
param m.nSzam,m.nTized
private m.cKi

m.cKi=allt(str(round(m.nSzam,m.nTized),18,m.nTized))
m.cKi=strt(m.cKi,",",".")
return m.cKi
* EOF TtxN
