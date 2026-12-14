#INCLUDE "RWMAKE2.CH"
#INCLUDE "PROTHEUS.CH"
#INCLUDE "TOPCONN.CH

/*
----------------------------------------------------------------------------
||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||
||+----------------------------------------------------------------------+||
|| Programa  | RPPRE01  autor |   Edson               Data  | 09/12/2019  ||
||+----------------------------------------------------------------------+||
|| Descricao | Impresion de Proforma de Venta con inclusion de lote       ||
||+----------------------------------------------------------------------+||
|| Uso       | MP12BIB27	      				                          ||
||+----------------------------------------------------------------------+||
|| MV_PAR01 | Descricao da pergunta1 do SX1                               ||
|| MV_PAR02 | Descricao da pergunta2 do SX1                               ||
|| MV_PAR03 | Descricao do pergunta3 do SX1                               ||
|| MV_PAR04 | Descricao do pfergunta4 do SX1                              ||
||+----------------------------------------------------------------------+||
||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||
----------------------------------------------------------------------------
*/

User Function PEDVEN(aPRs)

	Private cPerg  := "NOPED"
	Private DETALLEGRUPO := ;
   "El plazo máximo para recoger el pedido es de 30 días a partir de la fecha de entrega acordada y señalada en este documento." + CRLF + ;
   "Luego de este período, se generarán costos adicionales por almacenamiento y etiquetado del producto, " + ;
   "los cuales serán responsabilidad del cliente." + CRLF + ;
   "Cualquier costo de almacenamiento incurrido antes de la fecha de entrega acordada será cubierto por TOTALPEC."
   
	Private nValDesc1
	Private nValDesc2
	Private nValTotQuant
	Private nDescEsp

	ValidPerg()	// CARGAMOS / ACTUALIZAMOS LAS PREGUNTAS EN SX1

	// 1. Cargar las preguntas en memoria sin abrir pantalla
	Pergunte(cPerg, .F.)

	// 2. Si estamos posicionados sobre un Pedido de Venta en SC5, precargamos sus datos
	If !SC5->(Eof()) .And. !Empty(SC5->C5_NUM)
		SetMVValue(cPerg, "MV_PAR01", SC5->C5_EMISSAO)
		SetMVValue(cPerg, "MV_PAR02", SC5->C5_EMISSAO)
		SetMVValue(cPerg, "MV_PAR03", SC5->C5_CLIENTE)
		SetMVValue(cPerg, "MV_PAR04", SC5->C5_CLIENTE)
		SetMVValue(cPerg, "MV_PAR05", SC5->C5_NUM)
		SetMVValue(cPerg, "MV_PAR06", SC5->C5_NUM)
	EndIf

	// 3. Abrir el dialogo de parametros con los valores ya prellenados
	If aPRs == Nil
		If Pergunte(cPerg, .T.)
			Processa({|| fImpPres(aPRs)}, "Impresion de Pedido de Venta", "Imprimiendo Pedido de Venta...")
		Else
			Return
		EndIf
	Else
		Processa({|| fImpPres(aPRs)}, "Impresion de Pedido de Venta", "Imprimiendo Pedido de Venta...")
	EndIf

