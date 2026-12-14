#include 'protheus.ch'
#include 'parmtype.ch'

/*
=============================================================================
===Programa  = FLRODAP    =Autor = ERICK ETCHEVERRY  =Fecha = 14/10/2026  ===
=============================================================================
===Desc.     = El FLETE en el PIE del Pedido de Venta, y el pie en VIVO.  ===
===          =                                                            ===
===          = EL IMPORTE YA EXISTIA Y YA ESTABA SUMADO. Ma410Rodap hace  ===
===          = nTotPed += M->C5_FRETE (MATN410:223), asi que el '=' del   ===
===          = pie ya lo incluia. Lo que faltaba era VERLO: el pie mostra-===
===          = ba un total mas grande que la suma de los items sin decir  ===
===          = de donde salia la diferencia.                              ===
===          =                                                            ===
===          = POR ESO EL CAMPO ES VIRTUAL. No se crea nada en la SC5: es ===
===          = un TSay que lee M->C5_FRETE, el MISMO campo que ya esta en ===
===          = la solapa Flete de la cabecera. Un campo nuevo seria un    ===
===          = segundo lugar donde guardar el mismo numero, y tarde o     ===
===          = temprano uno de los dos queda viejo.                       ===
=============================================================================
===Funciones = U_FlRodCr()  crea el TSay (una sola vez por dialogo)       ===
===          = U_FlRodap()  lo repinta                                    ===
===          = U_FlRodCb()  repinta el pie entero. Lo llama FlRecCab,     ===
===          =              asi un cambio de camion/ruta/distancia/       ===
===          =              recoge-almacen se ve en el acto.              ===
===          = U_FlRodPV()  idem pero desde la GRILLA, arreglando antes   ===
===          =              aCols[n]. Va en el X3_VLDUSER de C6_QTDVEN,   ===
===          =              C6_PRCVEN y C6_DESCONT.                       ===
=============================================================================
===OJO 1     = LOS CONTROLES LOS CREA MT410ROD, NO GMMA410BUT.            ===
===          = Ma410Rodap corre ANTES del ACTIVATE MSDIALOG (mata410.prx  ===
===          = 1264->1268 Inclui, 2093->2097 Altera), mientras que        ===
===          = GMMA410BUT corre en el ON INIT, o sea DESPUES de que el    ===
===          = dialogo ya se mando al cliente: lo creado alli NO SE PINTA.===
===          = Mismo motivo que en NOLA (VLTRODAP).                       ===
===          =                                                            ===
===OJO 2     = ESCALA. nTop/nLeft/nWidth de los controles vienen en       ===
===          = PIXELES REALES, pero TSay() con lPixel=.T. espera unidades ===
===          = AdvPL, que son LA MITAD. Se MIDE en pixeles y se DIVIDE    ===
===          = por FLR_ESC antes de crear. Sin esto el campo cae FUERA de ===
===          = la pantalla.                                               ===
===          =                                                            ===
===OJO 3     = MT410ROD REEMPLAZA al Eval del estandar. Si ese Eval no se ===
===          = ejecuta, el pie queda EN BLANCO. Por eso en el PE es lo    ===
===          = primero que se hace, antes de tocar nada de aca.           ===
=============================================================================
===Uso       = TOTALPEC - MIT044 Composicion de Precio y Flete            ===
=============================================================================
*/

#DEFINE FLR_ESC      2       // pixel real = 2 x unidad AdvPL  (ver OJO 2)

#DEFINE FLR_LBL      30      // ancho de la etiqueta  (unidades AdvPL)
#DEFINE FLR_ANCHO    58      // ancho del importe     (unidades AdvPL)
#DEFINE FLR_MARGEN   10      // respiro a los costados

//-----------------------------------------------------------------------------
// EL ESTADO DEL PIE. SON STATIC DE FUENTE, NO Public.
//
// Una Public queda viva en el ambiente para TODO el resto de la sesion: la ve
// cualquier rutina, cualquiera la puede pisar, y choca con el fuente que
// manana use el mismo nombre. Como estas tres solo se usan ACA, van como
// Static de fuente: existen igual entre llamada y llamada, pero no salen de
// este .prw. El total del pie entra por U_FlRodTt, que es la unica puerta.
//
// OJO: a una Static NO se le puede preguntar con Type(). Type() macro-compila
// la expresion y el macro no ve ni los LOCAL ni las STATIC: devolveria 'U'
// siempre. Se usa ValType(), igual que con los LOCAL (ver OJO B en FlRdSay).
//-----------------------------------------------------------------------------
Static nxTotPie := 0         // total del pie (el '='), lo deja U_FlRodTt
Static oxSayFle := Nil       // el TSay del importe del flete
Static oxSayTBs := Nil       // el TSay del total en bolivianos

