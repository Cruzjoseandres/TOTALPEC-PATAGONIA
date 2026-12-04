#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} CAPLANI
Planilla de compra anticipada: saldo, comparativo previsto vs real y movimientos.

Genera UN libro con tres hojas, porque son tres preguntas distintas y quien
abre el archivo normalmente quiere mas de una:

   1  SALDO Y COSTO       lo operativo, lo que se consulta todos los dias:
                          cuanto queda por vender de cada producto y a que
                          costo previsto. Sale de ZY1.

   2  PREVISTO VS REAL    lo analitico, despues del hecho: que pense que me iba
                          a costar esta importacion y que me costo. Sale de los
                          documentos de entrada de los dos despachos.

   3  MOVIMIENTOS ZY1     el detalle fila por fila, que es lo que explica los
                          numeros de la hoja 1 cuando no dan lo esperado.

POR QUE LA HOJA 2 NO SALE DE ZY1
El lado previsto podria sacarse de las filas CF y FP, que son copias de los
items del documento. Se calcula de la SD1 igual que el lado real, a proposito:
asi los dos lados se miden con la misma regla y el comparativo no depende de que
ZY1 este cuadrada. Verificar ZY1 es trabajo de U_RECZY1, no de un reporte de
costos; si el reporte leyera ZY1 de un lado y la SD1 del otro, una descuadratura
de ZY1 se leeria como una diferencia de costo y mandaria a buscar al lugar
equivocado.

TODO SE CONVIERTE A MONEDA 1
Los importes de los documentos vienen en su moneda. Sumar valores de monedas
distintas no da nada, asi que todo se multiplica por la cotizacion de la
cabecera, con la misma normalizacion que usan SD1100I y U_CAGRVVF: moneda 1 o
cotizacion no valida se tratan como cotizacion 1.

@type user function
@author Etcheverry
@since 13/10/2026
@return nil
/*/

#DEFINE CA_HJ1 "Saldo y costo"
#DEFINE CA_HJ2 "Previsto vs real"
#DEFINE CA_HJ3 "Movimientos ZY1"

//-- Cache del despacho real por previsto. Sin esto xHawbReal() dispararia una
//-- consulta por cada fila del comparativo, y las filas son producto x despacho.
Static sxReal := {}

User Function CAPLANI()

	Local cxArq  := ""
	Local cxHawb := ""
	Local cxProd := ""
	Local nxFila := 0
	Local oxExc  := Nil

	If Select("ZY1") == 0 .And. !ChkFile("ZY1", .F.)
		Aviso("Compra anticipada", ;
		      "No se pudo abrir la tabla ZY1. Corra primero el instalador del " + ;
		      "diccionario.", {"Ok"}, 1)
		Return
	EndIf

	If !xPregunta(@cxProd, @cxHawb)
		Return
	EndIf

	cxArq := GetTempPath() + "CAPLANI.xml"

	oxExc := FWMSExcel():New()

	//-- El cache del despacho real se limpia en cada corrida: si se genero un
	//-- real desde la ultima vez, el de la corrida anterior ya no sirve.
	sxReal := {}

	MsgRun("Armando la planilla...", "Compra anticipada", {|| ;
	       nxFila := xHojaSaldo(oxExc, cxProd), ;
	       nxFila += xHojaComp(oxExc, cxProd, cxHawb), ;
	       nxFila += xHojaMovim(oxExc, cxProd, cxHawb) })

	If nxFila == 0
		Aviso("Compra anticipada", ;
		      "No hay datos para el alcance pedido." + CRLF + CRLF + ;
		      "Si el circuito es nuevo, recuerde que las filas de ZY1 se escriben " + ;
		      "al GENERAR los documentos de entrada del despacho previsto, no al " + ;
		      "cargarlo.", {"Ok"}, 2)
		Return
	EndIf

	oxExc:Activate()
	oxExc:GetXMLFile(cxArq)

	xAbrePlan(cxArq, nxFila)

Return

/*/{Protheus.doc} xPregunta
Pide el alcance.