Return
Static Function fImpPres(aPRs)

	Local lPrint    := .f.
	Local nLin      := 00.0
	Local cQuery
	Local nTotal    := 00.0
	Local nDesc     := 00.0
	Local nRecargo  := 00.0
	Local dFecIni
	Local dFecFin
	Local cCliIni
	Local cCliFin
	Local cPedIni
	Local cPedFin
	Local cFilPed   := Iif(!Empty(SC5->C5_FILIAL), SC5->C5_FILIAL, xFilial("SC5"))
	Local nxTxMoe   := 0.0
	Local nxMercBs  := 0.0
	Local nxBruOr   := 0.0
	Local nxNetOr   := 0.0
	Local nxDesBs   := 0.0

	Private nPag    := 1
	oFont10T  := TFont():New("Times New Roman",10,10,,.f.)
	oFont12T  := TFont():New("Times New Roman",12,12,,.f.)
	oFont14T  := TFont():New("Times New Roman",14,14,,.f.)
	oFont16T  := TFont():New("Times New Roman",16,16,,.f.)
	oFont18T  := TFont():New("Times New Roman",18,18,,.f.)

	oFont10TN  := TFont():New("Times New Roman",10,10,,.t.)
	oFont12TN  := TFont():New("Times New Roman",12,12,,.t.)
	oFont14TN  := TFont():New("Times New Roman",14,14,,.t.)
	oFont16TN  := TFont():New("Times New Roman",16,16,,.t.)
	oFont18TN  := TFont():New("Times New Roman",18,18,,.t.)

	oFont08C  := TFont():New("Courier New",08,08,,.f.)
	oFont09C  := TFont():New("Courier New",09,09,,.f.)
	oFont10C  := TFont():New("Courier New",09,09,,.f.)
	oFont12C  := TFont():New("Courier New",12,12,,.f.)
	oFont14C  := TFont():New("Courier New",14,14,,.f.)
	oFont16C  := TFont():New("Courier New",16,16,,.f.)
	oFont18C  := TFont():New("Courier New",18,18,,.f.)

	oFont09CN  := TFont():New("Courier New",09,09,,.t.)
	oFont10CN  := TFont():New("Courier New",10,10,,.t.)
	oFont12CN  := TFont():New("Courier New",12,12,,.t.)
	oFont14CN  := TFont():New("Courier New",14,14,,.t.)
	oFont16CN  := TFont():New("Courier New",16,16,,.t.)
	oFont18CN  := TFont():New("Courier New",18,18,,.t.,,,,,.t.)
	oFont20CN  := TFont():New("Courier New",20,20,,.t.)
	oFont22CN  := TFont():New("Courier New",22,22,,.t.)

	// Inicia o uso da classe ...

	oPrn:= TMSPrinter():New("NOTA")

	oPrn:SetPortrait()

	oPrn:Setup()

	dFecIni  := mv_par01
	dFecFin  := mv_par02
	cCliIni  := AllTrim(mv_par03)
	cCliFin  := AllTrim(mv_par04)
	cPedIni  := AllTrim(mv_par05)
	cPedFin  := AllTrim(mv_par06)

	If Empty(dFecIni)
		dFecIni := sToD("19800101")
	EndIf
	If Empty(dFecFin)
		dFecFin := sToD("20491231")
	EndIf

	If Empty(cCliFin)
		cCliFin := Iif(Empty(cCliIni), "ZZZZZZ", cCliIni)
	EndIf
	If Empty(cCliIni)
		cCliIni := Space(Len(cCliFin))
	EndIf

	If Empty(cPedFin)
		cPedFin := Iif(Empty(cPedIni), "ZZZZZZ", cPedIni)
	EndIf
	If Empty(cPedIni)
		cPedIni := Space(Len(cPedFin))
	EndIf

	cQuery := "SELECT DISTINCT C5_FILIAL,C5_NUM,C5_CLIENTE,C5_EMISSAO,C5_FECENT,C5_CONDPAG,C5_DESC1,C5_DESC4,C5_DESCONT,C5_UNOMCLI,C5_UNITCLI,C5_ULUGENT,C5_UOBSERV,C5_FRETE,C5_XCAMION,C5_XRUTAFL,C5_XDISTFL,"
	cQuery += "C5_PBRUTO,C5_TRANSP,C5_COTACAO,C5_USRREG,A3_NOME, B1_PESO, C6_PRUNIT ,B1_TIPCONV,B1_CONV,"
	cQuery += "C6_ENTREG,C6_ITEM,C6_PRODUTO,C6_LOCAL,NNR_DESCRI,C6_UM,C6_SEGUM,C6_UCLVL,C6_UNOMCLV, C6_UPLACA,C6_QTDVEN, C6_PRCVEN, C6_VALOR, C6_LOTECTL, C5_UCONTR, C5_UPROY, C5_UCANALQ, "
	cQuery += "A1_NOME,A1_CGC,A1_END,B1_DESC C6_UESPECI,C5_TXMOEDA,C5_MOEDA,E4_DESCRI,A1_COD,A1_LOJA,C5_VEND1,B1_DESC "
	cQuery += " ,(SELECT DSCTO PDESC FROM (SELECT AVG(CAST(C6_DESCONT AS FLOAT)) DSCTO FROM " + RetSqlName("SC6") + " SC61 " // PROMEDIO DESCUENTO C6_DESCONT LUIFER 05/05024
	cQuery += " WHERE C6_NUM=SC5.C5_NUM AND C6_CLI=SC5.C5_CLIENTE AND SC61.D_E_L_E_T_!='*') A ) C5_PDESC "
	cQuery += "FROM " + RetSqlName("SC5") + " SC5 "
	cQuery += "INNER JOIN " + RetSqlName("SC6") + " SC6 ON C5_NUM=C6_NUM and C5_FILIAL=C6_FILIAL and SC6.D_E_L_E_T_ <> '*'  "
	cQuery += "INNER JOIN " + RetSqlName("SA1") + " SA1 ON A1_COD = C5_CLIENTE AND A1_LOJA = C5_LOJACLI AND A1_FILIAL = '" + xFilial("SA1") + "' AND SA1.D_E_L_E_T_ <> '*' "
	cQuery += "LEFT JOIN " + RetSqlName("SA3") + " SA3 ON A3_COD = C5_VEND1 AND A3_FILIAL = '" + xFilial("SA3") + "' AND SA3.D_E_L_E_T_ <> '*' "
	cQuery += "INNER JOIN " + RetSqlName("SB1") + " SB1 ON B1_COD=C6_PRODUTO and SB1.D_E_L_E_T_ <> '*' "
	cQuery += "INNER JOIN " + RetSqlName("SE4") + " SE4 ON E4_CODIGO=C5_CONDPAG and SE4.D_E_L_E_T_ <> '*'"
	cQuery += "LEFT JOIN " + RetSqlName("NNR") + " NNR ON NNR_CODIGO = C6_LOCAL and NNR_FILIAL = '" + xFilial("NNR") + "' AND NNR.D_E_L_E_T_ <> '*' "
	cQuery += " WHERE C5_FILIAL = '" + cFilPed + "'"
	cQuery += " AND C5_EMISSAO BETWEEN '" + DTOS(dFecIni) + "' AND '" + DTOS(dFecFin) + "'"
	cQuery += " AND C5_CLIENTE BETWEEN '" + cCliIni + "' AND '" + cCliFin + "'"
	cQuery += " AND C5_NUM BETWEEN '" + cPedIni + "' AND '" + cPedFin + "'"
	cQuery += " AND SC5.D_E_L_E_T_ = ' ' AND SC6.D_E_L_E_T_ = ' ' AND E4_FILIAL = '" + xFilial("SE4") + "' "
	cQuery += " AND SB1.D_E_L_E_T_ = ' ' ORDER BY C5_NUM, C6_ITEM "
	If !Empty(Select("TRB"))
		dbSelectArea("TRB")
		dbCloseArea()
	Endif

	TcQuery cQuery New Alias "TRB"
	dbSelectArea("TRB")
	dbGoTop()

	nLindet := 06.1
	nPag := 1
	cNroProforma:=""
	nMoneda:=0
	dfecha:=""
	nPrecio := C6_PRCVEN
	nTotalPrecio := 0.0
	nPeso:=0.0
	nValTotQuant := 0.0
	nSumPeso:=0.0
	nauxPrecio:=0.0
	nDesc1:=0.0
	nDesc4:=0.0
	nFrete:=0.0
	While !EOF()
		nMoneda:=C5_MOEDA
		dfecha:= C5_EMISSAO
		nFrete := 0.0
		If TRB->(FieldPos("C5_FRETE")) > 0
			nFrete := TRB->C5_FRETE
		EndIf
		nxTxMoe := 0.0
		If TRB->(FieldPos("C5_TXMOEDA")) > 0
			nxTxMoe := TRB->C5_TXMOEDA
		EndIf
		//		// Nahim Ajustes
		//		if C5_PDESC <> 0 // si hay desscuento por ITEM
		//			nValDesc1 :=  C5_PDESC// Ntp 16/04/2019
		//		else // Si no hay descuento por item va a tomar el del PEdido 1
		//			nValDesc1 :=  C5_DESC1//Ntp 16/04/2019
		//		endif
		////			nValDesc1 +=  C5_DESC1//Ntp 16/04/2019
		//		nValDesc2 := C5_DESC4
		//		// Nahim Ajustes

		// Nahim Ajustes
		if C5_PDESC <> 0 // si hay desscuento por ITEM
			nValDesc2 :=  C5_PDESC// Ntp 16/04/2019
		else // Si no hay descuento por item va a tomar el del PEdido 1
			nValDesc2 :=  C5_DESC4//Ntp 16/04/2019
		endif
		//			nValDesc1 +=  C5_DESC1//Ntp 16/04/2019
		nValDesc1 := C5_DESC1
		nDescEsp := C5_DESCONT
		// Nahim Ajustes
		nPeso := B1_PESO
		nPrecio := C6_PRCVEN
		nauxPrecio := Round(nPrecio*C6_QTDVEN,2)
		nTotalPrecio := nTotalPrecio + nauxPrecio

		// EL RENGLON EN Bs, con el unitario YA redondeado a 2 decimales: la misma
		// cuenta que hace la factura (ver MSD2460). La explicacion completa esta
		// abajo, en fImpTotales.
		If nxTxMoe > 0
			// Con descuento de linea (C6_PRUNIT > C6_PRCVEN), la factura
			// (MATA468N + MSD2460) redondea a 2 dec. el precio de lista
			// y resta el descuento (bruto - neto). Sin descuento, igual que antes.
			If C6_PRUNIT > 0 .And. C6_PRUNIT > nPrecio
				nxBruOr  := Round(C6_PRUNIT * nxTxMoe * C6_QTDVEN, 2)
				nxNetOr  := Round(nPrecio * nxTxMoe * C6_QTDVEN, 2)
				nxDesBs  := Round(nxBruOr - nxNetOr, 2)
				nxMercBs := nxMercBs + Round(Round(Round(C6_PRUNIT * nxTxMoe, 2) * C6_QTDVEN, 2) - nxDesBs, 2)
			Else
				nxMercBs := nxMercBs + Round(Round(nPrecio * nxTxMoe, 2) * C6_QTDVEN, 2)
			EndIf
		EndIf
		nSumPeso := nSumPeso + nPeso
		nValTotQuant += C6_QTDVEN
		If nPag == 1 .and. C5_NUM <> cNroProforma .and.cNroProforma==""
			cNroProforma :=C5_NUM
			oPrn:StartPage()
		elseif C5_NUM <> cNroProforma
			cNroProforma :=C5_NUM

			nLindet := fImpTotales(nLindet+0.5,nTotal,nDesc,nRecargo,nMoneda,dFecha,nSumPeso,nTotalPrecio,nFrete,nxTxMoe,nxMercBs)
			nPag++
			oPrn:EndPage()
			oPrn:StartPage()
			nLin := 01.0
			nLin := fImpCabec(nLin)
			oPrn:Say( Tpix(26.0), Tpix(18.0), "Pagina : "+Transform(nPag,"999"), oFont10C)
			nLindet := 06.1
			nTotal    := 00.0
			nxMercBs  := 00.0
			nDesc    := 00.0
			nRecargo := 00.0
			nFrete   := 00.0
		end

		IF nLindet == 06.1 .AND. nPag == 1
			nLin := 01.0
			nLin := fImpCabec(nLin)
		ENDIF
		nLindetcab := 06.1
		nLindetcab := fImpItemCab(nLindetcab)
		//	YA_DESCR
		nLinha := MlCount(B1_DESC,40)

		nLinha2 := " "//MlCount(_cProcedencia,20)
		nLindet := fImpItem(nLindet,nPrecio,nauxPrecio)

		nTotal := nTotal + C6_VALOR

		//oPrn:Say( Tpix(25.4), Tpix(01.0),PADC("Contacto: " + AllTrim(CJ_USRREG) + "   |   E-Mail: " + UsrRetMail(cCodUser(CJ_USRREG)),115), oFont10C)
		oPrn:Say( Tpix(25.5), Tpix(01.0), "_______________________________________________________________________________________________________________"	, oFont12C)
		oPrn:Say( Tpix(26.0), Tpix(01.0), PADC(SM0->M0_ENDENT,100), oFont10C)
		// oPrn:Say( Tpix(26.0), Tpix(01.0), PADC("Av. Isabel la Catolica #81A , Esq. C/ Romulo Gomez - Telefono: 3 3599930",100), oFont10C) Nahim Terrazas

		oPrn:Say( Tpix(26.0), Tpix(18.0), "Pagina : "+Transform(nPag,"999"), oFont10C)
		If nLindet > 22
			nPag+=1
			oPrn:EndPage()
			oPrn:StartPage()
			nLin := 01.0
			nLin := fImpCabec(nLin)
			oPrn:Say( Tpix(26.0), Tpix(18.0), "Pagina : "+Transform(nPag,"999"), oFont10C)
			nLindet := 06.1
		Endif
		dbSkip()

		//oPrn:EndPage()
	End //aqui termina el while

	if(nTotalPrecio > 0.0)
		//		nDesc4 := fdescuento2(nValDesc1,nValDesc2,nTotalPrecio)
		//		nDesc1 := ((nTotalPrecio * nValDesc1)/100)
		nDesc4 := ((nTotalPrecio * nValDesc2)/100)
		nDesc1 := fdescuento2(nValDesc2,nValDesc1,nTotalPrecio)
	Endif
	if nDescEsp > 0
		nTotal = nTotal - nDescEsp
	endif
	//oPrn:Say( Tpix(nLindet+2.8), Tpix(01.0), "NOTA.- AL MOMENTO DE HACER SU COMPRA POR FAVOR EXIGIR SU FACTURA", oFont10C)
	nLindet := fImpTotales(nLindet+0.5,nTotal,nDesc,nRecargo,nMoneda,dFecha,nSumPeso,nTotalPrecio,nFrete,nxTxMoe,nxMercBs)
	//	oPrn:Say( Tpix(nLindet), Tpix(01.0), "________________________________________________________________________________________________________________"	, oFont12C)
	//oPrn:Say( Tpix(26.0), Tpix(02.0),"query : " + consulta, oFont12C)

	oPrn:EndPage()

	// Verifica se visualiza ou imprime ...

	If lPrint

		While lPrint
			nDef := Aviso("Impressao de Pedido de Venta", "Confirma Impressao da Pedido?", {"Preview","Setup","Cancela","Ok"},,)
			If nDef == 1
				oPrn:Preview()
			ElseIf nDef == 2
				oPrn:Setup()
			ElseIf nDef == 3
				Return
			ElseIf nDef == 4
				lPrint := .f.
			EndIf
		End
		oPrn:Print()
	Else
		oPrn:Preview()
	EndIf

	TRB->(dbCloseArea())

