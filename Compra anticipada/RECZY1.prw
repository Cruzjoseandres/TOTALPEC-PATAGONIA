#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} RECZY1
Recomposicion de la tabla ZY1 de compra anticipada.

Rearma ZY1 desde los documentos que la originaron y, en modo correccion, la
deja igual a ellos. Es el "Refaz Saldos" del circuito: el mismo concepto que
MATA330 del estandar y que U_ANALISE.

POR QUE HACE FALTA
ZY1 se escribe en linea para que el control en el pedido sea instantaneo, pero
hay operaciones que ocurren por fuera del desarrollo y la pueden descuadrar: una
factura de entrada borrada o estornada, un despacho excluido, un pedido
modificado por una via que no pase por los puntos de entrada, la carga inicial
del circuito, o un error del propio desarrollo en cualquier version futura.

LA REGLA DE ORO: ESTA RUTINA TIENE QUE ESCRIBIR IGUAL QUE LOS PUNTOS DE ENTRADA
Lo que se reconstruye aca tiene que salir identico a lo que graban SD1100I -las
filas CF y FP- y U_CAGRVVF -las filas VF-. Si difiere en un solo campo, la
rutina va a reportar diferencias falsas para siempre y nadie va a volver a
confiar en ella. Cada funcion de armado dice de donde copio el criterio.

DE DONDE SALE CADA TIPO DE FILA

   CF y FP   de los DESPACHOS PREVISTOS: DBA con DBA_XTPDES='P' -> sus invoices
             en la DBB -> los items del documento de entrada en la SD1.
             Se recorre asi, desde el despacho y no barriendo la SD1, por dos
             razones: el alcance es chico por naturaleza -los previstos son
             pocos- y no depende de que exista el campo F1_HAWB, que SD1100I
             consulta con FieldPos porque puede no estar en el ambiente.
             El tipo sale del tipo de invoice: DBB_TIPONF='5' -> CF, resto -> FP.

   VF        de los PEDIDOS: SC5 con C5_XTPED='2' y C5_DOCGER='3' -> sus items
             en la SC6. El remito queda afuera por el DOCGER='3': lleva
             C5_XTPED='2' copiado pero DOCGER='2', y no genera filas.

EL COSTO CONGELADO NO SE PUEDE RECONSTRUIR
ZY1_CUSTUN de una fila VF es el costo previsto vigente EN EL MOMENTO DE LA
VENTA. No sale de ningun documento: es un dato historico que solo existe en esa
fila. Por eso la correccion NUNCA lo recalcula cuando la fila ya existe, ni
siquiera si tiene que corregirle la cantidad o el valor.

Si una fila VF falta por completo, no hay de donde sacar el costo de entonces y
se graba el vigente de hoy. Eso queda marcado en el log con la palabra
RECALCULADO, porque es el unico dato que la recomposicion no puede garantizar.

MODOS
   1  INFORME      lista las diferencias y no graba nada. Es el default.
   2  CORRECCION   aplica los cambios, dentro de una transaccion.

Conviene correr siempre primero en modo informe. Las filas que sobran se borran
y las que faltan se crean, asi que vale la pena mirar antes que se va a tocar.