//-----------------------------------------------------------------------------
// U_FlRodap - Repinta el importe del flete en el pie.
//
// Lo llama MT410ROD en CADA recalculo del rodape. No calcula nada: el valor
// sale de M->C5_FRETE, que es lo que FlRecCab() ya dejo actualizado.
//-----------------------------------------------------------------------------
User Function FlRodap()

	If ValType(oxSayFle) == 'O'
		oxSayFle:Refresh()
	EndIf

	If ValType(oxSayTBs) == 'O'
		oxSayTBs:Refresh()
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// U_FlRodTt - Recibe el total del pie.
//
// El '=' del pie -lo que se cobra, con el flete adentro- es un PARAMETRO de
// Ma410Rodap (MATN410:52), o sea una variable local del estandar: no hay
// ninguna publica de donde leerlo. El unico lugar donde ese numero esta a la
// mano es PARAMIXB[5] del PE, y de ahi lo manda MT410ROD.
//
// Lo guarda en la Static del fuente para que FlRdTBs lo use al repintar.
//-----------------------------------------------------------------------------
User Function FlRodTt(nxVal)

	If ValType(nxVal) == 'N'
		nxTotPie := nxVal
	Else
		nxTotPie := 0
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// U_FlRodCr - Crea la etiqueta y el importe en el pie.
//
// Se auto-protege: MT410ROD la llama en cada recalculo y los controles se
// crean UNA sola vez por dialogo.
//-----------------------------------------------------------------------------
User Function FlRodCr()

	Local oxDlg  := Nil
	Local axPos  := {}
	Local nxRow  := 0
	Local nxCol  := 0
	Local nxRow2 := 0

	oxDlg := FlRdDlg()

	If ValType(oxDlg) != 'O'
		Return .F.
	EndIf

	If FlRdYa(oxDlg)
		Return .T.
	EndIf

	// FlRdPos devuelve ya convertido a unidades AdvPL (ver OJO 2)
	axPos := FlRdPos(oxDlg)

	If Len(axPos) == 0
		FlRdLog('No hay lugar libre en el pie para el flete.')
		Return .F.
	EndIf

	nxRow  := axPos[1]
	nxCol  := axPos[2]
	nxRow2 := IIf(Len(axPos) >= 3, axPos[3], 0)

	oxSayFle := Nil
	oxSayTBs := Nil

	TSay():New(nxRow + 1, nxCol, {|| 'Flete' }, oxDlg, , , .F., .F., .F., .T., , , FLR_LBL, 07)

	oxSayFle := TSay():New(nxRow + 1, nxCol + FLR_LBL, ;
		{|| Transform(FlRdVal(), PesqPict('SC5', 'C5_FRETE')) }, ;
		oxDlg, , , .F., .F., .F., .T., , , FLR_ANCHO, 07, , , , , , .T.)

	FlRdLog('Flete creado en el pie: fila ' + cValToChar(nxRow) + ;
	        ', columna ' + cValToChar(nxCol))

	// El TOTAL EN BOLIVIANOS, justo debajo del flete. Ver FlRdTBs.
	// Si FlRdPos no dio tercera fila es porque la de abajo esta ocupada en
	// esa columna: antes que pisar un dato del pie, no se dibuja.
	If nxRow2 > nxRow

		TSay():New(nxRow2 + 1, nxCol, {|| 'Total Bs' }, oxDlg, , , .F., .F., .F., .T., , , FLR_LBL, 07)

		oxSayTBs := TSay():New(nxRow2 + 1, nxCol + FLR_LBL, ;
			{|| Transform(FlRdTBs(), PesqPict('SC5', 'C5_FRETE')) }, ;
			oxDlg, , , .F., .F., .F., .T., , , FLR_ANCHO, 07, , , , , , .T.)

		FlRdLog('Total Bs creado en el pie: fila ' + cValToChar(nxRow2) + ;
		        ', columna ' + cValToChar(nxCol))
	Else
		FlRdLog('No hay lugar en la fila de abajo: el pie va sin Total Bs.')
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// U_FlRodCb - Repinta el pie desde la CABECERA.
//
// No toca la grilla: Ma410Rodap ya suma M->C5_FRETE por su cuenta
// (MATN410:223), asi que con cambiar el memvar y repintar alcanza.
//
// La llama FlRecCab() al final de cada recalculo del flete. Asi cambiar el
// camion, la ruta, la distancia o "Recoge Alm" mueve el pie EN EL ACTO, sin
// esperar a que alguien toque un item.
//-----------------------------------------------------------------------------
User Function FlRodCb()

	If !FlRdInte()
		Return .T.
	EndIf

	FlRdPie()

