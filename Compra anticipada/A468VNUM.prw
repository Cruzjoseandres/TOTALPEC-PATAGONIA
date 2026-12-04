/* =============================================================================
   COMPRA ANTICIPADA (26/10/2026): este fuente es COPIA del oficial
   (TOTALPEC RESULTAR\SIGAFAT\Puntos de Entrada\A468VNUM.prw) y se compila
   junto con el circuito, con UNA correccion (27/10/2026): en vldCantProd la
   consulta era "SELECT SUM(B2_QATU)" pero el ciclo lee QRY_CANT->B2_LOCAL
   para prevEntrada, y cortaba con "invalid field name B2_LOCAL". Se usa el
   SELECT de la copia de Costo Preliminar: "SELECT B2_LOCAL, B2_QATU". El
   oficial de RESULTAR tiene el mismo error.

   POR QUE ESTA EN LA LISTA: en el ambiente de prueba estaba compilada una
   version vieja (TotalPec\SIGAFAT, 03/10/2025) que al facturar un pedido con
   C5_DOCGER = '3' y C5_XTPED = '3' hacia una transferencia con MATA261 hacia
   el deposito PE00. Era logica del circuito anterior: con el circuito nuevo
   esa transferencia corta la facturacion con AYUDA:MA260LOTE (sublote). Esta
   version no transfiere nada y con los pedidos de compra anticipada no hace
   nada: el saldo lo controla ZY1. Solo valida stock para la venta futura
   comun (C5_XTPED <> '2'; hasta el 04/11/2026 el circuito era el '3').

   La copia de TOTALPEC PASAR\Costo Preliminar tiene la transferencia
   comentada pero agrega un chequeo de reservas (U_ChkResPed) del circuito
   anterior: tampoco es la que va.
   ============================================================================= */
/*-- DESARROLLO EMPEZO A LAS 7 PM

-- PREGUNTAR SI ES VENTA FUTURA

-- SI ES ASI PREGUNTAR EL SALDO DEL DEPOSITO B2_QATU MENOS LO QUE HAYA EN FACTURAS, LO PENDIENTE NO IMPORTA
-- B2_QATU CON CODIGO Y LOTE QUE TODAVIA NO HAY

-- que hay pendiente para facturar
SELECT * FROM SC9010
WHERE C9_PEDIDO = '000208'
AND C9_BLEST <> '03'
AND D_E_L_E_T_ = ' '
--- al facturar cambia el C9_BLEST y ya tiene numero de facturar
--- ademas cambia la cantidad entregada en el pedido de venta, ahora es igual a 3 ya no 5 y queda 2 pendiente C6_QTDENT
*/

#include 'protheus.ch'
#include 'parmtype.ch'
#Include "topconn.ch"