@type static function
@param cxProd, caracter, por referencia
@param cxHawb, caracter, por referencia
@return logical, .F. si se cancelo
/*/
Static Function xPregunta(cxProd, cxHawb)

	Local axPar := {}

	AAdd(axPar, {1, "Producto", Space(TamSX3("ZY1_PROD")[1]), "", "", "SB1", "", 60, .F.})
	AAdd(axPar, {1, "Despacho previsto", Space(TamSX3("ZY1_DOCORI")[1]), "", "", "", "", 60, .F.})

	If !ParamBox(axPar, "Planilla de compra anticipada", , , , .T.)
		Return .F.
	EndIf

	cxProd := AllTrim(MV_PAR01)
	cxHawb := AllTrim(MV_PAR02)

Return .T.

/*/{Protheus.doc} xHojaSaldo
Hoja 1: saldo y costo previsto vigente por producto, desde ZY1.

El saldo es la suma de ZY1_QUANT -la CF suma, la VF resta- y el costo es
(valor CF + valor FP) dividido la cantidad CF. Mismo calculo que U_CADETZY, pero
agrupado de una sola pasada para todos los productos en vez de producto por
producto.

@type static function
@param oxExc, object, libro
@param cxProd, caracter, acotar a un producto
@return numeric, filas escritas
/*/
Static Function xHojaSaldo(oxExc, cxProd)

	Local cxAlias := GetNextAlias()
	Local cxQry   := ""
	Local nxCant  := 0
	Local nxCosto := 0
	Local nxFilas := 0

	cxQry := "SELECT ZY1_PROD, "
	cxQry += "       SUM(CASE WHEN ZY1_TIPO = 'CF' THEN ZY1_QUANT ELSE 0 END)   CANT_CF, "
	cxQry += "       SUM(CASE WHEN ZY1_TIPO = 'VF' THEN -ZY1_QUANT ELSE 0 END)  CANT_VF, "
	cxQry += "       SUM(ZY1_QUANT)                                             SALDO, "
	cxQry += "       SUM(CASE WHEN ZY1_TIPO = 'CF' THEN ZY1_VLMOE1 ELSE 0 END)  VAL_CF, "
	cxQry += "       SUM(CASE WHEN ZY1_TIPO = 'FP' THEN ZY1_VLMOE1 ELSE 0 END)  VAL_FP "
	cxQry += "  FROM " + RetSqlName("ZY1") + " "
	cxQry += " WHERE D_E_L_E_T_ = ' ' "
	cxQry += "   AND ZY1_FILIAL = '" + xFilial("ZY1") + "' "

	If !Empty(cxProd)
		cxQry += "   AND ZY1_PROD = '" + PadR(cxProd, TamSX3("ZY1_PROD")[1]) + "' "
	EndIf

	cxQry += " GROUP BY ZY1_PROD "
	cxQry += " ORDER BY ZY1_PROD "

	DbUseArea(.T., "TOPCONN", TcGenQry(,,cxQry), cxAlias, .F., .T.)

	oxExc:AddworkSheet(CA_HJ1)
	oxExc:AddTable(CA_HJ1, "Saldo por producto")
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "PRODUCTO", 1)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "DESCRIPCION", 1)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "UM", 1)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "CANT_COMPRADA", 3)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "CANT_VENDIDA", 3)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "SALDO", 3)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "VAL_MERCADERIA", 3)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "VAL_GASTOS", 3)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "VAL_TOTAL", 3)
	oxExc:AddColumn(CA_HJ1, "Saldo por producto", "COSTO_UNITARIO", 3)

	While !(cxAlias)->(Eof())

		nxCant  := (cxAlias)->CANT_CF
		nxCosto := 0

		If nxCant <> 0
			nxCosto := Round(((cxAlias)->VAL_CF + (cxAlias)->VAL_FP) / nxCant, 6)
		EndIf

		oxExc:AddRow(CA_HJ1, "Saldo por producto", { ;
		     (cxAlias)->ZY1_PROD, ;
		     xDescProd((cxAlias)->ZY1_PROD), ;
		     xUmProd((cxAlias)->ZY1_PROD), ;
		     (cxAlias)->CANT_CF, ;
		     (cxAlias)->CANT_VF, ;
		     (cxAlias)->SALDO, ;
		     (cxAlias)->VAL_CF, ;
		     (cxAlias)->VAL_FP, ;
		     (cxAlias)->VAL_CF + (cxAlias)->VAL_FP, ;
		     nxCosto })

		nxFilas++

		(cxAlias)->(DbSkip())

	EndDo

	(cxAlias)->(DbCloseArea())

Return nxFilas

/*/{Protheus.doc} xHojaComp
Hoja 2: comparativo previsto vs real, por despacho y producto.

