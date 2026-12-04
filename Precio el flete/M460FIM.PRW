#INCLUDE "PROTHEUS.CH"

/*
=============================================================================
===Programa  = M460FIM   =Autor = ERICK ETCHEVERRY   =Fecha = 14/07/2026  ===
=============================================================================
===Desc.     = Resincroniza la CABECERA (SF2) y el LIBRO FISCAL (SF3) con ===
===          = los items que MSD2460 acaba de cuadrar a 2 decimales.      ===
===          = Solo actua sobre el DOCUMENTO SECTOR de MV_XDOCSEC ('1') y ===
===          = NUNCA desde MATA467N (misma lista que MSD2460).            ===
=============================================================================
===Uso       = TOTALPEC                                                   ===
=============================================================================

DONDE DISPARA (una sola vez por factura)
----------------------------------------
   mata468n.prx:2660   dentro del If nItem == Len(...), o sea en el ULTIMO
                       item y DESPUES de a468nGravF2(), que graba los totales
                       de la SF2 Y los registros de la SF3.
   mata461.prx :1956   y 9309, tambien despues de la grabacion.

POR QUE HACE FALTA  ***IMPORTANTE***
------------------------------------
1) LA CABECERA. a468nGravF2 NO relee la SD2: arma la cabecera con acumuladores
   del loop. Para Bolivia (mata468n.prx:3718):

       ElseIf cPaisLoc == "BOL"
           Replace F2_VALMERC  With  nValMerc      // suma de los D2_TOTAL
           Replace F2_DESCONT  With  nTotDesc

   Como MSD2460 corrige los D2_TOTAL DESPUES de que se acumularon, la cabecera
   queda con el importe VIEJO. Y el JSON del SIAT NO manda el total de cabecera
   (lo deriva sumando los details), asi que la factura fiscal saldria por un
   importe y la de Protheus -y el titulo de cuentas por cobrar- por otro.

2) EL LIBRO FISCAL. La SF3 se graba dentro de a468nGravF2 (mata468n.prx:3976),
   desde el array aLivro que se acumulo durante el loop (GetBook, linea 4996).
   O sea: TAMBIEN con los valores viejos. Si no se corrige, el Libro de Ventas
   IVA queda descuadrado contra la factura transmitida al SIAT.

QUE SE HACE
-----------
    F2_VALMERC = suma de los D2_TOTAL      (excluye bonificacion, F4_AGREG='N')
    F2_DESCONT = suma de los D2_DESCON
    F2_VALBRUT = Round(F2_VALMERC + F2_FRETE + F2_SEGURO + F2_DESPESA, 2) + imp.

    nFator = F2_VALMERC nuevo / F2_VALMERC viejo

    F2_BASIMPn / F2_VALIMPn   escalados por nFator
    SF3: F3_VALCONT / F3_BASIMPn / F3_VALIMPn  escalados por nFator

POR QUE SE ESCALA Y NO SE RECALCULA
-----------------------------------
La SF3 la arma GetBook agrupando por libro/CFOP/alicuota. Reconstruirla desde la
SD2 obligaria a replicar esa agrupacion, y equivocarse ahi es romper el libro
fiscal. Escalando por el mismo factor en que cambio el documento, se conservan
todas las relaciones (bases reducidas, ICE, varios libros) y las ALICUOTAS
quedan intactas, que es lo unico que no puede moverse.

Los impuestos de F2_VALBRUT no se recalculan: se despeja cuanto valian (restando
el resto de los conceptos) y se vuelven a sumar.

Es IDEMPOTENTE mientras el factor sea 1 (si ya esta cuadrado, no toca nada).

RESERVAS DE VENTA FUTURA   (fusionado 23/07/2026)
-------------------------------------------------
Este PE tenia ademas la liberacion de las reservas (SC0) del pedido de venta
futura, que quedo pisada al entrar este desarrollo. Se reincorporo tal cual
estaba en M460FIM.prw.bk (24/02/2026), pero el borrado en si se unifico
en U_LibResPed (Costo Preliminar\M410STTS.prw), compartido con M410STTS.

Corre ANTES del redondeo y con guard propio, porque todo el bloque de redondeo
tiene Return tempranos (rutina excluida, documento sector, delta 0) que si no
se saltarian la liberacion. Sin ella, al generar el 2do pedido salta el
A440ACILOT (cantidad aprobada mayor al saldo disponible en los Lotes).
=============================================================================
*/

#DEFINE PAR_DOCSEC   "MV_XDOCSEC"    // documento sector a redondear
#DEFINE DOCSEC_DEF   "1"             // 1 = Factura de Compra-Venta
#DEFINE RUT_EXCL     "MATA467N"      // MISMA lista que MSD2460
#DEFINE MAX_IMP      9               // BASIMP1..9 / VALIMP1..9

