
clear
wait wind "FUT A DEVIL PROCESSZ!" time 1

=DevilAct('------------------------ START')
=DevilAct('DEVIL start')
=DevLog("Devil process starts")
if m.IsDevil
	if Cron(1)
		=DevilAct('OnLine sz†mla start')
		do ol_comm with .t.			&& Force OnLine kÅldÇs
		=DevilAct('OnLine sz†mla end')

		?
		?
		? " Sz†mlakÅldÇs vÇge"
	endif


	do veny14		&& Vevãnyilv†ntart†s automatikus kÅldÇse


	if m.SzlaBef="D"
? " d_packS"
		do d_packS			&& A Dreher csomagok kikÅldÇse
	else
		do d_packR			&& A Dreher csomagok bedolgoz†sa
? " d_packR"
	endif

	*----------------------------------------------------------
	*	Dreher jelentÇsek
	*----------------------------------------------------------
? " DrhInit"
	=DrhInit()

? " DrhSales"
	=DrhSales()			&& êrtÇkes°tÇsi jelentÇs (napi/havi)
	
? " DrhStock"
	=DrhStock()			&& KÇszletjelentÇs (napi)

? " DrhTotal"
	=DrhTotal()			&& Total HL jelentÇs (havi)

? " TT tablet XML"
	if Cron(8)
		=DevilAct('TT tablet XML start')
		do TT2ALL			&& CK, KS, VV, CS, FH (+87)
		=DevilAct('TT tablet XML end')
	endif

endif
? " Devil process vÇge"

*----------------------------------------------------------
*	Dreher HAVI jelentÇsek
*----------------------------------------------------------
*if !file(DreherDir+SzlaBef+"\Dreher.dbf") and SubVers=DrhSubV()
*	do dreher2
*	do PackLek
*
*	if m.SzlaBef$"BM"
*		do drhe with "K"
*	endif
*endif

=DevLog("Devil process ends")
=DevilAct('DEVIL end')
=DevilAct('------------------------- STOP')