Los dos lados salen de los documentos de entrada, con la misma consulta y un
marcador de lado: 'P' para los despachos previstos y 'R' para los reales, estos
ultimos agrupados por el previsto al que apuntan -DBA_XDESPV-. Despues se
aparean en memoria por despacho + producto.

Un producto puede aparecer de un solo lado: si el previsto lo traia y el real no
-o al revez-, la fila sale igual, con el otro lado en cero. Son justamente las
diferencias que interesan.

@type static function
@param oxExc, object, libro
@param cxProd, caracter, acotar a un producto
@param cxHawb, caracter, acotar a un despacho previsto
@return numeric, filas escritas
/*/
Static Function xHojaComp(oxExc, cxProd, cxHawb)

	Local axDat   := {}
	Local cxAlias := GetNextAlias()
	Local cxQry   := ""
	Local nxDifC  := 0
	Local nxDifV  := 0
	Local nxFilas := 0
	Local nxI     := 0
	Local nxPos   := 0
	Local nxCtoP  := 0
	Local nxCtoR  := 0

	cxQry := xQryLado("P", cxProd, cxHawb)
	cxQry += " UNION ALL "
	cxQry += xQryLado("R", cxProd, cxHawb)
	cxQry += " ORDER BY 2, 3, 1 "

	DbUseArea(.T., "TOPCONN", TcGenQry(,,cxQry), cxAlias, .F., .T.)

	//-- Se aparea en memoria: {hawb, producto, cantP, valP, cantR, valR}
	While !(cxAlias)->(Eof())

		nxPos := aScan(axDat, {|x| x[1] == (cxAlias)->HAWB .And. x[2] == (cxAlias)->PROD})

		If nxPos == 0
			AAdd(axDat, {(cxAlias)->HAWB, (cxAlias)->PROD, 0, 0, 0, 0})
			nxPos := Len(axDat)
		EndIf

		If (cxAlias)->LADO == "P"
			axDat[nxPos][3] := (cxAlias)->CANT
			axDat[nxPos][4] := (cxAlias)->VALOR
		Else
			axDat[nxPos][5] := (cxAlias)->CANT
			axDat[nxPos][6] := (cxAlias)->VALOR
		EndIf

		(cxAlias)->(DbSkip())

	EndDo

	(cxAlias)->(DbCloseArea())

	oxExc:AddworkSheet(CA_HJ2)
	oxExc:AddTable(CA_HJ2, "Comparativo")
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DESPACHO_PREVISTO", 1)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DESPACHO_REAL", 1)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "PRODUCTO", 1)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DESCRIPCION", 1)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "CANT_PREVISTA", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "CANT_REAL", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DIF_CANT", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "VALOR_PREVISTO", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "VALOR_REAL", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DIF_VALOR", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DIF_VALOR_PCT", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "COSTO_UNIT_PREVISTO", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "COSTO_UNIT_REAL", 3)
	oxExc:AddColumn(CA_HJ2, "Comparativo", "DIF_COSTO_UNIT", 3)

	For nxI := 1 To Len(axDat)

		nxDifC := axDat[nxI][5] - axDat[nxI][3]
		nxDifV := axDat[nxI][6] - axDat[nxI][4]

		nxCtoP := IIf(axDat[nxI][3] <> 0, Round(axDat[nxI][4] / axDat[nxI][3], 6), 0)
		nxCtoR := IIf(axDat[nxI][5] <> 0, Round(axDat[nxI][6] / axDat[nxI][5], 6), 0)

		oxExc:AddRow(CA_HJ2, "Comparativo", { ;
		     axDat[nxI][1], ;
		     xHawbReal(axDat[nxI][1]), ;
		     axDat[nxI][2], ;
		     xDescProd(axDat[nxI][2]), ;
		     axDat[nxI][3], ;
		     axDat[nxI][5], ;
		     nxDifC, ;
		     axDat[nxI][4], ;
		     axDat[nxI][6], ;
		     nxDifV, ;
		     IIf(axDat[nxI][4] <> 0, Round(nxDifV / axDat[nxI][4] * 100, 2), 0), ;
		     nxCtoP, ;
		     nxCtoR, ;
		     Round(nxCtoR - nxCtoP, 6) })

		nxFilas++

	Next nxI

Return nxFilas

/*/{Protheus.doc} xQryLado
Arma media consulta del comparativo: el lado previsto o el lado real.