@type user function
@author Etcheverry
@since 13/10/2026
@param nxModo, numeric, 1 informe (default) o 2 correccion
@param cxProd, caracter, acotar a un producto. Vacio = todos
@param cxHawb, caracter, acotar a un despacho previsto. Vacio = todos
@param cxEmp, caracter, empresa para RpcSetEnv. Solo si corre sin ambiente
@param cxFil, caracter, sucursal para RpcSetEnv
@return nil
/*/

//-- Posiciones de una fila esperada.
#DEFINE RZ_TIPO    1
#DEFINE RZ_PROD    2
#DEFINE RZ_FECHA   3
#DEFINE RZ_QUANT   4
#DEFINE RZ_VALOR   5
#DEFINE RZ_MOEDA   6
#DEFINE RZ_TXMOE   7
#DEFINE RZ_VLMOE1  8
#DEFINE RZ_LOCAL   9
#DEFINE RZ_DOC    10
#DEFINE RZ_SERIE  11
#DEFINE RZ_CLIFOR 12
#DEFINE RZ_LOJA   13
#DEFINE RZ_ITEMDO 14
#DEFINE RZ_DOCORI 15
#DEFINE RZ_LARGO  15

//-- Posiciones de una diferencia.
#DEFINE DF_ESTADO 1   //-- FALTA, SOBRA o DIFIERE
#DEFINE DF_ESP    2   //-- fila esperada, o Nil si sobra
#DEFINE DF_RECNO  3   //-- recno de la fila de ZY1, o 0 si falta
#DEFINE DF_DET    4   //-- que difiere, para el log
#DEFINE DF_LARGO  4

Static sxLog := {}

User Function RECZY1(nxModo, cxProd, cxHawb, cxEmp, cxFil)

	Local axEsp  := {}
	Local axAct  := {}
	Local axDif  := {}
	Local lxJob  := .F.

	//-- Se pregunta cuando NO vino un modo numerico, y no cuando PCount() es
	//-- cero. Si algun dia esta rutina se cuelga de un aRotina de browse,
	//-- Protheus la va a llamar con (cAlias, nReg, nOpc): PCount() daria 3, la
	//-- pregunta se saltearia y el modo quedaria con un alias de caracter
	//-- adentro. Mirar el tipo es lo unico que aguanta las dos formas de llamada.
	Local lxPide := ( ValType(nxModo) <> "N" )

	sxLog := {}

	//-- Modo job: sin ambiente abierto hay que armarlo.
	If ValType(cxEmp) == "C" .And. !Empty(cxEmp)
		lxJob := .T.
		RpcSetType(3)
		RpcSetEnv(cxEmp, IIf(ValType(cxFil) == "C" .And. !Empty(cxFil), cxFil, "01"))
	EndIf

	nxModo := IIf(ValType(nxModo) == "N" .And. nxModo == 2, 2, 1)
	cxProd := IIf(ValType(cxProd) == "C", AllTrim(cxProd), "")
	cxHawb := IIf(ValType(cxHawb) == "C", AllTrim(cxHawb), "")

	If !xAbreTab()
		If lxJob
			RpcClearEnv()
		Else
			Aviso("Recomposicion ZY1", "No se pudieron abrir las tablas del circuito.", {"Ok"}, 1)
		EndIf
		Return
	EndIf

	//-- Interactivo y sin modo informado: se preguntan el modo y el alcance.
	If !lxJob .And. lxPide
		If !xPregunta(@nxModo, @cxProd, @cxHawb)
			Return
		EndIf
	EndIf

	xLog("=========================================================")
	xLog("RECOMPOSICION ZY1 - " + DToC(dDataBase) + " " + Time())
	xLog("Modo     : " + IIf(nxModo == 2, "2 CORRECCION (graba)", "1 INFORME (no graba)"))
	xLog("Sucursal : " + xFilial("ZY1"))
	xLog("Producto : " + IIf(Empty(cxProd), "TODOS", cxProd))
	xLog("Despacho : " + IIf(Empty(cxHawb), "TODOS", cxHawb))
	xLog("=========================================================")

	axEsp := xCargaEsp(cxProd, cxHawb)
	axAct := xCargaAct(cxProd, cxHawb)

	xLog("Filas esperadas segun los documentos : " + cValToChar(Len(axEsp)))
	xLog("Filas que hay hoy en ZY1             : " + cValToChar(Len(axAct)))

	axDif := xCompara(axEsp, axAct)

	If Len(axDif) == 0
		xLog("")
		xLog("ZY1 esta cuadrada: no hay nada que corregir.")
	Else
		xDetalle(axDif)
		If nxModo == 2
			xAplica(axDif)
		Else
			xLog("")
			xLog("Modo INFORME: no se grabo nada. Para aplicarlo, correr en modo 2.")
		EndIf
	EndIf

	xCierra()

	If !lxJob
		xMuestra(Len(axDif), nxModo)
	EndIf

	If lxJob
		RpcClearEnv()
	EndIf

Return

/*/{Protheus.doc} xPregunta
Pide el modo y el alcance.

@type static function
@param nxModo, numeric, por referencia
@param cxProd, caracter, por referencia
@param cxHawb, caracter, por referencia
@return logical, .F. si se cancelo
/*/
Static Function xPregunta(nxModo, cxProd, cxHawb)

	Local axPar := {}
	Local lxOk  := .F.

	//-- Tipo 2 es combo y devuelve el INDICE elegido, asi que MV_PAR01 vale 1 o 2
	//-- y coincide con el numero de modo. Tipo 1 es un MsGet comun.
	AAdd(axPar, {2, "Modo", 1, {"1 - Informe, no graba", "2 - Correccion, graba"}, 80, "", .T.})
	AAdd(axPar, {1, "Producto", Space(TamSX3("ZY1_PROD")[1]), "", "", "SB1", "", 60, .F.})
	AAdd(axPar, {1, "Despacho previsto", Space(TamSX3("ZY1_DOCORI")[1]), "", "", "", "", 60, .F.})

	If !ParamBox(axPar, "Recomposicion de ZY1", , , , .T.)
		Return .F.
	EndIf

	nxModo := Val(cValToChar(MV_PAR01))
	cxProd := AllTrim(cValToChar(MV_PAR02))
	cxHawb := AllTrim(cValToChar(MV_PAR03))

	If nxModo == 2
		lxOk := MsgYesNo("Modo CORRECCION." + CRLF + CRLF + ;
			"Se van a BORRAR las filas de ZY1 que sobren y a CREAR las que " + ;
			"falten, segun los documentos." + CRLF + CRLF + ;
			"Conviene haber corrido antes el modo informe y mirado el detalle." + ;
			CRLF + CRLF + "Confirma?", "Recomposicion de ZY1")
	Else
		lxOk := .T.
	EndIf

Return lxOk

/*/{Protheus.doc} xCargaEsp
Arma las filas que DEBERIAN estar en ZY1, segun los documentos.