User Function M460FIM()
	Local aArea    := GetArea()
	Local aAreaSF2 := SF2->(GetArea())
	Local aAreaSD2 := SD2->(GetArea())
	Local aAreaSF3 := SF3->(GetArea())
	Local aAreaSF4 := SF4->(GetArea())
	Local cSector  := ""
	Local cSecOk   := ""
	Local cAgreg   := ""
	Local nSumTot  := 0
	Local nSumDes  := 0
	Local nOldMerc := 0
	Local nMercNw  := 0
	Local nImp     := 0
	Local nBrutoNw := 0
	Local nDelta   := 0
	Local nFator   := 0
	Local nSF3     := 0
	Local nOldBrut := 0
	Local nBrutDlt := 0

	//-----------------------------------------------------------------
	// 0) VENTA FUTURA: liberar las reservas (SC0) del pedido.
	//    Va PRIMERO y con guard propio, porque todo lo que sigue tiene
	//    Return tempranos (rutina excluida, documento sector, delta 0)
	//    que si no se saltarian esta liberacion.
	//-----------------------------------------------------------------
	//LibReserva()

	// Dejo la SF2 como estaba: de aca en adelante se lee SF2->F2_* por
	// alias, asi que la posicion del registro importa.
	SF2->(RestArea(aAreaSF2))

	//-----------------------------------------------------------------
	// Rutinas excluidas. MISMA lista que MSD2460: si el item no se toco,
	// la cabecera y el libro tampoco se deben tocar.
	//-----------------------------------------------------------------
	If !Empty(FunName()) .And. FunName() $ RUT_EXCL
		FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
		Return
	EndIf

	//-----------------------------------------------------------------
	// Documento sector: mismo criterio que MSD2460
	//-----------------------------------------------------------------
	If SF2->(ColumnPos("F2_TPDOC")) == 0
		FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
		Return
	EndIf

	cSector := AllTrim(SF2->F2_TPDOC)
	cSecOk  := AllTrim(SuperGetMV(PAR_DOCSEC, .F., DOCSEC_DEF))

	If Empty(cSector) .Or. Empty(cSecOk) .Or. !(cSector $ cSecOk)
		FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
		Return
	EndIf

	//-----------------------------------------------------------------
	// 1) Sumo los items YA cuadrados por MSD2460
	//-----------------------------------------------------------------
	SD2->(DbSetOrder(3))   // D2_FILIAL+D2_DOC+D2_SERIE+D2_CLIENTE+D2_LOJA+...
	If !SD2->(MsSeek(xFilial("SD2") + SF2->F2_DOC + SF2->F2_SERIE + SF2->F2_CLIENTE + SF2->F2_LOJA))
		FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
		Return
	EndIf

	SF4->(DbSetOrder(1))

	While SD2->(!Eof()) .And. SD2->D2_FILIAL == xFilial("SD2") .And. ;
		SD2->D2_DOC == SF2->F2_DOC .And. SD2->D2_SERIE == SF2->F2_SERIE .And. ;
		SD2->D2_CLIENTE == SF2->F2_CLIENTE .And. SD2->D2_LOJA == SF2->F2_LOJA

		// Bonificacion: el estandar NO la suma al F2_VALMERC
		cAgreg := ""
		If SF4->(MsSeek(xFilial("SF4") + SD2->D2_TES))
			cAgreg := SF4->F4_AGREG
		EndIf

		If cAgreg != "N"
			nSumTot += SD2->D2_TOTAL
		EndIf

		nSumDes += SD2->D2_DESCON

		SD2->(DbSkip())
	EndDo

	nOldMerc := SF2->F2_VALMERC
	nMercNw  := Round(nSumTot, 2)
	nDelta   := Round(nMercNw - nOldMerc, 2)

	// La cabecera ya estaba bien: no toco nada
	If nDelta == 0 .And. Round(nSumDes - SF2->F2_DESCONT, 2) == 0
		FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
		Return
	EndIf

	// El factor con el que cambio el documento entero
	nFator := If(nOldMerc != 0, nMercNw / nOldMerc, 1)

	//-----------------------------------------------------------------
	// 2) Cabecera (SF2)
	//    Los impuestos que ya trae F2_VALBRUT se despejan y se vuelven a
	//    sumar, para no tocarlos. Formula del estandar (mata468n.prx:3885):
	//       F2_VALBRUT = Round(F2_VALMERC + F2_FRETE + F2_SEGURO + F2_DESPESA, 2)
	//                    + Round(impuestos, 2)
	//-----------------------------------------------------------------
	nImp := Round(SF2->F2_VALBRUT - ;
		Round(nOldMerc + SF2->F2_FRETE + SF2->F2_SEGURO + SF2->F2_DESPESA, 2), 2)

	nImp := Round(nImp * nFator, 2)

	nBrutoNw := Round(nMercNw + SF2->F2_FRETE + SF2->F2_SEGURO + SF2->F2_DESPESA, 2) + nImp

	nOldBrut := SF2->F2_VALBRUT
	RecLock("SF2", .F.)
	SF2->F2_VALMERC := nMercNw
	SF2->F2_DESCONT := Round(nSumDes, 2)
	SF2->F2_VALBRUT := Round(nBrutoNw, 2)
	EscalaImp("SF2", "F2_", nFator)
	SF2->(MsUnLock())

	//-----------------------------------------------------------------
	// EL TITULO (SE1) Y F2_VALFAT QUEDAN CON EL IMPORTE VIEJO.
	//
	// Los titulos se crean en a468nDupl, llamada desde a468nGravF2
	// (mata468n.prx:3825), y ESTE punto de entrada dispara DESPUES, en la
	// 3011, ya de vuelta en a468nGera. O sea que cuando yo corrijo la SF2,
	// los titulos YA EXISTEN con el importe de antes.
	//
	// Y no alcanza con tocar el arreglo de vencimientos desde MT468VCT: para
	// la ultima cuota el estandar hace nValor := nValTot - nTotDup
	// (mata468n.prx:6117), o sea que el TOTAL queda clavado al parametro con
	// que se llamo a la funcion. Desde alla solo se puede repartir entre
	// cuotas, no cambiar la suma.
	//
	// DOS CAMINOS, Y CADA UNO LO ARREGLA UNA SOLA VEZ:
	//
	//   factdire  declara _aM460Dlt antes de facturar. Entonces aca solo se
	//             PUBLICA el delta y el que corrige es factdire, al final,
	//             con su CuadraTit(). Asi quedo desde el 30/07/2026 y asi
	//             sigue: no se toca lo que ya esta probado en produccion.
	//
	//   el resto  Facturaciones (MATA460 / MATA468N) no declara nada, asi que
	//             nadie iba a corregir: el titulo salia por centavos menos que
	//             la factura. Ahi corrige ESTE fuente, abajo.
	//
	// El If de siempre es lo que separa los dos casos. No se puede corregir en
	// los dos o el delta se aplicaria dos veces.
	//-----------------------------------------------------------------
	nBrutDlt := Round(SF2->F2_VALBRUT - nOldBrut, 2)

	If nBrutDlt != 0
		If Type("_aM460Dlt") == "A"
			AAdd(_aM460Dlt, {AllTrim(SF2->F2_DOC) + "|" + AllTrim(SF2->F2_SERIE) + "|" + ;
				AllTrim(SF2->F2_CLIENTE) + "|" + AllTrim(SF2->F2_LOJA), nBrutDlt})
		Else
			CuadraTit(nBrutDlt)
		EndIf
	EndIf

	//-----------------------------------------------------------------
	// 3) Libro fiscal (SF3). Escalado por el mismo factor.
	//-----------------------------------------------------------------
	nSF3 := AjustaSF3(nFator)

	FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