Las dos mitades tienen la MISMA forma a proposito, asi los dos lados se miden
con la misma regla. Lo unico que cambia es que despacho se toma y por que campo
se agrupa:

   lado P   los despachos con DBA_XTPDES='P', agrupados por su propio HAWB
   lado R   los despachos con DBA_XTPDES='R' y vinculo cargado, agrupados por el
            HAWB del previsto al que apuntan -DBA_XDESPV-

La cantidad se cuenta SOLO de la invoice FOB -DBB_TIPONF='5'-: es la unica que
trae mercaderia. Las demas son gastos y aportan valor, no cantidad; si se
sumaran sus cantidades, el costo unitario saldria dividido por un numero que no
existe.

@type static function
@param cxLado, caracter, P o R
@param cxProd, caracter, acotar a un producto
@param cxHawb, caracter, acotar a un despacho previsto
@return caracter, la consulta
/*/
Static Function xQryLado(cxLado, cxProd, cxHawb)

	Local cxQry := ""
	Local cxAgr := IIf(cxLado == "P", "DBA.DBA_HAWB", "DBA.DBA_XDESPV")
	Local cxTxM := "CASE WHEN SF1.F1_MOEDA <= 1 OR SF1.F1_TXMOEDA <= 0 THEN 1 ELSE SF1.F1_TXMOEDA END"

	cxQry += "SELECT '" + cxLado + "' LADO, " + cxAgr + " HAWB, SD1.D1_COD PROD, "
	cxQry += "       SUM(CASE WHEN DBB.DBB_TIPONF = '5' THEN SD1.D1_QUANT ELSE 0 END) CANT, "
	cxQry += "       SUM(SD1.D1_TOTAL * (" + cxTxM + "))                              VALOR "
	cxQry += "  FROM " + RetSqlName("DBA") + " DBA "
	cxQry += " INNER JOIN " + RetSqlName("DBB") + " DBB "
	cxQry += "    ON DBB.DBB_FILIAL = '" + xFilial("DBB") + "' "
	cxQry += "   AND DBB.DBB_HAWB   = DBA.DBA_HAWB "
	cxQry += "   AND DBB.D_E_L_E_T_ = ' ' "
	cxQry += " INNER JOIN " + RetSqlName("SD1") + " SD1 "
	cxQry += "    ON SD1.D1_FILIAL  = '" + xFilial("SD1") + "' "
	cxQry += "   AND SD1.D1_DOC     = DBB.DBB_DOC "
	cxQry += "   AND SD1.D1_SERIE   = DBB.DBB_SERIE "
	cxQry += "   AND SD1.D1_FORNECE = DBB.DBB_FORNEC "
	cxQry += "   AND SD1.D1_LOJA    = DBB.DBB_LOJA "
	cxQry += "   AND SD1.D_E_L_E_T_ = ' ' "
	cxQry += " INNER JOIN " + RetSqlName("SF1") + " SF1 "
	cxQry += "    ON SF1.F1_FILIAL  = '" + xFilial("SF1") + "' "
	cxQry += "   AND SF1.F1_DOC     = SD1.D1_DOC "
	cxQry += "   AND SF1.F1_SERIE   = SD1.D1_SERIE "
	cxQry += "   AND SF1.F1_FORNECE = SD1.D1_FORNECE "
	cxQry += "   AND SF1.F1_LOJA    = SD1.D1_LOJA "
	cxQry += "   AND SF1.D_E_L_E_T_ = ' ' "
	cxQry += " WHERE DBA.D_E_L_E_T_ = ' ' "
	cxQry += "   AND DBA.DBA_FILIAL = '" + xFilial("DBA") + "' "

	If cxLado == "P"
		cxQry += "   AND DBA.DBA_XTPDES = 'P' "
	Else
		cxQry += "   AND DBA.DBA_XTPDES = 'R' "
		cxQry += "   AND DBA.DBA_XDESPV <> ' ' "
	EndIf

	If !Empty(cxProd)
		cxQry += "   AND SD1.D1_COD = '" + PadR(cxProd, TamSX3("D1_COD")[1]) + "' "
	EndIf

	If !Empty(cxHawb)
		cxQry += "   AND " + cxAgr + " = '" + PadR(cxHawb, TamSX3("DBA_HAWB")[1]) + "' "
	EndIf

	cxQry += " GROUP BY " + cxAgr + ", SD1.D1_COD "

Return cxQry

/*/{Protheus.doc} xHojaMovim
Hoja 3: el detalle de ZY1, fila por fila.

Es la hoja que explica las otras dos cuando los numeros no dan lo esperado: cada
fila apunta a su documento de origen, asi que se puede ir a verlo.

