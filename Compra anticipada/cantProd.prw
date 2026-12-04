/* =============================================================================
   COMPRA ANTICIPADA (29/10/2026): este fuente es COPIA del oficial
   (TOTALPEC RESULTAR\SIGAFAT\Rutinas\cantProd.prw) y se compila junto con el
   circuito, con UN agregado: no valida stock en los pedidos de compra
   anticipada (C5_XTPED = '2'; hasta el 04/11/2026 era '3') cuando el circuito esta activo (MV_XCANTIC = S).

   POR QUE: U_cantProd es el disparador de C6_QTDVEN (secuencia 512) y recorta
   la cantidad al stock fisico disponible. En la compra anticipada la
   mercaderia todavia no llego, asi que el stock fisico no existe y es correcto
   que no este: el recorte dejaba la linea en cero. El control de esos pedidos
   es el saldo previsto de ZY1, que valida U_CAVLDPV (CAVLDPV.prw) desde MTA410
   al grabar.

   Con MV_XCANTIC = N el pedido tipo 3 sigue validando stock como hasta ahora:
   apagado el circuito, no hay otro control que lo reemplace.

   El resto del fuente queda igual al oficial.
   ============================================================================= */
#Include "protheus.ch"
#Include "topconn.ch"


/*
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ"±±
±±ºPrograma  ³  cantProd  ºAutor ³Marco Melgar º   º Date 29/10/2025     			º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±Descripcion Validacion para el Stock (cantidad) 	 	                			º±±
±±º          ³                                                          		    º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ TOTALPEC	                                                			º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
±± Descripcion: Validacion de Stock considerando depositos virtuales o físicos 		º±±
±± Modificado Mauricio Cabrera 20/04/2026: filtrado de depósitos                    º±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/
User Function cantProd(cProduto, nCant)
    Local aArea       := GetArea()
    Local nTotDisp    := 0
    Local cQuery      := ""
    Local nDisponible := 0
    Local cProd       := AllTrim(cProduto)
    Local nB2Qatu     := 0
    Local nB2Saldi    := 0
    Local nPedFut     := 0
    Local nPedRem     := 0
    Local nPedDir     := 0
    Local nX
    Local cDepCab     := M->C5_ULOCAL//Deposito escrito en la cabecera
    
    Private c5_xtipo      := ALLTRIM(M->C5_XTIPO)
    Private esProduccion  := GETADVFVAL("SBM","BM_XPRODUC",XFILIAL("SBM")+c5_xtipo,1,"N/E")
    
    // Si tipo es producción, no valida stock
    IF esProduccion == "1"
        RETURN nCant
    ENDIF

    // No validar stock cuando se genera el 2do pedido de venta futura (A468RemFut):
    // el stock fisico aun no existe y es correcto que no este. Devuelve la cantidad tal cual.
    If FWIsInCallStack("A468RemFut")
        RestArea(aArea)
        Return nCant
    EndIf

    // Compra anticipada (C5_XTPED = '2'): la mercaderia todavia no llego y no hay
    // stock fisico contra el cual validar. El saldo lo controla ZY1 en U_CAVLDPV
    // (MTA410) al grabar. Devuelve la cantidad tal cual.
    If xEsCAnt()
        RestArea(aArea)
        Return nCant
    EndIf

    //STOCK ACTUAL (SB2)
    // Filtro por depositos
    cQuery := " SELECT SUM(B2_QATU) AS TOTAL_QATU FROM " + RetSqlName("SB2") + " "
    cQuery += " WHERE B2_COD = '" + cProd + "' AND D_E_L_E_T_ = '' "
    
    If cDepCab == "CA00" .OR. cDepCab == "VA00"
        cQuery += " AND B2_LOCAL IN ('CA00', 'VA00') "
    Else
        // Excluir depositos virtuales
        cQuery += " AND B2_LOCAL NOT IN ('CA00', 'VA00') "
        // Excluir depósitos especiales de MV_UCONESP
        cDepositos := StrTokArr(AllTrim(GETMV("MV_UCONESP")), ",")
        For nX := 1 to Len(cDepositos)
            cQuery += " AND B2_LOCAL != '" + cDepositos[nX] + "'"
        Next nX
    EndIf

    TcQuery cQuery New Alias "QRY_STOCK"
    nB2Qatu := QRY_STOCK->TOTAL_QATU
    QRY_STOCK->(DbCloseArea())

    //ENTRADA (SC2 / SC7)
    nB2Saldi := prevEntrada(cProd, cDepCab)

    //(SC6) por depósito
    nPedFut := pedFut(cProd, cDepCab)
    nPedRem := segunPedi(cProd, cDepCab)
    nPedDir := pedDirecto(cProd, cDepCab)

    //(Stock Actual + Entradas Futuras) - Pedidos Pendientes
    nDisponible := (nPedFut + nPedRem + nPedDir)
    nTotDisp    := (nB2Qatu - nDisponible + nB2Saldi)

    If nTotDisp < nCant
        Aviso("Cantidad insuficiente",;
              "Producto: " + cProd + CRLF +;
              "Disponible calculado: " + Str(nTotDisp) + CRLF +;
              "En Depósitos " + If(cDepCab=="CA00" .OR. cDepCab=="VA00", "CA00/VA00", "Fisicos")+ CRLF +;
              "Se asignara la cantidad máxima disponible." , {"OK"})
        RestArea(aArea)
        return nTotDisp
    EndIf

    RestArea(aArea)
Return nCant

Static Function pedFut(cxProd, cDepCab)
    Local nxCantFut := 0
    Local cQryAux := " SELECT SUM(C6_QTDVEN - C6_QTDENT) AS PEDIDO FROM " + RetSqlName("SC6") + " SC6 "
    cQryAux += " JOIN " + RetSqlName("SC5") + " SC5 ON SC6.C6_NUM = SC5.C5_NUM AND SC5.D_E_L_E_T_ = '' "
    cQryAux += " WHERE SC6.C6_PRODUTO = '" + cxProd + "' AND SC6.D_E_L_E_T_ = '' "
    cQryAux += " AND C6_BLQ <> 'R' AND SC5.C5_NOTA = '' AND SC5.C5_DOCGER = '3' "
    
    //Filtro de Depósito
    If cDepCab == "CA00" .OR. cDepCab == "VA00"
        cQryAux += " AND C6_LOCAL IN ('CA00', 'VA00') "
    Else
        cQryAux += " AND C6_LOCAL NOT IN ('CA00', 'VA00') "
    Endif

    TcQuery cQryAux New Alias "QRY_FUT"
    nxCantFut := QRY_FUT->PEDIDO
    QRY_FUT->(DbCloseArea())
Return nxCantFut

Static Function segunPedi(cxProd, cDepCab)
    Local nxCantSeg := 0
    Local cQryAux := " SELECT SUM(C6_QTDVEN - C6_QTDENT) AS SEG_PEDI FROM " + RetSqlName("SC6") + " SC6 "
    cQryAux += " JOIN " + RetSqlName("SC5") + " SC5 ON SC6.C6_NUM = SC5.C5_NUM AND SC5.D_E_L_E_T_ = '' "
    cQryAux += " WHERE SC6.C6_PRODUTO = '" + cxProd + "' AND SC6.D_E_L_E_T_ = '' "
    cQryAux += " AND C6_BLQ <> 'R' AND SC5.C5_NOTA = '' AND SC5.C5_DOCGER = '2' "
    
    If cDepCab == "CA00" .OR. cDepCab == "VA00"
        cQryAux += " AND C6_LOCAL IN ('CA00', 'VA00') "
    Else
        cQryAux += " AND C6_LOCAL NOT IN ('CA00', 'VA00') "
    Endif

    TcQuery cQryAux New Alias "QRY_SEG"
    nxCantSeg := QRY_SEG->SEG_PEDI
    QRY_SEG->(DbCloseArea())
Return nxCantSeg

Static function pedDirecto(cxProd, cDepCab)
    Local nxCant := 0
    Local cQryAux := " SELECT SUM(C6_QTDVEN - C6_QTDENT) AS SEG_PEDI FROM " + RetSqlName("SC6") + " SC6 "
    cQryAux += " JOIN " + RetSqlName("SC5") + " SC5 ON SC6.C6_NUM = SC5.C5_NUM AND SC5.D_E_L_E_T_ = '' "
    cQryAux += " WHERE SC6.C6_PRODUTO = '" + cxProd + "' AND SC6.D_E_L_E_T_ = '' "
    cQryAux += " AND C6_BLQ <> 'R' AND SC5.C5_NOTA = '' AND SC5.C5_DOCGER = '1' "
    
    If cDepCab == "CA00" .OR. cDepCab == "VA00"
        cQryAux += " AND C6_LOCAL IN ('CA00', 'VA00') "
    Else
        cQryAux += " AND C6_LOCAL NOT IN ('CA00', 'VA00') "
    Endif

    TcQuery cQryAux New Alias "QRY_DIR"
    nxCant := QRY_DIR->SEG_PEDI
    QRY_DIR->(DbCloseArea())
return nxCant

Static function prevEntrada(cxProd, cDepCab)
    Local PrevistaEntrada := 0
    Local cQueryAux := ""
    Local cFilterLoc := ""

    //filtro 
    If cDepCab == "CA00" .OR. cDepCab == "VA00"
        cFilterLoc := " IN ('CA00', 'VA00') "
    Else
        cFilterLoc := " NOT IN ('CA00', 'VA00') "
    Endif

    cQueryAux := " SELECT (ISNULL((SELECT SUM(C7_QUANT - C7_QUJE) FROM " + RetSqlName("SC7") + " SC7 "
    cQueryAux += " WHERE SC7.C7_PRODUTO = '" + cxProd + "' AND SC7.D_E_L_E_T_ = '' "
    cQueryAux += " AND SC7.C7_LOCAL " + cFilterLoc
    cQueryAux += " AND SC7.C7_RESIDUO = '' AND SC7.C7_CONAPRO = 'L' AND SC7.C7_ENCER <> 'E' ),0) "
    cQueryAux += " + "
    cQueryAux += " ISNULL((SELECT SUM(C2_QUANT - C2_QUJE - C2_PERDA) FROM " + RetSqlName("SC2") + " SC2 "
    cQueryAux += " WHERE SC2.C2_PRODUTO = '" + cxProd + "' AND SC2.D_E_L_E_T_ = '' "
    cQueryAux += " AND SC2.C2_LOCAL " + cFilterLoc
    cQueryAux += " AND SC2.C2_DATRF = '' ),0)) AS PREV_ENTRADA "

    TcQuery cQueryAux New Alias "QRY_PREV"
    //PrevistaEntrada := QRY_PREV->PREV_ENT_RAD // corregido acceso a alias
    If QRY_PREV->(!Eof())
        PrevistaEntrada := QRY_PREV->PREV_ENTRADA
    EndIf
    QRY_PREV->(DbCloseArea())
return PrevistaEntrada

// Pedido de compra anticipada con el circuito activo (MV_XCANTIC = S).
// Mismo criterio que xEsCAnt() de CAVLDPV.prw: primero la memoria, porque en
// la inclusion el alias SC5 apunta al registro del browse.
Static Function xEsCAnt()
    Local cxTip := ""

    If Upper(AllTrim(GetNewPar("MV_XCANTIC", "N"))) <> "S"
        Return .F.
    EndIf

    If Type("M->C5_XTPED") == "C"
        cxTip := AllTrim(M->C5_XTPED)
    ElseIf Select("SC5") > 0 .And. SC5->(FieldPos("C5_XTPED")) > 0
        cxTip := AllTrim(SC5->C5_XTPED)
    EndIf

return ( cxTip == "2" )