Return


/*
-------------------------------------------------------------------------------
 CuadraTit - Cuadra F2_VALFAT y el titulo (SE1) de ESTA factura con el delta de
             redondeo, para el camino que NO pasa por factdire.

             Es la misma cuenta que hace CuadraTit() de factdire.prw, con dos
             diferencias: alla la factura se busca por clave -porque corre al
             final, sobre una lista- y aca la SF2 ya esta posicionada en la que
             acabamos de arreglar.

             El delta va en la ULTIMA parcela por cobrar, igual que alla. Con
             una sola cuota es la unica; con varias, la ultima es donde la
             diferencia molesta menos.

             DUPLICA CODIGO A PROPOSITO: factdire esta probado y en produccion
             desde el 30/07/2026, y unificarlo obligaria a tocarlo. Si alguna
             vez hay que cambiar la regla, son estos dos lugares.

@param nDelta  diferencia a aplicar, ya redondeada a 2
-------------------------------------------------------------------------------
*/
Static Function CuadraTit(nDelta)

	Local aAreaSE1 := SE1->(GetArea())
	Local cKey     := ""
	Local nRecUlt  := 0

	If nDelta == 0 .Or. Empty(SF2->F2_DOC)
		Return .F.
	EndIf

	// 1) F2_VALFAT, el importe a cobrar de la factura. La SF2 ya esta
	//    posicionada y recien desbloqueada, asi que se vuelve a tomar.
	If SF2->(FieldPos("F2_VALFAT")) > 0
		RecLock("SF2", .F.)
		SF2->F2_VALFAT := Round(SF2->F2_VALFAT + nDelta, 2)
		SF2->(MsUnLock())
	EndIf

	// 2) La ULTIMA parcela por cobrar. Mismo seek que usa el estandar y que
	//    usa factdire: orden 2, cliente + tienda + prefijo + numero. En este
	//    ambiente E1_PREFIXO lleva la serie y E1_NUM el numero de la factura.
	//
	//    Se exige E1_SALDO == E1_VALOR: una parcela ya cobrada o cobrada a
	//    medias no se toca, porque mover su valor dejaria el saldo sin
	//    relacion con lo que se cobro.
	cKey := xFilial("SE1") + SF2->F2_CLIENTE + SF2->F2_LOJA + SF2->F2_SERIE + SF2->F2_DOC

	SE1->(DbSetOrder(2))

	If SE1->(MsSeek(cKey))
		While !SE1->(Eof()) .And. ;
				SE1->(E1_FILIAL + E1_CLIENTE + E1_LOJA + E1_PREFIXO + E1_NUM) == cKey
			If SE1->E1_VALOR > 0 .And. Round(SE1->E1_SALDO - SE1->E1_VALOR, 2) == 0
				nRecUlt := SE1->(Recno())
			EndIf
			SE1->(DbSkip())
		EndDo
	EndIf

	If nRecUlt == 0
		ConOut("[M460FIM] No encontre parcela por cobrar de " + ;
		       AllTrim(SF2->F2_SERIE) + "/" + AllTrim(SF2->F2_DOC) + ;
		       ". El titulo NO se cuadro (delta " + cValToChar(nDelta) + ").")
		SE1->(RestArea(aAreaSE1))
		Return .F.
	EndIf

	SE1->(DbGoTo(nRecUlt))

	// No se deja un titulo en cero o negativo: si el delta se lo comiera,
	// prefiero el descuadre de centavos antes que un titulo invalido.
	If Round(SE1->E1_VALOR + nDelta, 2) <= 0
		ConOut("[M460FIM] El delta " + cValToChar(nDelta) + " dejaria el titulo " + ;
		       AllTrim(SE1->E1_NUM) + "/" + AllTrim(SE1->E1_PARCELA) + ;
		       " en cero o negativo. NO se toca.")
		SE1->(RestArea(aAreaSE1))
		Return .F.
	EndIf

	RecLock("SE1", .F.)
	SE1->E1_VALOR := Round(SE1->E1_VALOR + nDelta, 2)
	SE1->E1_SALDO := Round(SE1->E1_SALDO + nDelta, 2)

	// E1_VLCRUZ es el valor del titulo en moneda 1 (estandar disxfunb.prw:904)
	If SE1->(FieldPos("E1_VLCRUZ")) > 0
		If SE1->E1_MOEDA > 1
			SE1->E1_VLCRUZ := Round(xMoeda(SE1->E1_VALOR, SE1->E1_MOEDA, 1, SE1->E1_EMISSAO), 2)
		Else
			SE1->E1_VLCRUZ := SE1->E1_VALOR
		EndIf
	EndIf
	SE1->(MsUnLock())

	SE1->(RestArea(aAreaSE1))