RETURN

static Function fdescuento2(desc1 ,desc2, totalPrecio)

	private ncascada := (totalPrecio * desc1)/100
	private ntotalaux := totalPrecio - ncascada
	private ntotaldesc2 :=  (ntotalaux * desc2)/100

return (ntotaldesc2)

Static Function fImpItemCab(nLin)
	// ARTICULO	NOMBRE	PROCEDENCIA	UNIDAD	CANTIDAD	PRECIO	MONTO

	oPrn:Say( Tpix(nLin+00.0), Tpix(01.0),  "_____________________________________________________________________________________________________________________"	, oFont12C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(01.0), "IT", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(01.5), "CODIGO", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(03.7), "DESCRIPCION", oFont10C)
	//oPrn:Say( Tpix(nLin+00.5), Tpix(08.2), "CLASE VALOR", oFont10C)
	//oPrn:Say( Tpix(nLin+00.5), Tpix(10.4), "NRO PLACA", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(10.4), "UNID.", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(11.4), "CANTIDAD", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(12.8), "2da UNID.", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(14.2), "CANT.2da UNID.", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(16.1), "PRECIO", oFont10C)
	oPrn:Say( Tpix(nLin+00.5), Tpix(18.6), "IMPORTE", oFont10C)
	oPrn:Say( Tpix(nLin+00.7), Tpix(01.0),   "_____________________________________________________________________________________________________________________"	, oFont12C)