@type static function
@param oxExc, object, libro
@param cxProd, caracter, acotar a un producto
@param cxHawb, caracter, acotar a un despacho
@return numeric, filas escritas
/*/
Static Function xHojaMovim(oxExc, cxProd, cxHawb)

	Local cxAlias := GetNextAlias()
	Local cxQry   := ""
	Local nxFilas := 0

	cxQry := "SELECT ZY1_TIPO, ZY1_PROD, ZY1_DATA, ZY1_QUANT, ZY1_VALOR, "
	cxQry += "       ZY1_MOEDA, ZY1_TXMOED, ZY1_VLMOE1, ZY1_CUSTUN, ZY1_LOCAL, "
	cxQry += "       ZY1_DOC, ZY1_SERIE, ZY1_ITEMDO, ZY1_CLIFOR, ZY1_LOJA, "
	cxQry += "       ZY1_DOCORI, ZY1_USER, ZY1_DTGRV "
	cxQry += "  FROM " + RetSqlName("ZY1") + " "
	cxQry += " WHERE D_E_L_E_T_ = ' ' "
	cxQry += "   AND ZY1_FILIAL = '" + xFilial("ZY1") + "' "

	If !Empty(cxProd)
		cxQry += "   AND ZY1_PROD = '" + PadR(cxProd, TamSX3("ZY1_PROD")[1]) + "' "
	EndIf

	If !Empty(cxHawb)
		cxQry += "   AND ZY1_DOCORI = '" + PadR(cxHawb, TamSX3("ZY1_DOCORI")[1]) + "' "
	EndIf

	cxQry += " ORDER BY ZY1_PROD, ZY1_DATA, ZY1_TIPO, ZY1_DOC, ZY1_ITEMDO "

	DbUseArea(.T., "TOPCONN", TcGenQry(,,cxQry), cxAlias, .F., .T.)

	oxExc:AddworkSheet(CA_HJ3)
	oxExc:AddTable(CA_HJ3, "Movimientos")
	oxExc:AddColumn(CA_HJ3, "Movimientos", "TIPO", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "PRODUCTO", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "DESCRIPCION", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "FECHA", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "CANTIDAD", 3)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "VALOR", 3)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "MONEDA", 3)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "COTIZACION", 3)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "VALOR_MONEDA_1", 3)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "COSTO_UNIT_CONGELADO", 3)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "ALMACEN", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "DOCUMENTO", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "SERIE", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "ITEM", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "CLI_PROV", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "TIENDA", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "DESPACHO_ORIGEN", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "USUARIO", 1)
	oxExc:AddColumn(CA_HJ3, "Movimientos", "GRABADO", 1)

	While !(cxAlias)->(Eof())

		oxExc:AddRow(CA_HJ3, "Movimientos", { ;
		     (cxAlias)->ZY1_TIPO, ;
		     (cxAlias)->ZY1_PROD, ;
		     xDescProd((cxAlias)->ZY1_PROD), ;
		     xFecha((cxAlias)->ZY1_DATA), ;
		     (cxAlias)->ZY1_QUANT, ;
		     (cxAlias)->ZY1_VALOR, ;
		     (cxAlias)->ZY1_MOEDA, ;
		     (cxAlias)->ZY1_TXMOED, ;
		     (cxAlias)->ZY1_VLMOE1, ;
		     (cxAlias)->ZY1_CUSTUN, ;
		     (cxAlias)->ZY1_LOCAL, ;
		     (cxAlias)->ZY1_DOC, ;
		     (cxAlias)->ZY1_SERIE, ;
		     (cxAlias)->ZY1_ITEMDO, ;
		     (cxAlias)->ZY1_CLIFOR, ;
		     (cxAlias)->ZY1_LOJA, ;
		     (cxAlias)->ZY1_DOCORI, ;
		     (cxAlias)->ZY1_USER, ;
		     xFecha((cxAlias)->ZY1_DTGRV) })

		nxFilas++

		(cxAlias)->(DbSkip())

	EndDo

	(cxAlias)->(DbCloseArea())

Return nxFilas

/*/{Protheus.doc} xAbrePlan
Abre la planilla y, si no puede, dice donde quedo el archivo.

MsExcel() es un objeto de automatizacion de Windows: en el SmartClient de macOS
no abre nada. El archivo SE GENERA IGUAL, asi que lo que no hay que hacer es
dejar al usuario pensando que el reporte fallo. Por eso la ruta se informa
siempre.