Return .T.


/*
-------------------------------------------------------------------------------
 AjustaSF3 - Escala los registros del libro fiscal de esta factura.

             Se escalan VALCONT, BASIMPn y VALIMPn. Las ALICUOTAS (ALQIMPn) NO
             se tocan: son porcentajes y siguen siendo validas.

             Se filtra igual que el estandar (mata468n.prx:3961):
                F3_TIPOMOV == "V"  y  F3_ESPECIE == F2_ESPECIE

@return  cantidad de registros ajustados
-------------------------------------------------------------------------------
*/
Static Function AjustaSF3(nFator)
	Local nRet := 0
	Local cKey := xFilial("SF3") + SF2->F2_SERIE + SF2->F2_DOC

	If nFator == 1
		Return 0
	EndIf

	SF3->(DbSetOrder(5))   // F3_FILIAL+F3_SERIE+F3_NFISCAL
	If !SF3->(MsSeek(cKey))
		ConOut("[M460FIM] No encontre registros en la SF3 para " + ;
			AllTrim(SF2->F2_SERIE) + "/" + AllTrim(SF2->F2_DOC) + ". El libro NO se ajusto.")
		Return 0
	EndIf

	While SF3->(!Eof()) .And. ;
		SF3->F3_FILIAL + SF3->F3_SERIE + SF3->F3_NFISCAL == cKey

		If SF3->F3_TIPOMOV == "V" .And. ;
			AllTrim(SF3->F3_ESPECIE) == AllTrim(SF2->F2_ESPECIE) .And. ;
			Empty(SF3->F3_DTCANC)

			RecLock("SF3", .F.)

			If SF3->(FieldPos("F3_VALCONT")) > 0
				SF3->F3_VALCONT := Round(SF3->F3_VALCONT * nFator, 2)
			EndIf

			If SF3->(FieldPos("F3_VALMERC")) > 0
				SF3->F3_VALMERC := Round(SF3->F3_VALMERC * nFator, 2)
			EndIf

			EscalaImp("SF3", "F3_", nFator)

			SF3->(MsUnLock())

			nRet++
		EndIf

		SF3->(DbSkip())
	EndDo