Return(nLin+03.0)

Static Function fImpItem(nLin,nPrecio,nPrecioImporte)
	Local i, cUESPECI, nNroLin

	oPrn:Say( Tpix(nLin+01.5), Tpix(01.0), C6_ITEM, oFont08C)
	oPrn:Say( Tpix(nLin+01.5), Tpix(01.5), C6_PRODUTO, oFont08C) //codigo
	//oPrn:Say( Tpix(nLin+01.5), Tpix(03.8), Left(C6_UESPECI,30), oFont08C) //descripcion
	//oPrn:Say( Tpix(nLin+01.5), Tpix(08.5), SubStr(C6_UNOMCLV, 1, 5) , oFont08C) // Clase valor
	//oPrn:Say( Tpix(nLin+01.5), Tpix(10.4), C6_UPLACA, oFont08C) // numero de placa
	oPrn:Say( Tpix(nLin+01.5), Tpix(10.4), C6_UM, oFont08C)
	oPrn:Say( Tpix(nLin+01.5), Tpix(10.7),Transform(C6_QTDVEN,"@A 99,999,999.99"), oFont08C)
	oPrn:Say( Tpix(nLin+01.5), Tpix(13.2), C6_SEGUM, oFont08C)
	oPrn:Say( Tpix(nLin+01.5), Tpix(13.8), Transform(C6_QTDVEN*Iif(B1_TIPCONV=="M",B1_CONV,Iif(B1_CONV<>0,1/B1_CONV,0)),"@A 99,999,999.99"), oFont08C)
	oPrn:Say( Tpix(nLin+01.5), Tpix(15.2),Transform(nPrecio,"@A 99,999,999.9999"), oFont08C)
	//oPrn:Say( Tpix(nLin+01.5), Tpix(17.5), Transform(C6_VALOR,"@A 999,999,999.99"), oFont10C) //edson
	oPrn:Say( Tpix(nLin+01.5), Tpix(17.6), Transform(nPrecioImporte,"@A 999,999,999.99"), oFont08C)

	cUESPECI:= Trim(C6_UESPECI)
	nNroLin := mlcount(cUESPECI,25)

	For i := 1 to nNroLin
		oPrn:Say( Tpix(nLin+01.5), Tpix(03.8),memoline(cUESPECI,25,i), oFont10C)
		If(i <> nNroLin)
			nLin:= nLin+00.3
		EndIf
	Next

	/*If Len(AllTrim(C6_UESPECI)) > 30
		oPrn:Say( Tpix(nLin+01.8), Tpix(03.8),Right(C6_UESPECI,30), oFont10C)
		nLin:= nLin+00.3
EndIf*/
	/*cDesc2 := POSICIONE("SB1",1,XFILIAL("SB1")+C6_PRODUTO,"B1_UESPEC2")
If !Empty(cDesc2)
	If Len(AllTrim(cDesc2)) > 50
	oPrn:Say( Tpix(nLin+01.8), Tpix(03.8),Left(cDesc2,50), oFont10C)
	nLin:= nLin+00.3
	oPrn:Say( Tpix(nLin+01.8), Tpix(03.8), Right(cDesc2,30), oFont10C)
	nLin:= nLin+00.3
	Else
	oPrn:Say( Tpix(nLin+01.8), Tpix(03.8), Left(cDesc2,50), oFont10C)
	nLin:= nLin+00.3
	EndIf
EndIf*/
	// Adicion Lote