@type static function
@param cxProd, caracter, acotar a un producto
@param cxHawb, caracter, acotar a un despacho
@return array, filas esperadas
/*/
Static Function xCargaEsp(cxProd, cxHawb)

	Local axRet := {}

	xEspCFFP(@axRet, cxProd, cxHawb)

	//-- Las filas VF no cuelgan de ningun despacho -ZY1_DOCORI queda vacio-,
	//-- asi que acotar por despacho las deja deliberadamente afuera: no se
	//-- pueden comparar ni corregir dentro de ese alcance.
	If Empty(cxHawb)
		xEspVF(@axRet, cxProd)
	Else
		xLog("Alcance por despacho: las filas VF no se revisan.")
	EndIf

Return axRet

/*/{Protheus.doc} xEspCFFP
Arma las filas CF y FP recorriendo los despachos previstos.

Recorrido: DBA -> DBB (las invoices) -> SD1 (los items del documento).

El criterio de cada campo esta copiado de xGrabZY1() de SD1100I.prw. En
particular: el valor es SOLO D1_TOTAL -sin sumarle flete, seguro ni gastos,
porque esos importes vuelven en las filas FP de las invoices de gastos-, la
cantidad va en cero en las FP, y el costo unitario queda en cero.

@type static function
@param axRet, array, por referencia
@param cxProd, caracter, acotar a un producto
@param cxHawb, caracter, acotar a un despacho
@return nil
/*/
Static Function xEspCFFP(axRet, cxProd, cxHawb)

	Local axArea  := GetArea()
	Local cxFilBA := xFilial("DBA")
	Local cxFilBB := xFilial("DBB")
	Local cxTipo  := ""
	Local nxDesp  := 0
	Local nxTamHw := TamSX3("DBA_HAWB")[1]

	DBA->(dbSetOrder(1)) //-- DBA_FILIAL + DBA_HAWB

	If !Empty(cxHawb)
		If !DBA->(MsSeek(cxFilBA + PadR(cxHawb, nxTamHw)))
			xLog("AVISO: el despacho " + cxHawb + " no existe.")
			RestArea(axArea)
			Return
		EndIf
	Else
		DBA->(dbGoTop())
	EndIf

	While !DBA->(Eof()) .And. DBA->DBA_FILIAL == cxFilBA

		If !Empty(cxHawb) .And. AllTrim(DBA->DBA_HAWB) <> cxHawb
			Exit
		EndIf

		//-- Solo los previstos alimentan ZY1.
		If DBA->(FieldPos("DBA_XTPDES")) == 0 .Or. AllTrim(DBA->DBA_XTPDES) <> "P"
			DBA->(dbSkip())
			Loop
		EndIf

		nxDesp++

		DBB->(dbSetOrder(2)) //-- DBB_FILIAL + DBB_HAWB + DBB_ITEM
		DBB->(MsSeek(cxFilBB + DBA->DBA_HAWB))

		While !DBB->(Eof()) .And. DBB->(DBB_FILIAL + DBB_HAWB) == cxFilBB + DBA->DBA_HAWB

			//-- Una invoice sin documento no genero nada.
			If Empty(DBB->DBB_DOC)
				DBB->(dbSkip())
				Loop
			EndIf

			cxTipo := IIf(DBB->DBB_TIPONF == "5", "CF", "FP")

			xEspItems(@axRet, cxTipo, AllTrim(DBA->DBA_HAWB), cxProd, ;
				DBB->DBB_DOC, DBB->DBB_SERIE, DBB->DBB_FORNEC, DBB->DBB_LOJA)

			DBB->(dbSkip())

		EndDo

		If !Empty(cxHawb)
			Exit
		EndIf

		DBA->(dbSkip())

	EndDo

	xLog("Despachos previstos revisados        : " + cValToChar(nxDesp))

	RestArea(axArea)

Return

/*/{Protheus.doc} xEspItems
Agrega una fila esperada por cada item del documento de entrada de una invoice.

