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
	Local lxOtros  := .F.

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

	// 13/12/2026 - La base del impuesto de la CABECERA tenia el mismo problema
	// que se arreglo en la SF3 el 07/12: F2_BASIMPn es mercaderia + flete, y
	// escalarla por el factor de la mercaderia arrastraba el flete.
	// Medido en PATAGONIA, facturas con flete posteriores al arreglo de la SF3:
	//     5735      SF3 12.384,00  correcta   /  SF2 12.384,04   +0,04
	//     5739      SF3  4.595,20  correcta   /  SF2  4.595,17   -0,03
	// Sin flete, lxOtros es falso y EscalaImp hace exactamente lo de siempre.
	lxOtros := Round(SF2->F2_FRETE + SF2->F2_SEGURO + SF2->F2_DESPESA, 2) != 0

	nOldBrut := SF2->F2_VALBRUT
	RecLock("SF2", .F.)
	SF2->F2_VALMERC := nMercNw
	SF2->F2_DESCONT := Round(nSumDes, 2)
	SF2->F2_VALBRUT := Round(nBrutoNw, 2)
	EscalaImp("SF2", "F2_", nFator, lxOtros .And. nDelta != 0, nDelta)
	SF2->(MsUnLock())

	//-----------------------------------------------------------------
	// EL TITULO (SE1) Y F2_VALFAT QUEDAN CON EL IMPORTE VIEJO.
	//
	// Los titulos se crean en a468nDupl, llamada desde a468nGravF2
	// (mata468n.prx:3825), y ESTE punto de entrada dispara DESPUES. O sea que
	// cuando yo corrijo la SF2, los titulos YA EXISTEN con el importe de antes.
	//
	// Y no alcanza con tocar el arreglo de vencimientos desde MT468VCT: para la
	// ultima cuota el estandar hace nValor := nValTot - nTotDup
	// (mata468n.prx:6117), o sea que el TOTAL queda clavado al parametro con que
	// se llamo a la funcion. Desde alla solo se puede repartir entre cuotas, no
	// cambiar la suma.
	//
	// 07/12/2026 - SE CORRIGE SIEMPRE ACA.   ***LEER ANTES DE TOCAR***
	//
	// Hasta hoy, si existia _aM460Dlt (la declara factdire), esto solo PUBLICABA
	// el delta y confiaba en que factdire lo aplicara al final, en ajustarSE1().
	// Esa confianza estaba mal puesta. Se reviso la base: D2_UDESC esta VACIO en
	// las ultimas 10 facturas, y ese campo lo llena ajustarD2_UDESC(), la linea
	// siguiente a ajustarSE1() en factdire. Si no se lleno, ninguna de las dos
	// corrio. De ahi que el titulo viniera descuadrado desde septiembre:
	//
	//     F2_VALBRUT 12.384,00   contra   F2_VALFAT y E1_VALOR 12.383,82
	//
	// Asi que ya no se delega. Se corrige aca, que es el unico lugar del que se
	// sabe que SI corre: la cabecera queda bien, y eso esta verificado contra la
	// base (F2_VALMERC 9.970 donde el estandar habia dejado 9.969,82).
	//
	// NO SE APLICA DOS VECES: al no publicar nada en _aM460Dlt, el aScan() de
	// CuadraTit() de factdire no encuentra la factura y sale sin tocar nada.
	// factdire queda inerte solo; no hay que tocarlo ni recompilarlo.
	//-----------------------------------------------------------------
	nBrutDlt := Round(SF2->F2_VALBRUT - nOldBrut, 2)

	If nBrutDlt != 0
		CuadraTit(nBrutDlt)
	EndIf

	//-----------------------------------------------------------------
	// 3) Libro fiscal (SF3). Escalado por el mismo factor.
	//-----------------------------------------------------------------
	nSF3 := AjustaSF3(nFator, nDelta)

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
 AjustaSF3 - Ajusta los registros del libro fiscal de esta factura.

             Se tocan VALCONT, VALMERC, BASIMPn y VALIMPn. Las ALICUOTAS
             (ALQIMPn) NO se tocan: son porcentajes y siguen siendo validas.

             Se filtra igual que el estandar (mata468n.prx:3961):
                F3_TIPOMOV == "V"  y  F3_ESPECIE == F2_ESPECIE

 DOS METODOS   (07/12/2026)
 -------------------------
 ESCALAR es el de siempre (14/07/2026): multiplicar todo por nFator. Es EXACTO
 mientras el documento sea SOLO mercaderia, porque ahi F3_VALCONT ES la
 mercaderia y escalarlo da justo el importe nuevo.

 Y asi fue durante 1.258 facturas: de mayo a julio de 2026 ninguna llevaba flete.

 El flete llego en octubre y rompio el supuesto sin hacer ruido. F3_VALCONT pasa
 a ser mercaderia + flete, pero nFator sale SOLO de la mercaderia
 (nMercNw / nOldMerc). Al escalar se mueve tambien el flete, que no cambio nada.
 Caso real, factura 5726:

     73.359,00 x 0,9999432 = 73.354,83     <- lo que quedaba en el libro
     73.359,00 - 4,00      = 73.355,00     <- lo que dice la factura
     error = 2.925 (flete) x 0,0000568 = 0,17

 Eran 8 facturas en la base, TODAS con flete y NINGUNA sin flete. Y el error se
 arrastra a F3_BASIMP1, asi que el IVA declarado sale por el 13% de esa
 diferencia: el Libro de Ventas no cuadra contra lo que se transmitio al SIAT.

 DELTA es el nuevo: sumar la diferencia de MERCADERIA tal cual, sin tocar el
 flete, que es exactamente lo que cambio.

 CUANDO SE USA CADA UNO   ***IMPORTANTE***
 -----------------------
 DELTA solo si hay flete/seguro/gastos Y una sola fila en la SF3. En cualquier
 otro caso se escala como siempre, bit por bit:

   - Sin flete ni gastos: escalar ya era EXACTO. No se toca lo que funciona.
   - Varias filas: no se sabe que parte del flete cae en cada libro / CFOP /
     alicuota. Repartirlo a ojo seria peor que la diferencia que se arregla.
     Se escala igual que antes y se avisa por el log.

 El VALIMPn no se recalcula con la alicuota: se mueve en la MISMA proporcion en
 que cambio SU PROPIA base. Asi se conserva cualquier relacion que haya armado el
 motor fiscal (bases reducidas, ICE), que es el criterio original de este fuente.