El intento va protegido con ErrorBlock + Recover y no con un Begin Sequence
pelado: un objeto de automatizacion que no existe levanta un ERROR de ejecucion,
no un Break, asi que sin desviar el ErrorBlock el Recover no se ejecutaria nunca
y la rutina cortaria con la pantalla de error del sistema.

@type static function
@param cxArq, caracter, ruta del archivo
@param nxFila, numeric, filas escritas
@return nil
/*/
Static Function xAbrePlan(cxArq, nxFila)

	Local bxErro  := Nil
	Local lxAbrio := .F.
	Local oxXls   := Nil

	bxErro := ErrorBlock({|oxErr| Break(oxErr)})

	Begin Sequence
		oxXls := MsExcel():New()
		oxXls:WorkBooks:Open(cxArq)
		oxXls:SetVisible(.T.)
		oxXls:Destroy()
		lxAbrio := .T.
	Recover
		lxAbrio := .F.
	End Sequence

	ErrorBlock(bxErro)

	If !lxAbrio
		Aviso("Compra anticipada", ;
		      "La planilla se genero con " + cValToChar(nxFila) + " filas, pero no se " + ;
		      "pudo abrir sola." + CRLF + CRLF + ;
		      "Esta en:" + CRLF + cxArq + CRLF + CRLF + ;
		      "En el SmartClient de macOS esto es normal: el archivo se genera igual " + ;
		      "y se abre a mano desde esa ruta.", {"Ok"}, 2)
	EndIf

Return

/*/{Protheus.doc} xDescProd
Devuelve la descripcion de un producto.

@type static function
@param cxProd, caracter, codigo
@return caracter, descripcion
/*/
Static Function xDescProd(cxProd)
Return AllTrim(GetAdvFVal("SB1", "B1_DESC", xFilial("SB1") + cxProd, 1, ""))

/*/{Protheus.doc} xUmProd
Devuelve la unidad de medida de un producto.

@type static function
@param cxProd, caracter, codigo
@return caracter, unidad de medida
/*/
Static Function xUmProd(cxProd)
Return AllTrim(GetAdvFVal("SB1", "B1_UM", xFilial("SB1") + cxProd, 1, ""))

/*/{Protheus.doc} xHawbReal
Devuelve el despacho real vinculado a un previsto.

@type static function
@param cxHawb, caracter, despacho previsto
@return caracter, despacho real, o vacio si todavia no se genero
/*/
Static Function xHawbReal(cxHawb)

	Local axArea  := GetArea()
	Local cxAlias := GetNextAlias()
	Local cxQry   := ""
	Local cxRet   := ""
	Local nxPos   := aScan(sxReal, {|x| x[1] == cxHawb})

	If nxPos > 0
		Return sxReal[nxPos][2]
	EndIf

	cxQry := "SELECT DBA_HAWB FROM " + RetSqlName("DBA") + " "
	cxQry += " WHERE D_E_L_E_T_ = ' ' "
	cxQry += "   AND DBA_FILIAL = '" + xFilial("DBA") + "' "
	cxQry += "   AND DBA_XDESPV = '" + PadR(cxHawb, TamSX3("DBA_HAWB")[1]) + "' "

	DbUseArea(.T., "TOPCONN", TcGenQry(,,cxQry), cxAlias, .F., .T.)

	If !(cxAlias)->(Eof())
		cxRet := AllTrim((cxAlias)->DBA_HAWB)
	EndIf

	(cxAlias)->(DbCloseArea())

	AAdd(sxReal, {cxHawb, cxRet})

	RestArea(axArea)

Return cxRet

/*/{Protheus.doc} xFecha
Convierte una fecha de consulta a texto.

Las fechas de una consulta vienen como cadena AAAAMMDD. Se pasan a texto y no a
fecha porque Excel interpreta una fecha segun la configuracion regional de quien
abre el archivo, y una planilla que se mira en dos maquinas distintas no puede
cambiar de significado.

@type static function
@param cxFecha, caracter, fecha en formato AAAAMMDD
@return caracter, fecha formateada
/*/
Static Function xFecha(cxFecha)

	Local cxRet := ""

	If ValType(cxFecha) == "D"
		cxRet := DToC(cxFecha)
	ElseIf ValType(cxFecha) == "C" .And. !Empty(cxFecha)
		cxRet := DToC(SToD(cxFecha))
	EndIf

Return cxRet