If !Empty(C6_LOTECTL)
		oPrn:Say( Tpix(nLin+01.8), Tpix(03.8),C6_LOTECTL, oFont10C)
		nLin:= nLin+00.3
endif

	nLin:= nLin+00.3

Return(nLin)

Static Function TPix(nTam,cBorder,cTipo)

	// Desconta area nao imprimivel (Lexmark Optra T)

	If cBorder == "lb"			// Left Border
		nTam := nTam - 0.40
	ElseIf cBorder == "tb" 		// Top Border
		nTam := nTam - 0.60
	EndIf

	nPix := nTam * 120

Return(nPix)

Static Function fImpCabec(nLin)

	//Cabecera
	Local diasfin := 0
	Local diasini := 0
	Local direccion := ""
	Local tel := ""
	Local cCodCam := ""
	Local cCodRut := ""
	Local cCodDis := ""
	Local cDescCam := ""
	Local cDescRut := ""
	Local cDescDis := ""
	Local cTxtCam := ""
	Local cTxtRut := ""
	Local cTxtDis := ""
	Local cTxtLug := ""

	If SM0->(Eof())
		SM0->( MsSeek( cEmpAnt + SC5->C5_FILIAL , .T. ))
	Endif

	cFlogo := GetSrvProfString("Startpath","") + "lgrl01.bmp"
	oPrn:SayBitmap(Tpix(1.0), Tpix(16.0), cFlogo, 250, 150) 

	tel:= SM0->M0_TEL
	direccion:=SM0->M0_ENDENT

	oPrn:Say( Tpix(nLin+00.5), Tpix(09.0), "PEDIDO", oFont18CN)
	oPrn:Say( Tpix(nLin+01.4), Tpix(01.0), "Cliente: "+ A1_COD +'/'+ A1_LOJA +' - '+ ALLTRIM(C5_UNOMCLI), oFont10CN)
	oPrn:Say( Tpix(nLin+01.4), Tpix(14.0), "Numero: "+C5_NUM, oFont10CN)

	If !Empty(C5_UNITCLI)
		oPrn:Say( Tpix(nLin+01.8), Tpix(14.0), "NIT: "+AllTrim(C5_UNITCLI), oFont10CN)
	Else
		oPrn:Say( Tpix(nLin+01.8), Tpix(14.0), "NIT: "+AllTrim(A1_CGC), oFont10CN)
	EndIf
	oPrn:Say( Tpix(nLin+01.8), Tpix(01.0), "Forma de Pago: " + alltrim(E4_DESCRI), oFont10CN)

	oPrn:Say( Tpix(nLin+02.2), Tpix(01.0), "Fecha de entrega: "+ ffechalarga(C5_FECENT) , oFont10CN)
	oPrn:Say( Tpix(nLin+02.2), Tpix(14.0), "Emision: "+ ffechalarga(C5_EMISSAO), oFont10CN)

	If AllTrim(SC5->C5_XTIPO) == "SE" .Or. AllTrim(SC5->C5_XTIPO) == "SP"
		oPrn:Say( Tpix(nLin+02.6), Tpix(01.0), DETALLEGRUPO, oFont10C)
		oPrn:Say( Tpix(nLin+03.0), Tpix(01.0), "Observacion: " + AllTrim(SC5->C5_UOBSERV), oFont09CN)
	Else 
		oPrn:Say( Tpix(nLin+02.6), Tpix(01.0), "Observacion: " + AllTrim(C5_UOBSERV), oFont09CN)
	EndIf
	oPrn:Say( Tpix(nLin+02.6), Tpix(14.0), "Moneda: "+GetMV("MV_MOEDA"+Alltrim(STR(C5_MOEDA))), oFont10CN)

	// -------------------------------------------------------------------------
	// DATOS LOGISTICOS Y TRANSPORTE (OBS-08)
	// -------------------------------------------------------------------------
	cCodCam := ""
	cCodRut := ""
	cCodDis := ""
	cTxtLug := ""

	If TRB->(FieldPos("C5_XCAMION")) > 0
		cCodCam := AllTrim(TRB->C5_XCAMION)
	EndIf
	If TRB->(FieldPos("C5_XRUTAFL")) > 0
		cCodRut := AllTrim(TRB->C5_XRUTAFL)
	EndIf
	If TRB->(FieldPos("C5_XDISTFL")) > 0
		cCodDis := AllTrim(TRB->C5_XDISTFL)
	EndIf
	If TRB->(FieldPos("C5_ULUGENT")) > 0
		cTxtLug := AllTrim(TRB->C5_ULUGENT)
	EndIf

	cDescCam := fDescLogis("ZAD", cCodCam)
	If !Empty(cDescCam)
		cTxtCam := cCodCam + " - " + cDescCam
	ElseIf !Empty(cCodCam)
		cTxtCam := cCodCam
	Else
		cTxtCam := "NO ASIGNADO"
	EndIf

	cDescRut := fDescLogis("ZAE", cCodRut)
	If !Empty(cDescRut)
		cTxtRut := cCodRut + " - " + cDescRut
	ElseIf !Empty(cCodRut)
		cTxtRut := cCodRut
	Else
		cTxtRut := "NO ASIGNADA"
	EndIf

	cDescDis := fDescLogis("ZAF", cCodDis)
	If !Empty(cDescDis)
		cTxtDis := cCodDis + " - " + cDescDis
	ElseIf !Empty(cCodDis)
		cTxtDis := cCodDis
	Else
		cTxtDis := "NO ASIGNADO"
	EndIf

	If Empty(cTxtLug)
		cTxtLug := "NO ESPECIFICADO"
	EndIf

	oPrn:Say( Tpix(nLin+03.1), Tpix(01.0), "_____________________________________________________________________________________________________________________"	, oFont12C)
	oPrn:Say( Tpix(nLin+03.5), Tpix(01.0), "Camion Asignado : " + cTxtCam, oFont09CN)
	oPrn:Say( Tpix(nLin+03.5), Tpix(11.0), "Ruta / Retirada : " + cTxtRut, oFont09CN)
	oPrn:Say( Tpix(nLin+03.9), Tpix(01.0), "Rango Distancia : " + cTxtDis, oFont09CN)
	oPrn:Say( Tpix(nLin+03.9), Tpix(11.0), "Lugar Entrega   : " + cTxtLug, oFont09CN)