Return .T.

//-----------------------------------------------------------------------------
// U_FlRodPV - Repinta el pie desde la GRILLA, mientras se digita.
//
// Va en el X3_VLDUSER de C6_QTDVEN, C6_PRCVEN y C6_DESCONT. Devuelve siempre
// .T.: no valida nada, solo refresca.
//
// POR QUE HAY QUE TOCAR aCols ANTES DE REPINTAR
//
// Al validar el campo, aCols[n] todavia tiene el valor ANTERIOR: el C6_VALOR
// de la linea aun no lo recalculo el gatilho. Ma410Rodap suma aCols, asi que
// sin este arreglo el pie se repintaria con la cantidad vieja -que es
// exactamente el problema que se quiere resolver-. Entonces se recalcula el
// total de la linea en edicion con lo recien digitado (el memvar M->) y se
// vuelca a aCols[n].
//
// El numero que queda es un ADELANTO. Al confirmar la linea, A410LinOk llama a
// Ma410Rodap(o) (MATV410A:1905) y el pie se rehace desde el aCols definitivo:
// cualquier diferencia de un caso raro se corrige sola ahi.
//-----------------------------------------------------------------------------
User Function FlRodPV()

	Local nxPosQtd := 0
	Local nxPosPrc := 0
	Local nxPosVal := 0
	Local nxQtd    := 0
	Local nxPrc    := 0

	If !FlRdInte()
		Return .T.
	EndIf

	If Type('aCols') == 'A' .And. Type('aHeader') == 'A' .And. ;
	   Type('n') == 'N' .And. n > 0 .And. n <= Len(aCols)

		nxPosQtd := aScan(aHeader, {|x| AllTrim(x[2]) == 'C6_QTDVEN'})
		nxPosPrc := aScan(aHeader, {|x| AllTrim(x[2]) == 'C6_PRCVEN'})
		nxPosVal := aScan(aHeader, {|x| AllTrim(x[2]) == 'C6_VALOR'})

		If nxPosQtd > 0 .And. nxPosPrc > 0 .And. nxPosVal > 0 .And. ;
		   nxPosVal <= Len(aCols[n])

			nxQtd := FlRdLiv('C6_QTDVEN', nxPosQtd)
			nxPrc := FlRdLiv('C6_PRCVEN', nxPosPrc)

			aCols[n][nxPosQtd] := nxQtd
			aCols[n][nxPosPrc] := nxPrc
			aCols[n][nxPosVal] := A410Arred(nxPrc * nxQtd, 'C6_VALOR')

		EndIf

	EndIf

	FlRdPie()

Return .T.

//---------------------------------------------------------------------------
// Internas
//---------------------------------------------------------------------------

//-----------------------------------------------------------------------------
// FlRdPie - Manda repintar el pie con la logica del estandar.
//
// CLAVE: hay que pasarle el objeto de la grilla (oGetDad, Private de la
// MATA410). Sin parametro, Ma410Rodap usa GetWndDefault(), que durante la
// edicion devuelve la ventana de la GRILLA y no el dialogo del pedido, que es
// el que tiene el Cargo para repintar: el pie quedaba en cero. El estandar
// mismo hace Ma410Rodap(o) en A410LinOk (MATV410A:1905).
//-----------------------------------------------------------------------------
Static Function FlRdPie()

	If !FindFunction('Ma410Rodap')
		Return .F.
	EndIf

	If Type('oGetDad') == 'O'
		Ma410Rodap(oGetDad)
	Else
		Ma410Rodap()
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// FlRdInte - Hay un pie interactivo que refrescar ?
//
// NO corre en generacion AUTOMATICA. El X3_VLDUSER de la grilla tambien se
// dispara cuando el sistema arma el 2do pedido de la venta futura (A468RemFut)
// o cualquier pedido por MsExecAuto. Ahi no hay pantalla, y Ma410Rodap trabaja
// sobre la ventana del pedido.
//-----------------------------------------------------------------------------
Static Function FlRdInte()

	If FWIsInCallStack('A468RemFut')
		Return .F.
	EndIf

	If Type('l410Auto') == 'L' .And. l410Auto
		Return .F.
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// FlRdVal - El importe que se muestra. Es el campo de la cabecera, tal cual.
//-----------------------------------------------------------------------------
Static Function FlRdVal()

	If Type('M->C5_FRETE') == 'N'
		Return M->C5_FRETE
	EndIf