@param nFator   mercaderia nueva / mercaderia vieja
@param nxDelta  diferencia absoluta de mercaderia, ya redondeada a 2

@return  cantidad de registros ajustados
-------------------------------------------------------------------------------
*/
Static Function AjustaSF3(nFator, nxDelta)
	Local nRet    := 0
	Local cKey    := xFilial("SF3") + SF2->F2_SERIE + SF2->F2_DOC
	Local nxOtros := 0
	Local nxFilas := 0
	Local lxDelta := .F.
	Local nxVieja := 0
	Local nxNueva := 0
	Local nxImp   := 0
	Local nI      := 0
	Local nPos    := 0
	Local cCpo    := ""

	Default nxDelta := 0

	If nFator == 1
		Return 0
	EndIf

	SF3->(DbSetOrder(5))   // F3_FILIAL+F3_SERIE+F3_NFISCAL
	If !SF3->(MsSeek(cKey))
		ConOut("[M460FIM] No encontre registros en la SF3 para " + ;
			AllTrim(SF2->F2_SERIE) + "/" + AllTrim(SF2->F2_DOC) + ". El libro NO se ajusto.")
		Return 0
	EndIf

	//-----------------------------------------------------------------
	// 1) Cuantas filas de esta factura hay que tocar (solo se cuenta)
	//-----------------------------------------------------------------
	While SF3->(!Eof()) .And. ;
		SF3->F3_FILIAL + SF3->F3_SERIE + SF3->F3_NFISCAL == cKey

		If SF3->F3_TIPOMOV == "V" .And. ;
			AllTrim(SF3->F3_ESPECIE) == AllTrim(SF2->F2_ESPECIE) .And. ;
			Empty(SF3->F3_DTCANC)
			nxFilas++
		EndIf

		SF3->(DbSkip())
	EndDo

	//-----------------------------------------------------------------
	// 2) Que metodo corresponde
	//-----------------------------------------------------------------
	nxOtros := Round(SF2->F2_FRETE + SF2->F2_SEGURO + SF2->F2_DESPESA, 2)
	lxDelta := nxOtros != 0 .And. nxFilas == 1 .And. nxDelta != 0

	// En TOTALPEC esto no pasa: las 8.070 facturas de produccion del 2026 tienen
	// UNA sola fila en la SF3. Si algun dia aparece una con varias, el libro se
	// escala y la CABECERA se corrige por delta, asi que van a quedar distintos
	// entre si: hay que mirar los dos juntos antes de declarar el periodo.
	If nxOtros != 0 .And. nxFilas > 1
		ConOut("[M460FIM] " + AllTrim(SF2->F2_SERIE) + "/" + AllTrim(SF2->F2_DOC) + ;
			" tiene flete/gastos y " + cValToChar(nxFilas) + " filas en la SF3. " + ;
			"No se sabe como se reparte: se escala como siempre. OJO: la cabecera " + ;
			"SI se corrige por delta, revisar SF2 contra SF3 en esta factura.")
	EndIf

	//-----------------------------------------------------------------
	// 3) Ajustar
	//-----------------------------------------------------------------
	If !SF3->(MsSeek(cKey))
		Return 0
	EndIf

	While SF3->(!Eof()) .And. ;
		SF3->F3_FILIAL + SF3->F3_SERIE + SF3->F3_NFISCAL == cKey

		If SF3->F3_TIPOMOV == "V" .And. ;
			AllTrim(SF3->F3_ESPECIE) == AllTrim(SF2->F2_ESPECIE) .And. ;
			Empty(SF3->F3_DTCANC)

			RecLock("SF3", .F.)

			If SF3->(FieldPos("F3_VALCONT")) > 0
				If lxDelta
					SF3->F3_VALCONT := Round(SF3->F3_VALCONT + nxDelta, 2)
				Else
					SF3->F3_VALCONT := Round(SF3->F3_VALCONT * nFator, 2)
				EndIf
			EndIf

			If SF3->(FieldPos("F3_VALMERC")) > 0 .And. SF3->F3_VALMERC != 0
				If lxDelta
					SF3->F3_VALMERC := Round(SF3->F3_VALMERC + nxDelta, 2)
				Else
					SF3->F3_VALMERC := Round(SF3->F3_VALMERC * nFator, 2)
				EndIf
			EndIf

			If lxDelta

				For nI := 1 To MAX_IMP

					cCpo := "F3_BASIMP" + cValToChar(nI)
					nPos := SF3->(FieldPos(cCpo))

					If nPos > 0
						nxVieja := SF3->(FieldGet(nPos))

						If ValType(nxVieja) == "N" .And. nxVieja != 0
							nxNueva := Round(nxVieja + nxDelta, 2)
							SF3->(FieldPut(nPos, nxNueva))

							cCpo := "F3_VALIMP" + cValToChar(nI)
							nPos := SF3->(FieldPos(cCpo))

							If nPos > 0
								nxImp := SF3->(FieldGet(nPos))
								If ValType(nxImp) == "N" .And. nxImp != 0
									SF3->(FieldPut(nPos, Round(nxImp * nxNueva / nxVieja, 2)))
								EndIf
							EndIf
						EndIf
					EndIf

				Next nI

			Else
				EscalaImp("SF3", "F3_", nFator)
			EndIf

			SF3->(MsUnLock())

			nRet++
		EndIf

		SF3->(DbSkip())
	EndDo