/*
ÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜ
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ»±±
±±ºProgram   ³A468VNUM  ºAuthor ³Erick Etcheverry	   Date ³  02/05/2019 º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºDesc.     ³ Valida la serie al generar facturas						  º±±
±±º        		 	 		  	 	 	 	 	 	 	  		  		  º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUse       ³ MP12BIB  UNION                                             º±±
±±ÈÍÍÍÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¼±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/

user function A468VNUM()
	Local aNotas := PARAMIXB[3]   /// valores pos 13 y 19
	Local aFats := PARAMIXB[4]
	Local lRet := PARAMIXB[2] //  Nahim Terrazas 25/05/2020
	Local aArea := GetArea()
	Local i
	Local j
	Local k
	Local l
	Local lFacDir	:= FWIsInCallStack("U_factdire")  ///viene desde facturacion directa?
	Private _aTransf
	Private _cLocDest := GetNewPar("MV_XDEPEND", "PE00")  ///DEPOSITO PENDIENTES DE ENTREGA
	Private lMsErroAuto := .F.
	Private cxLotePrd := ""


	IF lFacDir  //FUNNAME() $ "MATA461" .OR.

		if (SC5->C5_DOCGER == '3' .OR. SC5->C5_DOCGER == '1') .and. getItems(SC5->C5_NUM) <> getItsLib(SC5->C5_NUM)
			alert("Diferencia en los items del pedido, favor verificar liberacion")
			return .f.
		endif

		if SC5->C5_DOCGER == '3' .AND. SC5->C5_XTPED <> '2'

			//recorrer SC6
			if len(aFats) > 0

				if len (aFats) > 1 //no puede haber mas de una factura
					alert("No debe haber mas de una factura para compra anticipada")
					return .f.
				endif

				dbSelectArea("SC9")

				for k:= 1 to len(aFats)
					l := 1

					///RECORRER ITEMS DE LA FACTURA
					for l:= 1  to len(aNotas[k][2]) ///RECNOS SC9

						_aLinha	:= {}

						nRecnoSC9 := aNotas[k][2][l] //recno de la sc9 para facturar
						//posicionamos en la SC9
						SC9->(dbGoto(nRecnoSC9))

						///linea de la SC9
						cxPedido := SC9->C9_PEDIDO
						cxItem := SC9->C9_ITEM
						cxProduto := SC9->C9_PRODUTO

						SC6->(dbSetOrder(1))
						SC6->(dbSeek(xFilial("SC6")+cxPedido+cxItem+cxProduto))

						///VALIDA CANTIDAD
						if !vldCantProd(SC6->C6_PRODUTO , SC6->C6_QTDVEN , SC5->C5_XTIPO  )
							return .f.
						endif

					next l

				next k

			endif

		ENDIF

	ENDIF

	RestArea(aArea)

return lRet

static Function vldCantProd(cProduto, nCant , cxTipo)
	Local aArea := GetArea()
	Local nTotDisp := 0
	Local cQuery := ""
	Local nDisponible := 0
	Local cProd := ""
	Local nB2Qatu := 0
	Local nB2Saldi := 0
	Local nPedFut
	Local nPedRem
	Local nPedDir
	Local nX
	Private c5_xtipo := ALLTRIM(cxTipo)
	Private esProduccion := GETADVFVAL("SBM","BM_XPRODUC",XFILIAL("SBM")+c5_xtipo,1,"N/E")

	cDepositos := GETMV("MV_UCONESP")

	cDepositos := StrTokArr(AllTrim(cDepositos), ",")

	IF esProduccion == "1"
		RETURN .t.
	ENDIF

	cQuery := "SELECT B2_LOCAL, B2_QATU "   //-- 27/10/2026: el ciclo de abajo lee B2_LOCAL para prevEntrada
	cQuery += "FROM " + RetSqlName("SB2") + " "
	cQuery += "WHERE B2_COD = '" + cProduto + "' "
	cQuery += "AND D_E_L_E_T_ = '' "
	for nX := 1 to Len(cDepositos)
		cQuery += " AND "
		cQuery += "B2_LOCAL != '" + cDepositos[nX] + "'"
	Next nX


	If Select("QRY_CANT") > 0
		QRY_CANT->(DbCloseArea())
	EndIf

	TcQuery cQuery New Alias "QRY_CANT"

	cProd := AllTrim(cProduto)


	nB2Qatu := 0
	nB2Saldi := 0

	// Sumar stock y previsión de entrada por cada depósito
	While QRY_CANT->(!Eof())
		nB2Qatu += QRY_CANT->B2_QATU
		nB2Saldi += prevEntrada(cProduto, QRY_CANT->B2_LOCAL)
		QRY_CANT->(DbSkip())
	End

	If Select("QRY_CANT") > 0
		QRY_CANT->(DbCloseArea())
	EndIf

	nPedFut := pedFut(cProd)
	nPedRem := segunPedi(cProd)
	nPedDir := pedDirecto(cProd)
	nDisponible := (nPedFut + nPedRem + nPedDir)
	nTotDisp := (nB2Qatu - nDisponible + nB2Saldi)

	If nTotDisp < 0
		Aviso("Importante", "Cantidad del producto no disponible", {"OK"})
		return .f.
	EndIf

Return .t.

// Cantidad pedida en ventas ( venta futura)
Static Function pedFut(cxProd, cxLocal)
	Local nxCantFut := 0
	Local aArea := GetArea()
	Local cQryAux := ""

	cQryAux := " SELECT SUM(C6_QTDVEN - C6_QTDENT) AS PEDIDO "
	cQryAux += " FROM " + RetSqlName("SC6") + " SC6 "
	cQryAux += " JOIN " + RetSqlName("SC5") + " SC5 "
	cQryAux += "   ON SC6.C6_NUM = SC5.C5_NUM AND SC5.D_E_L_E_T_ = ' ' "
	cQryAux += " WHERE SC6.D_E_L_E_T_ = ' ' "
	cQryAux += "   AND C6_BLQ <> 'R' "
	cQryAux += "   AND SC5.C5_NOTA = ' ' "
	cQryAux += "   AND SC5.C5_DOCGER = '3' "
	cQryAux += "   AND SC6.C6_PRODUTO = '" + cxProd + "' "

	If Select("QRY_AUX") > 0
		QRY_AUX->(DbCloseArea())
	EndIf

	TcQuery cQryAux New Alias "QRY_AUX"

	If QRY_AUX->(!Eof())
		nxCantFut := QRY_AUX->PEDIDO
	EndIf

	QRY_AUX->(DbCloseArea())
	RestArea(aArea)

Return nxCantFut

// Cantidad pedida en ventas (remito)
Static Function segunPedi(cxProd, cxLocal)
	Local nxCantSeg := 0
	Local aArea := GetArea()
	Local cQryAux := ""

	cQryAux := " SELECT SUM(C6_QTDVEN - C6_QTDENT) AS SEG_PEDI "
	cQryAux += " FROM " + RetSqlName("SC6") + " SC6 "
	cQryAux += " JOIN " + RetSqlName("SC5") + " SC5 "
	cQryAux += "   ON SC6.C6_NUM = SC5.C5_NUM AND SC5.D_E_L_E_T_ = ' ' "
	cQryAux += " WHERE SC6.D_E_L_E_T_ = ' ' "
	cQryAux += "   AND C6_BLQ <> 'R' "
	cQryAux += "   AND SC5.C5_NOTA = ' ' "
	cQryAux += "   AND SC5.C5_DOCGER = '2' "
	cQryAux += "   AND SC6.C6_PRODUTO = '" + cxProd + "' "

	If Select("QRY_AUX") > 0
		QRY_AUX->(DbCloseArea())
	EndIf

	TcQuery cQryAux New Alias "QRY_AUX"

	If QRY_AUX->(!Eof())
		nxCantSeg := QRY_AUX->SEG_PEDI
	EndIf

	QRY_AUX->(DbCloseArea())
	RestArea(aArea)

Return nxCantSeg

Static function pedDirecto(cxProd, cxLocal)
	Local nxCant := 0
	Local aArea := GetArea()
	Local cQryAux := ""

	cQryAux := " SELECT SUM(C6_QTDVEN - C6_QTDENT) AS SEG_PEDI "
	cQryAux += " FROM " + RetSqlName("SC6") + " SC6 "
	cQryAux += " JOIN " + RetSqlName("SC5") + " SC5 "
	cQryAux += "   ON SC6.C6_NUM = SC5.C5_NUM AND SC5.D_E_L_E_T_ = ' ' "
	cQryAux += " WHERE SC6.D_E_L_E_T_ = ' ' "
	cQryAux += "   AND C6_BLQ <> 'R' "
	cQryAux += "   AND SC5.C5_NOTA = ' ' "
	cQryAux += "   AND SC5.C5_DOCGER = '1' "
	cQryAux += "   AND SC6.C6_PRODUTO = '" + cxProd + "' "

	If Select("QRY_AUX") > 0
		QRY_AUX->(DbCloseArea())
	EndIf

	TcQuery cQryAux New Alias "QRY_AUX"

	If QRY_AUX->(!Eof())
		nxCant := QRY_AUX->SEG_PEDI
	EndIf

	QRY_AUX->(DbCloseArea())
	RestArea(aArea)

return nxCant

Static Function getItems(cxPed)
	Local nxCantPed := 0
	Local aArea := GetArea()
	Local cQryAux := ""

	cQryAux := " SELECT SUM(C6_QTDVEN) PEDIDO"
	cQryAux += " FROM " + RetSqlName("SC5") + " SC5 "
	cQryAux += " JOIN " + RetSqlName("SC6") + " SC6 "
	cQryAux += "   ON C6_FILIAL = C5_FILIAL AND SC6.C6_NUM = SC5.C5_NUM AND C5_LOJACLI = C6_LOJA "
	cQryAux += " AND SC6.D_E_L_E_T_ = ' ' AND C5_CLIENTE = C6_CLI "
	cQryAux += " WHERE SC5.D_E_L_E_T_ = ' ' "
	cQryAux += "   AND SC5.C5_DOCGER = '3' "
	cQryAux += "   AND SC5.C5_NUM = '" + cxPed + "' "

	If Select("QRY_AUX1") > 0
		QRY_AUX1->(DbCloseArea())
	EndIf

	TcQuery cQryAux New Alias "QRY_AUX1"

	If QRY_AUX1->(!Eof())
		nxCantPed := QRY_AUX1->PEDIDO
	EndIf

	QRY_AUX1->(DbCloseArea())
	RestArea(aArea)

Return nxCantPed

Static Function getItsLib(cxPed)
	Local nxCantPed := 0
	Local aArea := GetArea()
	Local cQryAux := ""

	cQryAux := " SELECT SUM(C9_QTDLIB) LIB "
	cQryAux += " FROM " + RetSqlName("SC5") + " SC5 "
	cQryAux += " JOIN " + RetSqlName("SC9") + " SC9 "
	cQryAux += "   ON C9_FILIAL = C5_FILIAL AND C5_NUM = C9_PEDIDO AND C5_CLIENTE = C9_CLIENTE "
	cQryAux += " AND C5_LOJACLI = C9_LOJA AND SC9.D_E_L_E_T_ = ' ' "
	cQryAux += " WHERE SC5.D_E_L_E_T_ = ' ' "
	cQryAux += "   AND SC5.C5_DOCGER = '3' "
	cQryAux += "   AND SC5.C5_NUM = '" + cxPed + "' "

	If Select("QRY_AUX2") > 0
		QRY_AUX2->(DbCloseArea())
	EndIf

	TcQuery cQryAux New Alias "QRY_AUX2"

	If QRY_AUX2->(!Eof())
		nxCantPed := QRY_AUX2->LIB
	EndIf

	QRY_AUX2->(DbCloseArea())
	RestArea(aArea)

Return nxCantPed
Static function prevEntrada(cxProd, cxLocal)
	Local PrevistaEntrada := 0
	Local aArea := GetArea()
	Local cQueryAux := ""

	cQueryAux += " SELECT (ISNULL((SELECT SUM(C7_QUANT - C7_QUJE) FROM " + RetSqlName("SC7") + " SC7 "
	cQueryAux += " WHERE SC7.C7_PRODUTO = '" + cxProd + "' "
	cQueryAux += " AND SC7.C7_LOCAL = '" + cxLocal + "' "
	//cQueryAux += " AND SC7.C7_FILIAL = '" + SM0->M0_CODFIL + "' "
	cQueryAux += " AND SC7.C7_RESIDUO = '' " // Sin residuo eliminado
	cQueryAux += " AND SC7.C7_CONAPRO = 'L' " // Solo los liberados
	cQueryAux += " AND SC7.C7_ENCER <> 'E' " // No considerar los encerrados
	cQueryAux += " AND SC7.D_E_L_E_T_ = '' ),0) "

	cQueryAux += " + "

	cQueryAux += " ISNULL((SELECT SUM(C2_QUANT - C2_QUJE - C2_PERDA) FROM " + RetSqlName("SC2") + " SC2 "
	cQueryAux += " WHERE SC2.C2_PRODUTO = '" + cxProd + "' "
	cQueryAux += " AND SC2.C2_LOCAL = '" + cxLocal + "' "
	//cQueryAux += " AND SC2.C2_FILIAL = '" + SM0->M0_CODFIL + "' "
	cQueryAux += " AND SC2.C2_DATRF = '' " // Sin fecha de referencia
	cQueryAux += " AND SC2.D_E_L_E_T_ = '' ),0)) AS PREV_ENTRADA "

	If Select("QRY_AUX") > 0
		QRY_AUX->(DbCloseArea())
	EndIf

	TcQuery cQueryAux New Alias "QRY_AUX"

	If QRY_AUX->(!Eof())
		PrevistaEntrada := QRY_AUX->PREV_ENTRADA
	EndIf

	QRY_AUX->(DbCloseArea())
	RestArea(aArea)


return PrevistaEntrada