Return 0

//-----------------------------------------------------------------------------
// FlRdLiv - El valor VIVO de un campo de la grilla: el memvar M->C6_xxx si
// existe -lo que se esta digitando- o, si no, lo que ya esta en aCols[n].
//-----------------------------------------------------------------------------
Static Function FlRdLiv(cxCpo, nxPos)

	Local xxVal := 0

	If Type('M->' + cxCpo) == 'N'
		xxVal := M->&(cxCpo)
	ElseIf nxPos <= Len(aCols[n])
		xxVal := aCols[n][nxPos]
	EndIf

Return xxVal

//-----------------------------------------------------------------------------
// FlRdDlg - El dialogo del pedido.
//
// Se resuelve PRIMERO por la grilla (oGetDad) y solo como respaldo por
// GetWndDefault(). Al volver de una consulta que abre su PROPIO dialogo,
// GetWndDefault() puede devolver la ventana equivocada: entonces FlRdYa() no
// encuentra el control, se re-crea donde no se ve, y el pie queda sin flete.
// Es el mismo criterio con el que el estandar llama a Ma410Rodap(oGetDad).
//-----------------------------------------------------------------------------
Static Function FlRdDlg()

	Local oxDlg := Nil

	If Type('oGetDad') == 'O' .And. ValType(oGetDad) == 'O' .And. ;
	   ValType(oGetDad:oWnd) == 'O'
		oxDlg := oGetDad:oWnd
	EndIf

	If ValType(oxDlg) != 'O'
		oxDlg := GetWndDefault()
	EndIf

	If ValType(oxDlg) != 'O'
		FlRdLog('No ubico la ventana: ni oGetDad ni GetWndDefault() dieron objeto.')
		Return Nil
	EndIf

	If ValType(oxDlg:Cargo) != 'B'
		oxDlg := oxDlg:oWnd
	EndIf

	If ValType(oxDlg) != 'O' .Or. ValType(oxDlg:Cargo) != 'B'
		FlRdLog('No ubico el dialogo del pedido (no tiene Cargo).')
		Return Nil
	EndIf

Return oxDlg

//-----------------------------------------------------------------------------
// FlRdYa - El flete YA esta dibujado en ESTE dialogo ?
//
// Se busca el objeto que guardamos DENTRO de los controles del dialogo actual,
// por identidad. No alcanza con preguntar si la Static tiene un objeto: al
// abrir un segundo pedido esa Static todavia apunta al control del dialogo
// anterior, y el pie nuevo quedaria sin flete.
//
// Tampoco sirve comparar posiciones: una vez creados los dos TSay, el hueco
// libre del pie cambia y FlRdPos devolveria otra columna.
//-----------------------------------------------------------------------------
Static Function FlRdYa(oxDlg)

	Local axCtrl := {}
	Local nxI    := 0

	If ValType(oxDlg) != 'O' .Or. ValType(oxSayFle) != 'O'
		Return .F.
	EndIf

	axCtrl := oxDlg:aControls

	If ValType(axCtrl) != 'A'
		Return .F.
	EndIf

	For nxI := 1 To Len(axCtrl)
		If ValType(axCtrl[nxI]) == 'O' .And. axCtrl[nxI] == oxSayFle
			Return .T.
		EndIf
	Next nxI

Return .F.