Return(nLin+04.5)

Static Function fImpTotales(nLin,total,desc,recargo,nMoneda,dfecha,nSumPeso,nTotalPrecio,nFrete,nxTxMoe,nxMercBs)
	Local nTotConFl := 0.0
	Local nxTotBs   := 0.0
	Local nxTotUs   := 0.0
	Local nxDescBs  := 0.0
	Local nxFreBs   := 0.0
	Local nxRecBs   := 0.0
	Default nFrete := 0.0
	Default nxTxMoe := 0.0
	Default nxMercBs := 0.0

	nTotConFl := total + nFrete + recargo

	oPrn:Say( Tpix(nLin+01.0), Tpix(01.0), "________________________________________________________________________________________________________________"	, oFont12C)
	if (nMoneda == 1)
		oPrn:Say( Tpix(nLin+01.5), Tpix(13.0), "TOTAL PRODUCTOS Bs.       :" +  Transform(nTotalPrecio,"@A 999,999,999.99"), oFont10C)
		oPrn:Say( Tpix(nLin+01.9), Tpix(13.0), "FLETE TOTAL Bs.           :" +  Transform(nFrete,"@A 999,999,999.99"), oFont10C)
	elseif (nMoneda == 2)
		oPrn:Say( Tpix(nLin+01.5), Tpix(13.0), "TOTAL PRODUCTOS $us.      :" +  Transform(nTotalPrecio,"@A 999,999,999.99"), oFont10C)
		oPrn:Say( Tpix(nLin+01.9), Tpix(13.0), "FLETE TOTAL $us.          :" +  Transform(nFrete,"@A 999,999,999.99"), oFont10C)
	endif

	if(nValDesc1 > 0)
		oPrn:Say( Tpix(nLin+02.5), Tpix(13.0), "Otros Descuentos    "+ cValtochar(alltrim(Transform(nValDesc1,"@A 999,999,999.99")))+"% :"+  Transform(nDesc1,"@A 999,999,999.99"),oFont10C)
	end if
	if(nDescEsp > 0)
		nLin+= 0.5
		oPrn:Say( Tpix(nLin+02.5), Tpix(13.0), "Descuentos Especiales   "+ "  :"+  Transform(nDescEsp,"@A 999,999,999.99"),oFont10C)
	end if
	oPrn:Say( Tpix(nLin+02.5), Tpix(01.0), "________________________________________________________________________________________________________________"	, oFont12C)

	//-----------------------------------------------------------------------------
	// EL TOTAL EN Bs SE CALCULA COMO LO CALCULA LA FACTURA     (07/12/2026)
	//
	// No se convierte el TOTAL. Se suma RENGLON POR RENGLON con el precio unitario
	// ya redondeado a 2 decimales, que es exactamente lo que hace la factura
	// (ver MSD2460, que redondea D2_PRCVEN y recalcula D2_TOTAL).
	//
	//     convertir el total ...  1.026,00 x 12,07         = 12.383,82
	//     como la factura .....  40 x 249,25 + 2.414,00    = 12.384,00
	//
	// Esos 0,18 son el redondeo del unitario que exige el SIAT, y no se pueden
	// evitar: con precio unitario de 2 decimales y 40 unidades, los unicos
	// subtotales posibles son 9.969,60 y 9.970,00. El valor "exacto" 9.969,82
	// no existe como factura.
	//
	// Si el pedido imprimiera 12.383,82 y la factura saliera por 12.384,00, el
	// cliente tendria un papel NUESTRO para discutir la factura. El pedido, la
	// factura, el titulo y el asiento tienen que decir el mismo numero.
	//
	// LA TASA sale de C5_TXMOEDA, la CONGELADA en el pedido, no de la SM2 por
	// fecha. Si la cotizacion del dia se carga DESPUES de grabar el pedido, el
	// pedido se queda con la anterior y ya no coinciden nunca mas. La facturacion
	// usa C5_TXMOEDA: verificado en el pedido 024018, emitido el 07/12 con la SM2
	// en 12,03, que facturo D2_PRCVEN 249,25 = 20,65 x 12,07.
	//
	// DESCUENTOS: (nTotalPrecio - total) es lo que se descuenta, en la moneda del
	// pedido. Se convierte y se resta entero, igual que MSD2460 hace
	// Round(nBruto - D2_DESCON, 2).
	//
	// Si no hay tasa, o el pedido ya esta en moneda local, se cae a la cuenta de
	// antes y no se toca nada.
	//-----------------------------------------------------------------------------
	If nMoneda > 1 .And. nxTxMoe > 0 .And. nxMercBs > 0
		nxDescBs := Round((nTotalPrecio - total) * nxTxMoe, 2)
		nxFreBs  := Round(nFrete * nxTxMoe, 2)
		nxRecBs  := Round(recargo * nxTxMoe, 2)
		nxTotBs  := Round(nxMercBs - nxDescBs + nxFreBs + nxRecBs, 2)
	Else
		nxTotBs := Round(xMoeda(nTotConFl, nMoneda, 1, stod(dfecha), 4), 2)
	EndIf

	// En moneda 2 el total YA esta en dolares: convertirlo seria pasarlo dos veces.
	If nMoneda == 2
		nxTotUs := Round(nTotConFl, 2)
	Else
		nxTotUs := Round(xMoeda(nTotConFl, nMoneda, 2, stod(dfecha), 4), 2)
	EndIf

	oPrn:Say( Tpix(nLin+02.5), Tpix(01.0), "Cantidad Total  :" +  Transform(nValTotQuant,"@A 999,999,999.99") , oFont10C)
	oPrn:Say( Tpix(nLin+03.0), Tpix(13.0), "TOTAL PEDIDO Bs.          :" +  Transform(nxTotBs,"@A 999,999,999.99") , oFont10C)
	oPrn:Say( Tpix(nLin+03.5), Tpix(13.0), "TOTAL $us.                :" +  Transform(nxTotUs,"@A 999,999,999.99"), oFont10C)

	oPrn:Say( Tpix(nLin+08.0), Tpix(03.5), "_____________________"		, oFont10C)
	oPrn:Say( Tpix(nLin+08.5), Tpix(03.5),  FwGetUserName(RetCodUsr())	, oFont10C)
	oPrn:Say( Tpix(nLin+08.0), Tpix(13.0), "_____________________"		, oFont10C)
	oPrn:Say( Tpix(nLin+08.5), Tpix(13.8),  "CLIENTE"		, oFont10C)