@type static function
@param axRet, array, por referencia
@param cxTipo, caracter, CF o FP
@param cxHawb, caracter, despacho de origen
@param cxProd, caracter, acotar a un producto
@param cxDoc, caracter, numero del documento
@param cxSerie, caracter, serie del documento
@param cxForn, caracter, proveedor
@param cxLoja, caracter, tienda del proveedor
@return nil
/*/
Static Function xEspItems(axRet, cxTipo, cxHawb, cxProd, cxDoc, cxSerie, cxForn, cxLoja)

	Local axArea  := SD1->(GetArea())
	Local axFila  := Nil
	Local cxFil   := xFilial("SD1")
	Local cxChave := ""
	Local nxMoeda := 1
	Local nxTxMoe := 1
	Local nxDec   := TamSX3("ZY1_VLMOE1")[2]

	cxChave := cxFil + cxDoc + cxSerie + cxForn + cxLoja

	//-- Moneda y cotizacion de la cabecera, igual que SD1100I.
	If Select("SF1") > 0
		SF1->(dbSetOrder(1)) //-- F1_FILIAL + F1_DOC + F1_SERIE + F1_FORNECE + F1_LOJA
		If SF1->(MsSeek(xFilial("SF1") + cxDoc + cxSerie + cxForn + cxLoja))
			nxMoeda := SF1->F1_MOEDA
			nxTxMoe := SF1->F1_TXMOEDA
		EndIf
	EndIf

	If nxMoeda <= 1 .Or. nxTxMoe <= 0
		nxMoeda := IIf(nxMoeda <= 0, 1, nxMoeda)
		nxTxMoe := 1
	EndIf

	SD1->(dbSetOrder(1)) //-- D1_FILIAL + D1_DOC + D1_SERIE + D1_FORNECE + D1_LOJA + D1_COD + D1_ITEM
	SD1->(MsSeek(cxChave))

	While !SD1->(Eof()) .And. ;
			SD1->(D1_FILIAL + D1_DOC + D1_SERIE + D1_FORNECE + D1_LOJA) == cxChave

		If !Empty(cxProd) .And. AllTrim(SD1->D1_COD) <> cxProd
			SD1->(dbSkip())
			Loop
		EndIf

		axFila := Array(RZ_LARGO)

		axFila[RZ_TIPO]   := cxTipo
		axFila[RZ_PROD]   := SD1->D1_COD
		axFila[RZ_FECHA]  := SD1->D1_EMISSAO
		axFila[RZ_QUANT]  := IIf(cxTipo == "CF", SD1->D1_QUANT, 0)
		axFila[RZ_VALOR]  := SD1->D1_TOTAL
		axFila[RZ_MOEDA]  := nxMoeda
		axFila[RZ_TXMOE]  := nxTxMoe
		axFila[RZ_VLMOE1] := Round(SD1->D1_TOTAL * nxTxMoe, nxDec)
		axFila[RZ_LOCAL]  := SD1->D1_LOCAL
		axFila[RZ_DOC]    := SD1->D1_DOC
		axFila[RZ_SERIE]  := SD1->D1_SERIE
		axFila[RZ_CLIFOR] := SD1->D1_FORNECE
		axFila[RZ_LOJA]   := SD1->D1_LOJA
		axFila[RZ_ITEMDO] := SD1->D1_ITEM
		axFila[RZ_DOCORI] := cxHawb

		AAdd(axRet, axFila)

		SD1->(dbSkip())

	EndDo

	RestArea(axArea)

Return

/*/{Protheus.doc} xEspVF
Arma las filas VF recorriendo los pedidos de compra anticipada.

El criterio de cada campo esta copiado de xGrabVF() de CAVLDPV.prw. En
particular: la cantidad va EN NEGATIVO, el valor es el de la VENTA -C6_VALOR-,
la serie queda vacia y el despacho de origen tambien, porque una venta consume
saldo del producto y no de una importacion en particular.

El filtro C5_DOCGER='3' deja afuera el remito, que lleva C5_XTPED='2' copiado
por A468RMFUT pero no genera filas.

Va por consulta y no por indice porque la SC5 no tiene ningun indice por
C5_XTPED: recorrerla entera por navegacion seria mucho mas caro.