//-----------------------------------------------------------------------------
// FlRdPos - Donde poner el flete. Devuelve {nFila, nColumna} EN UNIDADES
// ADVPL, o {} si no entra.
//
// Se MIDE en pixeles reales -que es como vienen las propiedades de los
// controles- y se DIVIDE por FLR_ESC al final (ver OJO 2).
//
// La idea: el pie tiene dos filas de TSay. Se usa la de ARRIBA, que es la del
// cliente y los totales, y dentro de ella el hueco libre mas ancho.
//-----------------------------------------------------------------------------
Static Function FlRdPos(oxDlg)

	Local axCtrl := {}
	Local axFila := {}
	Local axHuec := {}
	Local nxI    := 0
	Local nxRow1 := 0
	Local nxRow2 := 0
	Local nxNec  := 0
	Local nxDer  := 0
	Local nxMejor:= 0
	Local nxPos  := 0
	Local oxCtrl

	If ValType(oxDlg) != 'O'
		Return {}
	EndIf

	axCtrl := oxDlg:aControls

	If ValType(axCtrl) != 'A' .Or. Len(axCtrl) == 0
		FlRdLog('El dialogo no tiene aControls.')
		Return {}
	EndIf

	// Lo que necesito, EN PIXELES REALES, para comparar contra los huecos
	nxNec := (FLR_LBL + FLR_ANCHO + FLR_MARGEN * 2) * FLR_ESC

	// Fila mas baja ocupada por un TSay = la del total '='
	For nxI := 1 To Len(axCtrl)
		oxCtrl := axCtrl[nxI]
		If FlRdSay(oxCtrl) .And. oxCtrl:nTop > nxRow2
			nxRow2 := oxCtrl:nTop
		EndIf
	Next nxI

	If nxRow2 == 0
		FlRdLog('No encontre ningun TSay en el dialogo. aControls=' + ;
		        cValToChar(Len(axCtrl)))
		Return {}
	EndIf

	// La fila de arriba: cliente, total, descuento
	For nxI := 1 To Len(axCtrl)
		oxCtrl := axCtrl[nxI]
		If FlRdSay(oxCtrl) .And. oxCtrl:nTop < nxRow2 .And. oxCtrl:nTop > nxRow1
			nxRow1 := oxCtrl:nTop
		EndIf
	Next nxI

	If nxRow1 == 0
		nxRow1 := nxRow2
	EndIf

	// Lo que ocupa esa fila, de izquierda a derecha
	For nxI := 1 To Len(axCtrl)
		oxCtrl := axCtrl[nxI]
		If FlRdSay(oxCtrl) .And. oxCtrl:nTop == nxRow1
			AAdd(axFila, {oxCtrl:nLeft, oxCtrl:nLeft + oxCtrl:nWidth})
		EndIf
	Next nxI

	If Len(axFila) == 0
		FlRdLog('La fila ' + cValToChar(nxRow1) + ' quedo vacia.')
		Return {}
	EndIf

	ASort(axFila, , , {|x, y| x[1] < y[1]})

	// Huecos libres entre control y control, mas el de la derecha del todo
	nxDer := axFila[1][2]

	For nxI := 2 To Len(axFila)
		If axFila[nxI][1] - nxDer > 0
			AAdd(axHuec, {nxDer, axFila[nxI][1] - nxDer})
		EndIf
		nxDer := Max(nxDer, axFila[nxI][2])
	Next nxI

	If FlRdAnc(oxDlg) > nxDer
		AAdd(axHuec, {nxDer, FlRdAnc(oxDlg) - nxDer})
	EndIf

	// El hueco mas ancho que alcance
	For nxI := 1 To Len(axHuec)
		If axHuec[nxI][2] >= nxNec .And. axHuec[nxI][2] > nxMejor
			nxMejor := axHuec[nxI][2]
			nxPos   := axHuec[nxI][1]
		EndIf
	Next nxI

	If nxMejor == 0
		Return {}
	EndIf

	// La fila de ABAJO -la del '='- sirve para el Total Bs, pero SOLO si en
	// esa misma columna no hay ningun control: no se pisa nada del pie.
	If nxRow2 > nxRow1 .And. FlRdLib(oxDlg, nxRow2, nxPos, nxNec)
		// Conversion a unidades AdvPL: es LA CLAVE de todo esto (ver OJO 2)
		Return { Int(nxRow1 / FLR_ESC), Int(nxPos / FLR_ESC) + FLR_MARGEN, ;
		         Int(nxRow2 / FLR_ESC) }
	EndIf

	// Conversion a unidades AdvPL: es LA CLAVE de todo esto (ver OJO 2)
Return { Int(nxRow1 / FLR_ESC), Int(nxPos / FLR_ESC) + FLR_MARGEN }