Return nRet


/*
-------------------------------------------------------------------------------
 EscalaImp - Escala BASIMPn y VALIMPn de la tabla/prefijo que se le pase.
             Las ALICUOTAS (ALQIMPn) NO se tocan.
             El registro tiene que venir con RecLock() ya hecho.
-------------------------------------------------------------------------------
*/
Static Function EscalaImp(cTabela, cPref, nFator)
	Local nI   := 0
	Local nVal := 0
	Local nPos := 0
	Local cCpo := ""

	For nI := 1 To MAX_IMP

		cCpo := cPref + "BASIMP" + cValToChar(nI)
		nPos := (cTabela)->(FieldPos(cCpo))
		If nPos > 0
			nVal := (cTabela)->(FieldGet(nPos))
			If ValType(nVal) == "N" .And. nVal != 0
				(cTabela)->(FieldPut(nPos, Round(nVal * nFator, 2)))
			EndIf
		EndIf

		cCpo := cPref + "VALIMP" + cValToChar(nI)
		nPos := (cTabela)->(FieldPos(cCpo))
		If nPos > 0
			nVal := (cTabela)->(FieldGet(nPos))
			If ValType(nVal) == "N" .And. nVal != 0
				(cTabela)->(FieldPut(nPos, Round(nVal * nFator, 2)))
			EndIf
		EndIf

	Next nI

Return


// Restaura todas las areas de una
Static Function FinArea(aArea, aAreaSD2, aAreaSF3, aAreaSF4)
	SF4->(RestArea(aAreaSF4))
	SF3->(RestArea(aAreaSF3))
	SD2->(RestArea(aAreaSD2))
	RestArea(aArea)
Return

/*
-------------------------------------------------------------------------------
 LibReserva - Libera las reservas (SC0) del pedido de venta futura.

   El borrado real vive en U_LibResPed (Costo Preliminar\M410STTS.prw), una
   sola rutina compartida con M410STTS. Antes cada fuente tenia su propia
   copia y ya habian divergido: distinta columna de filial, la filial "0101"
   hardcodeada aca, y el lote del primer registro aplicado a todas.

   Sin esta liberacion, al generar el 2do pedido salta:
       A440ACILOT - La cantidad aprobada es mayor que el saldo disponible
                    en el(los) Lote(s) archivados
   porque la reserva del 1er pedido sigue tomando el saldo del lote.

   Corre DENTRO de la transaccion de la NF (mata468n.prx:2660, End Transaction
   en 2686) y ANTES del loop que genera el 2do pedido (2777-2796). Por eso se
   llama con lAviso = .F.: un modal aca retendria los locks de la transaccion
   hasta que alguien haga clic. Los problemas quedan en el ConOut del server.
-------------------------------------------------------------------------------
*/
Static Function LibReserva()
	Local _aArea := GetArea()

	// La SC5 tiene que estar abierta, posicionada y con el campo custom.
	// Este PE tambien corre desde MATA461 / MATA467N, donde puede no estarlo.
	If Select("SC5") == 0 .Or. SC5->(Eof()) .Or. SC5->(FieldPos("C5_XTPED")) == 0
		RestArea(_aArea)
		Return
	EndIf

	// 05/11/2026 COMPRA ANTICIPADA: bloque del circuito ANTERIOR (C5_XTPED '3') anulado. El circuito nuevo es C5_XTPED '2' y no usa lote ni reservas.
//	If SC5->C5_DOCGER == "3" .And. SC5->C5_XTPED == '3'
//		U_LibResPed(SC5->C5_NUM, SC5->C5_FILIAL, .F.)
//	EndIf

	RestArea(_aArea)
Return