@type static function
@param axRet, array, por referencia
@param cxProd, caracter, acotar a un producto
@return nil
/*/
Static Function xEspVF(axRet, cxProd)

	Local axArea  := GetArea()
	Local axFila  := Nil
	Local cxAlias := GetNextAlias()
	Local cxQry   := ""
	Local nxDec   := TamSX3("ZY1_VLMOE1")[2]
	Local nxMoeda := 1
	Local nxTxMoe := 1
	Local nxPed   := 0

	cxQry := "SELECT SC5.C5_NUM, SC5.C5_EMISSAO, SC5.C5_MOEDA, SC5.C5_TXMOEDA, "
	cxQry += "       SC5.C5_CLIENTE, SC5.C5_LOJACLI, "
	cxQry += "       SC6.C6_ITEM, SC6.C6_PRODUTO, SC6.C6_QTDVEN, SC6.C6_VALOR, SC6.C6_LOCAL "
	cxQry += "  FROM " + RetSqlName("SC6") + " SC6 "
	cxQry += " INNER JOIN " + RetSqlName("SC5") + " SC5 "
	cxQry += "    ON SC5.C5_FILIAL = '" + xFilial("SC5") + "' "
	cxQry += "   AND SC5.C5_NUM    = SC6.C6_NUM "
	cxQry += "   AND SC5.D_E_L_E_T_ = ' ' "
	cxQry += " WHERE SC6.D_E_L_E_T_ = ' ' "
	cxQry += "   AND SC6.C6_FILIAL = '" + xFilial("SC6") + "' "
	cxQry += "   AND SC5.C5_XTPED  = '2' "
	cxQry += "   AND SC5.C5_DOCGER = '3' "
	cxQry += "   AND SC6.C6_QTDVEN > 0 "

	If !Empty(cxProd)
		cxQry += "   AND SC6.C6_PRODUTO = '" + PadR(cxProd, TamSX3("C6_PRODUTO")[1]) + "' "
	EndIf

	cxQry += " ORDER BY SC5.C5_NUM, SC6.C6_ITEM "

	DbUseArea(.T., "TOPCONN", TcGenQry(,,cxQry), cxAlias, .F., .T.)

	While !(cxAlias)->(Eof())

		nxMoeda := (cxAlias)->C5_MOEDA
		nxTxMoe := (cxAlias)->C5_TXMOEDA

		If nxMoeda <= 1 .Or. nxTxMoe <= 0
			nxMoeda := IIf(nxMoeda <= 0, 1, nxMoeda)
			nxTxMoe := 1
		EndIf

		axFila := Array(RZ_LARGO)

		axFila[RZ_TIPO]   := "VF"
		axFila[RZ_PROD]   := (cxAlias)->C6_PRODUTO
		axFila[RZ_FECHA]  := SToD((cxAlias)->C5_EMISSAO)
		axFila[RZ_QUANT]  := -(cxAlias)->C6_QTDVEN
		axFila[RZ_VALOR]  := (cxAlias)->C6_VALOR
		axFila[RZ_MOEDA]  := nxMoeda
		axFila[RZ_TXMOE]  := nxTxMoe
		axFila[RZ_VLMOE1] := Round((cxAlias)->C6_VALOR * nxTxMoe, nxDec)
		axFila[RZ_LOCAL]  := (cxAlias)->C6_LOCAL
		axFila[RZ_DOC]    := (cxAlias)->C5_NUM
		axFila[RZ_SERIE]  := ""
		axFila[RZ_CLIFOR] := (cxAlias)->C5_CLIENTE
		axFila[RZ_LOJA]   := (cxAlias)->C5_LOJACLI
		axFila[RZ_ITEMDO] := (cxAlias)->C6_ITEM
		axFila[RZ_DOCORI] := ""

		AAdd(axRet, axFila)

		nxPed++

		(cxAlias)->(DbSkip())

	EndDo

	(cxAlias)->(DbCloseArea())

	xLog("Items de pedidos de venta revisados  : " + cValToChar(nxPed))

	RestArea(axArea)

Return

/*/{Protheus.doc} xCargaAct
Carga las filas que hay HOY en ZY1, dentro del alcance.

Se guarda el recno para poder corregir o borrar sin volver a buscar.