//-----------------------------------------------------------------------------
// FlRdTBs - EL TOTAL DEL PEDIDO EN BOLIVIANOS, con la cuenta de la FACTURA.
//
// POR QUE NO ALCANZA CON MULTIPLICAR EL TOTAL POR LA TASA
//
// El SIAT valida cada item asi:   subtotal = cantidad x precio unitario
// y el precio unitario viaja con 2 DECIMALES. Por eso MSD2460, al facturar,
// redondea el unitario a 2 y rehace el subtotal con ESE precio.
//
// El redondeo entonces NO pasa en el total, pasa en el UNITARIO, y la
// diferencia se multiplica por la cantidad:
//
//     20,65 x 12,07 = 249,2455  ->  249,25     (medio centavo arriba)
//     249,25 x 40   = 9.970,00                 (0,18 mas que 9.969,82)
//
// Asi que se calcula el DELTA renglon por renglon y se le suma al total
// convertido. Lo que no es mercaderia -seguro, gastos, descuento de cabecera-
// sigue el camino de siempre: el delta solo corrige lo que la factura rehace.
//
//     Total Bs = Round(total del pie x tasa, 2) + delta
//
// LA TASA ES LA DEL PEDIDO (M->C5_TXMOEDA), no la del dia. Es la misma que
// usa la facturacion, y es la que hace que este numero coincida DESPUES con
// la factura, el titulo y el asiento. Un pedido viejo que se factura hoy se
// cobra a la tasa con que se vendio.
//
// Pedido en bolivianos -moneda 1- o sin tasa: se devuelve el total tal cual,
// que ya esta en bolivianos.
//
// Es el MISMO numero que imprime PEDVEN en 'TOTAL PEDIDO Bs.'.
//-----------------------------------------------------------------------------
Static Function FlRdTBs()

	Local nxTasa   := 0
	Local nxMoeda  := 1
	Local nxTot    := 0
	Local nxDelta  := 0
	Local nxPosPrc := 0
	Local nxPosQtd := 0
	Local nxPosUni := 0
	Local nxPrcBs  := 0
	Local nxPrUni  := 0
	Local nxBruOr  := 0
	Local nxNetOr  := 0
	Local nxDesBs  := 0
	Local nxTotLn  := 0
	Local nxQtd    := 0
	Local nxUsado  := 0
	Local nxI      := 0

	nxTot := nxTotPie

	If Type('M->C5_MOEDA') == 'N'
		nxMoeda := M->C5_MOEDA
	EndIf

	If Type('M->C5_TXMOEDA') == 'N'
		nxTasa := M->C5_TXMOEDA
	EndIf

	If nxMoeda == 1 .Or. nxTasa <= 0
		Return nxTot
	EndIf

	If Type('aCols') == 'A' .And. Type('aHeader') == 'A'

		nxPosPrc := aScan(aHeader, {|x| AllTrim(x[2]) == 'C6_PRCVEN'})
		nxPosQtd := aScan(aHeader, {|x| AllTrim(x[2]) == 'C6_QTDVEN'})
		nxPosUni := aScan(aHeader, {|x| AllTrim(x[2]) == 'C6_PRUNIT'})
		nxUsado  := Len(aHeader) + 1

		If nxPosPrc > 0 .And. nxPosQtd > 0

			For nxI := 1 To Len(aCols)

				// Linea borrada: el flag del final de aCols
				If Len(aCols[nxI]) >= nxUsado .And. ;
				   ValType(aCols[nxI][nxUsado]) == 'L' .And. aCols[nxI][nxUsado]
					Loop
				EndIf

				If nxPosPrc > Len(aCols[nxI]) .Or. nxPosQtd > Len(aCols[nxI])
					Loop
				EndIf

				nxQtd   := aCols[nxI][nxPosQtd]
				nxPrcBs := aCols[nxI][nxPosPrc] * nxTasa
				nxPrUni := 0

				If nxPosUni > 0 .And. nxPosUni <= Len(aCols[nxI]) .And. ;
				   ValType(aCols[nxI][nxPosUni]) == 'N'
					nxPrUni := aCols[nxI][nxPosUni]
				EndIf

				// Con descuento de linea (C6_PRUNIT > C6_PRCVEN), la factura
				// (MATA468N + MSD2460) redondea a 2 dec. el precio de lista
				// y resta el descuento (bruto - neto). Sin descuento, igual que antes.
				If nxPrUni > 0 .And. nxPrUni > aCols[nxI][nxPosPrc]
					nxBruOr := Round(nxPrUni * nxTasa * nxQtd, 2)
					nxNetOr := Round(nxPrcBs * nxQtd, 2)
					nxDesBs := Round(nxBruOr - nxNetOr, 2)
					nxTotLn := Round(Round(Round(nxPrUni * nxTasa, 2) * nxQtd, 2) - nxDesBs, 2)
					nxDelta += Round(nxTotLn - nxNetOr, 2)
				Else
					// Se redondea el delta de CADA renglon: asi el ruido del punto
					// flotante no se arrastra de un renglon al siguiente.
					nxDelta += Round(Round(Round(nxPrcBs, 2) * nxQtd, 2) - ;
					                 Round(nxPrcBs * nxQtd, 2), 2)
				EndIf

			Next nxI

		EndIf

	EndIf