Return nRet


/*
-------------------------------------------------------------------------------
 EscalaImp - Arrastra BASIMPn y VALIMPn de la tabla/prefijo que se le pase.
             Las ALICUOTAS (ALQIMPn) NO se tocan.
             El registro tiene que venir con RecLock() ya hecho.

 DOS METODOS, igual que AjustaSF3   (13/12/2026)
 ----------------------------------------------
 Por defecto ESCALA por nFator, que es lo que se hizo siempre y es exacto
 mientras la base SEA la mercaderia.

 Con lxDelta le SUMA nxDelta a la base, sin tocar el flete. Se usa solo cuando
 el documento tiene flete, seguro o gastos: ahi la base es mercaderia + flete y
 escalar arrastra tambien el flete, que no cambio.

 El VALIMPn se mueve en la MISMA proporcion en que cambio SU PROPIA base, no
 con la alicuota, para conservar lo que haya armado el motor fiscal.

@param lxDelta  .T. = sumar nxDelta a la base en vez de escalarla
@param nxDelta  diferencia absoluta de mercaderia, ya redondeada a 2
-------------------------------------------------------------------------------
*/
Static Function EscalaImp(cTabela, cPref, nFator, lxDelta, nxDelta)
	Local nI      := 0
	Local nVal    := 0
	Local nPos    := 0
	Local cCpo    := ""
	Local nxVieja := 0
	Local nxNueva := 0

	Default lxDelta := .F.
	Default nxDelta := 0

	For nI := 1 To MAX_IMP

		nxVieja := 0
		nxNueva := 0

		cCpo := cPref + "BASIMP" + cValToChar(nI)
		nPos := (cTabela)->(FieldPos(cCpo))
		If nPos > 0
			nVal := (cTabela)->(FieldGet(nPos))
			If ValType(nVal) == "N" .And. nVal != 0
				nxVieja := nVal
				If lxDelta
					nxNueva := Round(nxVieja + nxDelta, 2)
				Else
					nxNueva := Round(nxVieja * nFator, 2)
				EndIf
				(cTabela)->(FieldPut(nPos, nxNueva))
			EndIf
		EndIf

		cCpo := cPref + "VALIMP" + cValToChar(nI)
		nPos := (cTabela)->(FieldPos(cCpo))
		If nPos > 0
			nVal := (cTabela)->(FieldGet(nPos))
			If ValType(nVal) == "N" .And. nVal != 0
				If lxDelta .And. nxVieja != 0
					(cTabela)->(FieldPut(nPos, Round(nVal * nxNueva / nxVieja, 2)))
				Else
					(cTabela)->(FieldPut(nPos, Round(nVal * nFator, 2)))
				EndIf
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