@type static function
@param cxProd, caracter, acotar a un producto
@param cxHawb, caracter, acotar a un despacho
@return array, {{ clave, tipo, quant, vlmoe1, prod, custun, recno }, ...}
/*/
Static Function xCargaAct(cxProd, cxHawb)

	Local axArea := GetArea()
	Local axRet  := {}

	ZY1->(dbSetOrder(1)) //-- ZY1_FILIAL + ZY1_PROD + ZY1_TIPO
	ZY1->(dbGoTop())

	While !ZY1->(Eof())

		Do Case
		Case ZY1->ZY1_FILIAL <> xFilial("ZY1")
		Case !Empty(cxProd) .And. AllTrim(ZY1->ZY1_PROD) <> cxProd
		Case !Empty(cxHawb) .And. AllTrim(ZY1->ZY1_DOCORI) <> cxHawb
		Case !Empty(cxHawb) .And. ZY1->ZY1_TIPO == "VF"
		Otherwise
			AAdd(axRet, {xClave(ZY1->ZY1_TIPO, ZY1->ZY1_DOC, ZY1->ZY1_SERIE, ZY1->ZY1_ITEMDO), ;
				ZY1->ZY1_TIPO, ZY1->ZY1_QUANT, ZY1->ZY1_VLMOE1, ;
				AllTrim(ZY1->ZY1_PROD), ZY1->ZY1_CUSTUN, ZY1->(Recno())})
		EndCase

		ZY1->(dbSkip())

	EndDo

	RestArea(axArea)

Return axRet

/*/{Protheus.doc} xCompara
Compara lo esperado contra lo que hay y devuelve las diferencias.

La clave es tipo + documento + serie + item. El TIPO entra en la clave a
proposito: el numero de un pedido de venta y el de una factura de entrada pueden
coincidir, y sin el tipo una fila VF podria aparearse con una CF.

@type static function
@param axEsp, array, filas esperadas
@param axAct, array, filas de ZY1
@return array, diferencias
/*/
Static Function xCompara(axEsp, axAct)

	Local axDif  := {}
	Local axUsad := {}
	Local cxClv  := ""
	Local cxDet  := ""
	Local nxI    := 0
	Local nxPos  := 0

	axUsad := Array(Len(axAct))
	aFill(axUsad, .F.)

	For nxI := 1 To Len(axEsp)

		cxClv := xClave(axEsp[nxI][RZ_TIPO], axEsp[nxI][RZ_DOC], ;
			axEsp[nxI][RZ_SERIE], axEsp[nxI][RZ_ITEMDO])

		nxPos := aScan(axAct, {|x| x[1] == cxClv})

		If nxPos == 0
			AAdd(axDif, {"FALTA", axEsp[nxI], 0, "no esta en ZY1"})
			Loop
		EndIf

		axUsad[nxPos] := .T.

		cxDet := ""

		If Round(axAct[nxPos][3], 4) <> Round(axEsp[nxI][RZ_QUANT], 4)
			cxDet += "cantidad ZY1=" + xNum(axAct[nxPos][3]) + ;
				" documento=" + xNum(axEsp[nxI][RZ_QUANT]) + "  "
		EndIf

		If Round(axAct[nxPos][4], 2) <> Round(axEsp[nxI][RZ_VLMOE1], 2)
			cxDet += "valor ZY1=" + xNum(axAct[nxPos][4]) + ;
				" documento=" + xNum(axEsp[nxI][RZ_VLMOE1]) + "  "
		EndIf

		If axAct[nxPos][5] <> AllTrim(axEsp[nxI][RZ_PROD])
			cxDet += "producto ZY1=" + axAct[nxPos][5] + ;
				" documento=" + AllTrim(axEsp[nxI][RZ_PROD]) + "  "
		EndIf

		If !Empty(cxDet)
			AAdd(axDif, {"DIFIERE", axEsp[nxI], axAct[nxPos][7], cxDet})
		EndIf

	Next nxI

	//-- Lo que quedo sin aparear en ZY1 no tiene documento que lo respalde.
	For nxI := 1 To Len(axAct)
		If !axUsad[nxI]
			AAdd(axDif, {"SOBRA", Nil, axAct[nxI][7], ;
				axAct[nxI][2] + " " + axAct[nxI][1] + " sin documento que la respalde"})
		EndIf
	Next nxI

Return axDif

/*/{Protheus.doc} xAplica
Aplica las diferencias sobre ZY1. Solo se llama en modo correccion.

Todo va en UNA transaccion: si algo falla, ZY1 queda como estaba. Una
recomposicion a medias seria peor que no haberla corrido.

@type static function
@param axDif, array, diferencias
@return nil
/*/
Static Function xAplica(axDif)

	Local nxI    := 0
	Local nxAlta := 0
	Local nxBaja := 0
	Local nxMod  := 0

	xLog("")
	xLog("--- APLICANDO ---")

	Begin Transaction

		For nxI := 1 To Len(axDif)

			Do Case

			Case axDif[nxI][DF_ESTADO] == "FALTA"
				xInserta(axDif[nxI][DF_ESP])
				nxAlta++

			Case axDif[nxI][DF_ESTADO] == "SOBRA"
				ZY1->(dbGoTo(axDif[nxI][DF_RECNO]))
				RecLock("ZY1", .F.)
				ZY1->(dbDelete())
				ZY1->(MsUnlock())
				nxBaja++

			Case axDif[nxI][DF_ESTADO] == "DIFIERE"
				ZY1->(dbGoTo(axDif[nxI][DF_RECNO]))
				xActualiza(axDif[nxI][DF_ESP])
				nxMod++

			EndCase

		Next nxI

	End Transaction

	xLog("Filas creadas     : " + cValToChar(nxAlta))
	xLog("Filas borradas    : " + cValToChar(nxBaja))
	xLog("Filas corregidas  : " + cValToChar(nxMod))

Return

/*/{Protheus.doc} xInserta
Crea una fila que falta.