Return Round(Round(nxTot * nxTasa, 2) + nxDelta, 2)

//-----------------------------------------------------------------------------
// FlRdLib - El tramo [nxIni, nxIni + nxAnc] de la fila nxFila esta libre ?
//
// Todo en PIXELES REALES, que es como vienen las propiedades de los controles.
//-----------------------------------------------------------------------------
Static Function FlRdLib(oxDlg, nxFila, nxIni, nxAnc)

	Local axCtrl := {}
	Local nxI    := 0
	Local oxCtrl

	If ValType(oxDlg) != 'O'
		Return .F.
	EndIf

	axCtrl := oxDlg:aControls

	If ValType(axCtrl) != 'A'
		Return .F.
	EndIf

	For nxI := 1 To Len(axCtrl)
		oxCtrl := axCtrl[nxI]
		If FlRdSay(oxCtrl) .And. oxCtrl:nTop == nxFila
			If oxCtrl:nLeft < nxIni + nxAnc .And. ;
			   oxCtrl:nLeft + oxCtrl:nWidth > nxIni
				Return .F.
			EndIf
		EndIf
	Next nxI

Return .T.

//-----------------------------------------------------------------------------
// FlRdSay - El control es un TSay ?
//
// OJO A: oDlg:aControls NO es un arreglo de puros objetos. Puede traer Nil u
// otras cosas, y pedirle :ClassName() a eso revienta con "variable is not an
// object".
//
// OJO B: NO usar Type() sobre un objeto que esta en una variable LOCAL. Type()
// macro-compila la expresion y el macro NO VE los LOCAL: devolveria 'U'
// siempre. Por eso ValType().
//-----------------------------------------------------------------------------
Static Function FlRdSay(oxCtrl)

	If ValType(oxCtrl) != 'O'
		Return .F.
	EndIf

Return (Upper(AllTrim(oxCtrl:ClassName())) == 'TSAY')

//-----------------------------------------------------------------------------
// FlRdAnc - Ancho util del dialogo, en pixeles.
//-----------------------------------------------------------------------------
Static Function FlRdAnc(oxDlg)

	Local nxRet := 0

	If ValType(oxDlg) != 'O'
		Return 0
	EndIf

	nxRet := oxDlg:nClientWidth

	If ValType(nxRet) != 'N' .Or. nxRet <= 0
		nxRet := oxDlg:nWidth
	EndIf

Return IIf(ValType(nxRet) == 'N', nxRet, 0)

//-----------------------------------------------------------------------------
// FlRdLog - Diagnostico. Va a consola y al MISMO archivo que el resto del
// bloque, \system\PRFL_LOG.txt, asi queda todo junto cuando hay que revisar
// por que el pie no mostro nada.
//
// Se repite la rutina en vez de llamar a la de FLETEPV.prw porque alla es
// Static: hacerla publica solo para esto agregaria una dependencia de
// compilacion entre los dos fuentes a cambio de nada.
//-----------------------------------------------------------------------------
Static Function FlRdLog(cxMsg)

	Local cxArq := '\system\PRFL_LOG.txt'
	Local cxLin := ''
	Local nxHdl := 0

	ConOut('[FLRODAP] ' + cxMsg)

	cxLin := DToC(Date()) + ' ' + Time() + '  RODAPE  ' + ;
	         AllTrim(cUserName) + '  ' + cxMsg + CRLF

	If File(cxArq)
		nxHdl := FOpen(cxArq, 2)
		If nxHdl >= 0
			FSeek(nxHdl, 0, 2)
		EndIf
	Else
		nxHdl := FCreate(cxArq)
	EndIf

	If nxHdl >= 0
		FWrite(nxHdl, cxLin)
		FClose(nxHdl)
	EndIf

Return
