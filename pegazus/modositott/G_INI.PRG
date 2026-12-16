public Bet_prc,DrhDeponev,DrhDepokod,m.DrhSZKod
public m.DrhSales,m.DrhStock,m.DrhTotal,m.SzlaBef
public m.ol_SendTime,m.IsDevil,m.PriceStop
* public m.MarginStop
m.ol_SendTime=15

m.PriceStop=(date()<ctod("2024.07.01"))

*m.SzlaBef=""
* m.MarginStop=.F.
m.DrhSales=.t.
m.DrhStock=.t.
m.DrhTotal=.t.

m.Bet_prc=5	&& A bet‚ved‹ vev‹ sz zal‚ka
m.DrhDeponev=""			&& Dreher2020 - Dep¢n‚v
m.DrhDepoKod=""			&& Dreher2020 - Dep¢k¢d
m.DrhSzKod  =""			&& Dreher2020 - A Dreher sz ll¡t¢k¢dja a t”rzsben
public m.TtXmlDir
m.TtXmlDir=""			&& TT tablet XML: a TTXML mappa (PEGTT, TTPEG ...) helye

file=DbfPath+'global.ini'
if !file(file)
	if date()<ctod("2020.06.01")
		m.hd=fcreate(file)
		=fwrite(m.hd,'BET_PRC=10'+chr(13))
		=fclose(m.hd)
	else
		=valasz("Az adatb zis nem ‚rhet‹ el! (global.ini)")
		close data
		quit
	endif
endif

azon=fopen(file)
if azon>0
	do while !feof(azon)
		egy_sor_=allt(fgets(azon))
		egy_sor=upper(egy_sor_)
		if left(egy_sor,4)#'REM '
			=feldolg(egy_sor)
		endif
	enddo
	=fclose(azon)
else
	=hang()
	wait wind 'A konfigur ci¢s  llom ny nem nyithat¢ meg!' time 10
	cancel
endif

close data
if type("m.magyar")="C"
	=DrhInit()
endif

*------------------------------------------------------------------------------

*****************
PROCEDURE feldolg
*****************
param adat

JelHely=at('=',adat)
IniNev=left(adat,JelHely-1)
Ertek=right(adat,len(adat)-JelHely)
JelHely2=at('=',egy_sor_)
Ertek2=right(egy_sor_,len(egy_sor_)-JelHely)

do case
case IniNev="ISDEVIL"
	m.IsDevil=(m.Ertek='ON')

case IniNev="DRHSALES"
	m.DrhSales=(m.Ertek='ON')

case IniNev="DRHSTOCK"
	m.DrhStock=(m.Ertek='ON')

case IniNev="DRHTOTAL"
	m.DrhTotal=(m.Ertek='ON')

case IniNev='OL_SENDTIME'
	m.ol_SendTime=val(m.Ertek)

case IniNev='BET_PRC'
	m.Bet_Prc=val(m.Ertek)

case IniNev='DRHDEPOKOD'
	m.DrhDepoKod=m.Ertek

case IniNev='SZLABEF'
	m.SzlaBef=m.Ertek

case IniNev='DRHSZKOD'
	m.DrhSzKod=null(m.Ertek,5)

case IniNev='TTXMLDIR'
	m.TtXmlDir=m.Ertek

case IniNev='DRHDEPONEV'
	m.DrhDepoNev=m.Ertek2

other
	wait clear
	wait wind 'Nem ‚rtelmezhet‹ INI param‚ter:'+chr(13)+m.adat
endcase