El costo unitario de una fila VF que falta por completo NO se puede
reconstruir: era el costo vigente al momento de la venta y no sale de ningun
documento. Se graba el vigente de hoy y queda marcado RECALCULADO en el log.

@type static function
@param axFila, array, fila esperada
@return nil
/*/
Static Function xInserta(axFila)

	Local nxCusto := 0

	If axFila[RZ_TIPO] == "VF"
		nxCusto := U_CACOSTO(axFila[RZ_PROD], axFila[RZ_DOC])
		xLog("   RECALCULADO costo de " + axFila[RZ_TIPO] + " " + ;
			AllTrim(axFila[RZ_DOC]) + " item " + AllTrim(axFila[RZ_ITEMDO]) + ;
			" producto " + AllTrim(axFila[RZ_PROD]) + " -> " + xNum(nxCusto))
	EndIf

	RecLock("ZY1", .T.)
	xVuelca(axFila)
	ZY1->ZY1_CUSTUN := nxCusto
	ZY1->(MsUnlock())

Return

/*/{Protheus.doc} xActualiza
Corrige una fila que existe pero difiere.

NO SE TOCA ZY1_CUSTUN. En una fila VF es el costo previsto del momento de la
venta, un dato historico que solo vive ahi: corregirle la cantidad a una fila no
autoriza a reescribirle el costo con el de hoy. En las CF y FP vale cero y
xVuelca no lo escribe, asi que queda igual por el mismo camino.

@type static function
@param axFila, array, fila esperada
@return nil
/*/
Static Function xActualiza(axFila)

	RecLock("ZY1", .F.)
	xVuelca(axFila)
	ZY1->(MsUnlock())

Return

/*/{Protheus.doc} xVuelca
Escribe los campos de una fila esperada en el registro de ZY1 posicionado.

Deliberadamente NO escribe ZY1_CUSTUN: lo pone xInserta solo en el alta. Ver el
comentario de xActualiza.

@type static function
@param axFila, array, fila esperada
@return nil
/*/
Static Function xVuelca(axFila)

	ZY1->ZY1_FILIAL := xFilial("ZY1")
	ZY1->ZY1_PROD   := axFila[RZ_PROD]
	ZY1->ZY1_TIPO   := axFila[RZ_TIPO]
	ZY1->ZY1_DATA   := axFila[RZ_FECHA]
	ZY1->ZY1_QUANT  := axFila[RZ_QUANT]
	ZY1->ZY1_VALOR  := axFila[RZ_VALOR]
	ZY1->ZY1_MOEDA  := axFila[RZ_MOEDA]
	ZY1->ZY1_TXMOED := axFila[RZ_TXMOE]
	ZY1->ZY1_VLMOE1 := axFila[RZ_VLMOE1]
	ZY1->ZY1_LOCAL  := axFila[RZ_LOCAL]
	ZY1->ZY1_DOC    := axFila[RZ_DOC]
	ZY1->ZY1_SERIE  := axFila[RZ_SERIE]
	ZY1->ZY1_CLIFOR := axFila[RZ_CLIFOR]
	ZY1->ZY1_LOJA   := axFila[RZ_LOJA]
	ZY1->ZY1_ITEMDO := axFila[RZ_ITEMDO]
	ZY1->ZY1_DOCORI := axFila[RZ_DOCORI]
	ZY1->ZY1_USER   := RetCodUsr()
	ZY1->ZY1_DTGRV  := dDataBase

Return

/*/{Protheus.doc} xDetalle
Escribe el detalle de las diferencias en el log.