Return(nLin+06.0)

//-----------------------------------------------------------------------------
// fDescLogis - Obtiene la descripcion de maestros de logistica (ZAD, ZAE, ZAF).
//              Busca primero por tabla fisica (Posicione) con compatibilidad de
//              codigos cortos y largos (PadL a 6 pos), y fallback a combos.
//-----------------------------------------------------------------------------
Static Function fDescLogis(cAlias, cCod)
	Local aArea := GetArea()
	Local cDesc := ""
	cCod := AllTrim(cCod)
	If Empty(cCod)
		Return ""
	EndIf

	If ChkFile(cAlias)
		cDesc := AllTrim(Posicione(cAlias, 1, xFilial(cAlias) + cCod, cAlias + "_DESC"))
		If Empty(cDesc) .And. Len(cCod) < 6
			cDesc := AllTrim(Posicione(cAlias, 1, xFilial(cAlias) + PadL(cCod, 6, "0"), cAlias + "_DESC"))
		EndIf
	EndIf

	If Empty(cDesc)
		Do Case
			Case cAlias == "ZAD"
				Do Case
					Case cCod $ "01|000001"; cDesc := "25 TON"
					Case cCod $ "02|000002"; cDesc := "10 TON"
					Case cCod $ "03|000003"; cDesc := "8 TON"
					Case cCod $ "04|000004"; cDesc := "5 TON"
				EndCase
			Case cAlias == "ZAE"
				Do Case
					Case cCod $ "01|000001"; cDesc := "PADRAO"
					Case cCod $ "02|000002"; cDesc := "BENI"
					Case cCod $ "03|000003"; cDesc := "SAN IGNACIO"
					Case cCod $ "04|000004"; cDesc := "PUERTO QUIJARRO"
					Case cCod $ "05|000005"; cDesc := "CAMIRI"
					Case cCod $ "06|000006"; cDesc := "CBB"
				EndCase
			Case cAlias == "ZAF"
				Do Case
					Case cCod $ "01|000001"; cDesc := "0-100 KM"
					Case cCod $ "02|000002"; cDesc := "101-200 KM"
					Case cCod $ "03|000003"; cDesc := "201-300 KM"
					Case cCod $ "04|000004"; cDesc := "301-400 KM"
					Case cCod $ "05|000005"; cDesc := "401-500 KM"
					Case cCod $ "06|000006"; cDesc := "501-600 KM"
					Case cCod $ "07|000007"; cDesc := "+600 KM"
				EndCase
		EndCase
	EndIf
	RestArea(aArea)