@type static function
@param axDif, array, diferencias
@return nil
/*/
Static Function xDetalle(axDif)

	Local axFila := Nil
	Local nxI    := 0

	xLog("")
	xLog("--- DIFERENCIAS (" + cValToChar(Len(axDif)) + ") ---")

	For nxI := 1 To Len(axDif)

		axFila := axDif[nxI][DF_ESP]

		If axFila <> Nil
			xLog(PadR(axDif[nxI][DF_ESTADO], 9) + ;
				PadR(axFila[RZ_TIPO], 3) + ;
				PadR(AllTrim(axFila[RZ_PROD]), 16) + ;
				"doc " + PadR(AllTrim(axFila[RZ_DOC]), 10) + ;
				"it " + PadR(AllTrim(axFila[RZ_ITEMDO]), 5) + ;
				axDif[nxI][DF_DET])
		Else
			xLog(PadR(axDif[nxI][DF_ESTADO], 9) + axDif[nxI][DF_DET])
		EndIf

	Next nxI

Return

/*/{Protheus.doc} xMuestra
Muestra el resultado en pantalla, en modo interactivo.

@type static function
@param nxDif, numeric, cantidad de diferencias
@param nxModo, numeric, modo con el que corrio
@return nil
/*/
Static Function xMuestra(nxDif, nxModo)

	Local cxMsg := ""

	If nxDif == 0
		Aviso("Recomposicion ZY1", ;
			"ZY1 esta cuadrada con los documentos: no hay nada que corregir." + ;
			CRLF + CRLF + "El detalle quedo en " + xArqLog(), {"Ok"}, 3)
		Return
	EndIf

	cxMsg := "Se encontraron " + cValToChar(nxDif) + " diferencias." + CRLF + CRLF

	If nxModo == 2
		cxMsg += "Ya se aplicaron: ZY1 quedo igual a los documentos."
	Else
		cxMsg += "NO se grabo nada. Para aplicarlas, volver a correr en modo 2."
	EndIf

	cxMsg += CRLF + CRLF + "El detalle fila por fila quedo en " + xArqLog()

	Aviso("Recomposicion ZY1", cxMsg, {"Ok"}, IIf(nxModo == 2, 3, 2))

Return

/*/{Protheus.doc} xAbreTab
Abre las tablas que hace falta y avisa si falta alguna.

@type static function
@return logical, .T. si estan todas
/*/
Static Function xAbreTab()

	Local axTab := {"ZY1", "DBA", "DBB", "SD1", "SF1", "SC5", "SC6"}
	Local lxRet := .T.
	Local nxI   := 0

	For nxI := 1 To Len(axTab)
		If Select(axTab[nxI]) == 0 .And. !ChkFile(axTab[nxI], .F.)
			lxRet := .F.
		EndIf
	Next nxI

Return lxRet

/*/{Protheus.doc} xClave
Arma la clave de apareo de una fila.

@type static function
@param cxTipo, caracter, tipo de movimiento
@param cxDoc, caracter, documento
@param cxSerie, caracter, serie
@param cxItem, caracter, item
@return caracter, clave
/*/
Static Function xClave(cxTipo, cxDoc, cxSerie, cxItem)
Return AllTrim(cxTipo) + "|" + AllTrim(cxDoc) + "|" + AllTrim(cxSerie) + "|" + AllTrim(cxItem)

/*/{Protheus.doc} xNum
Formatea un numero para el log.

@type static function
@param nxVal, numeric, valor
@return caracter, valor sin relleno
/*/
Static Function xNum(nxVal)
Return AllTrim(cValToChar(Round(nxVal, 4)))

/*/{Protheus.doc} xArqLog
Devuelve el nombre del archivo de log.

@type static function
@return caracter, ruta del log
/*/
Static Function xArqLog()
Return "\system\RECZY1_LOG.txt"

/*/{Protheus.doc} xLog
Agrega una linea al log en memoria y la manda al ConOut.

El ConOut sirve cuando corre como job, donde no hay pantalla que mirar.

@type static function
@param cxTexto, caracter, linea
@return nil
/*/
Static Function xLog(cxTexto)

	AAdd(sxLog, cxTexto)
	ConOut("[RECZY1] " + cxTexto)

Return

/*/{Protheus.doc} xCierra
Vuelca el log a disco.

Se abre en modo agregar: los informes anteriores no se pisan, porque lo que uno
quiere saber cuando ZY1 se descuadro es que decia la corrida anterior.

@type static function
@return nil
/*/
Static Function xCierra()

	Local nxHdl := 0
	Local nxI   := 0

	If File(xArqLog())
		nxHdl := FOpen(xArqLog(), 1)
		If nxHdl >= 0
			FSeek(nxHdl, 0, 2)
		EndIf
	Else
		nxHdl := FCreate(xArqLog())
	EndIf

	If nxHdl < 0
		ConOut("[RECZY1] no se pudo abrir " + xArqLog())
		Return
	EndIf

	For nxI := 1 To Len(sxLog)
		FWrite(nxHdl, sxLog[nxI] + Chr(13) + Chr(10))
	Next nxI

	FWrite(nxHdl, Chr(13) + Chr(10))
	FClose(nxHdl)

Return