Return cDesc

/*
----------------------------------------------------------------------------
||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||
||+----------------------------------------------------------------------+||
|| Programa   ValidPerg  Autor    Walter Alvarez    04/11/2010            ||
||+----------------------------------------------------------------------+||
|| Desc.       Cria as perguntas do SX1                                   ||
||+----------------------------------------------------------------------+||
|| Uso       | ECCI MP12BIB      				                          ||
||+----------------------------------------------------------------------+||
||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||
----------------------------------------------------------------------------
*/
Static Function ValidPerg()

	Local aRegs  := {}
	Local i      := 0
	Local lFound := .F.

	dbSelectArea("SX1")
	dbSetOrder(1)
	cPerg := PADR(cPerg, 10)

	aAdd(aRegs, {"01", "De Fecha de Emision     :", "mv_ch1", "D", 08, 0, 0, "G", "mv_par01", "", "", "", "", "", ""})
	aAdd(aRegs, {"02", "A Fecha de Emision      :", "mv_ch2", "D", 08, 0, 0, "G", "mv_par02", "", "", "", "", "", ""})
	aAdd(aRegs, {"03", "De Cliente              :", "mv_ch3", "C", 06, 0, 0, "G", "mv_par03", "", "", "", "", "SA1", ""})
	aAdd(aRegs, {"04", "A Cliente               :", "mv_ch4", "C", 06, 0, 0, "G", "mv_par04", "", "", "", "", "SA1", ""})
	aAdd(aRegs, {"05", "De Pedido               :", "mv_ch5", "C", 06, 0, 0, "G", "mv_par05", "", "", "", "", "SC5", ""})
	aAdd(aRegs, {"06", "A Pedido                :", "mv_ch6", "C", 06, 0, 0, "G", "mv_par06", "", "", "", "", "SC5", ""})

	For i := 1 To Len(aRegs)
		lFound := dbSeek(cPerg + aRegs[i][1])
		RecLock("SX1", !lFound)
		SX1->X1_GRUPO    := cPerg
		SX1->X1_ORDEM    := aRegs[i][01]
		SX1->X1_PERSPA   := aRegs[i][02]
		SX1->X1_VARIAVL  := aRegs[i][03]
		SX1->X1_TIPO     := aRegs[i][04]
		SX1->X1_TAMANHO  := aRegs[i][05]
		SX1->X1_DECIMAL  := aRegs[i][06]
		SX1->X1_PRESEL   := aRegs[i][07]
		SX1->X1_GSC      := aRegs[i][08]
		SX1->X1_VAR01    := aRegs[i][09]
		SX1->X1_DEF01    := aRegs[i][10]
		SX1->X1_DEF02    := aRegs[i][11]
		SX1->X1_DEF03    := aRegs[i][12]
		SX1->X1_DEF04    := aRegs[i][13]
		SX1->X1_F3       := aRegs[i][14]
		SX1->X1_VALID    := aRegs[i][15]
		SX1->(MsUnlock())
	Next

Return
Static Function ffechalarga(sfechacorta)

	//20101105

	Local sFechalarga:=""
	Local descmes := ""
	Local sdia:=substr(sfechacorta,7,2)
	Local smes:=substr(sfechacorta,5,2)
	Local sano:=substr(sfechacorta,0,4)

	if smes=="01"
		descmes :="Enero"
	endif
	if smes=="02"
		descmes :="Febrero"
	endif
	if smes=="03"
		descmes :="Marzo"
	endif
	if smes=="04"
		descmes :="Abril"
	endif
	if smes=="05"
		descmes :="Mayo"
	endif
	if smes=="06"
		descmes :="Junio"
	endif
	if smes=="07"
		descmes :="Julio"
	endif
	if smes=="08"
		descmes :="Agosto"
	endif
	if smes=="09"
		descmes :="Septiembre"
	endif
	if smes=="10"
		descmes :="Octubre"
	endif
	if smes=="11"
		descmes :="Noviembre"
	endif
	if smes=="12"
		descmes :="Diciembre"
	endif

	sFechalarga := sdia + " de " + descmes + " de " + sano

Return(sFechalarga)

Static Function diferencia(sfechafin,sfechaini)

	//20101105

	Local diasdia:=0
	Local diasmes:=0
	Local diasano:=0
	Local sdiafin:=val(substr(sfechafin,7,2))
	Local smesfin:=val(substr(sfechafin,5,2))
	Local sanofin:=val(substr(sfechafin,0,4))

	Local sdiaini:=val(substr(sfechaini,7,2))
	Local smesini:=val(substr(sfechaini,5,2))
	Local sanoini:=val(substr(sfechaini,0,4))

	if sdiafin>=sdiaini
		diasdia:=sdiafin-sdiaini
	else
		diasdia := (30+sdiafin)-sdiaini
		smesfin:=smesfin-1
	endif

	if smesfin<smesini
		diasmes:=((smesfin+12)-smesini)*30
	else
		diasmes := (smesfin-smesini)*30
	endif

	diferencia:=diasdia + diasmes

Return(diferencia)

Static Function GraContPert()
Return
