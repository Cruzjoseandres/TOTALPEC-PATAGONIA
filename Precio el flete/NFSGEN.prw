#include 'protheus.ch'

/*
=============================================================================
===Programa  = NFSGEN     =Autor = ERICK ETCHEVERRY  =Fecha = 07/12/2026  ===
=============================================================================
===Desc.     = "Facturas generadas": el aviso PROPIO que reemplaza a la    ===
===          = ventana "Facturas que se generaran" del estandar.          ===
===          =                                                            ===
===          = Lo llama factdire DESPUES de a468NFatura, cuando la SF2    ===
===          = y la SE1 ya estan grabadas y cuadradas.                    ===
=============================================================================

POR QUE SE CAMBIO LA VENTANA DEL ESTANDAR POR ESTA
--------------------------------------------------
La ventana del padrao (a468nNotas, mata468n.prx 7810) muestra un PREVIO que
NO coincide con la factura:

    mata468n.prx 10285   nPrcVen := xmoeda(...precio..., aTamSx3Prc[2]+1, tasa)
    mata468n.prx 10286   nPrcVen := Round(nPrcVen, aTamSx3Prc[2])   <- 6 decimales
    mata468n.prx 10305   nVlrTot := C9_QTDLIB * nPrcVen

O sea convierte el precio con 6 decimales y recien despues multiplica:

    20,65 x 12,07 = 249,245500   ->   x 40 = 9.969,82   + flete 2.414,00
                                             = 12.383,82     <- lo que mostraba

La factura, en cambio, redondea el UNITARIO a 2 decimales porque asi lo pide
el SIAT (ver MSD2460):

    Round(249,2455 , 2) = 249,25  ->   x 40 = 9.970,00  + flete 2.414,00
                                             = 12.384,00     <- lo que sale

Los dos numeros son correctos en su propio criterio, pero el de la ventana no
se graba en ninguna parte, y al cajero y a la contadora les quedaba la duda.

Corregir el numero DE ESA ventana no se puede: aFacs, aTitles y aSizes son
LOCAL de a468nNotas, y entre que se arma el array (8092) y el Activate (8235)
no hay ningun ExistBlock. El unico PE de esa funcion, A468VNUM (8362), corre
DESPUES de cerrarla.

Por eso se la oculta con lMSAuto (ver factdire) y se muestra esta, que lee los
valores YA GRABADOS: el mismo numero que la factura, el titulo y el asiento.

=============================================================================
===Funciones = U_NFSPrev(cPed)  la ventana ANTES de facturar. Devuelve:   ===
===          =    1 = facturar SIN la ventana del estandar                ===
===          =    2 = facturar MOSTRANDO la del estandar (para ajustar)   ===
===          =    0 = no facturar                                         ===
===          =                                                            ===
===          = U_NFSGen(cPed)   el aviso DESPUES, con el numero y el      ===
===          =                  importe ya grabados.                      ===
=============================================================================
===Parametros= MV_XVERNFS  "S" = mostrar SIEMPRE la del estandar y no     ===
===          =                   preguntar nada (vuelve al comportamiento ===
===          =                   anterior). Default: no.                  ===
===          = MV_XVERNFG  "S" = mostrar TAMBIEN el aviso de despues.     ===
===          =                   Default: no, para no dar dos clics por   ===
===          =                   factura.                                 ===
===          =                                                            ===
===          = Ninguno necesita existir en el SX6: se leen con SuperGetMV ===
===          = y su valor por omision. Crearlos en el Configurador recien ===
===          = cuando haya que cambiarlos.                                ===
=============================================================================
===Uso       = TOTALPEC - MIT044 Composicion de Precio y Flete            ===
=============================================================================
*/

#DEFINE NFG_PARAM   'MV_XVERNFG'    // 'N' = no mostrar este aviso

//-----------------------------------------------------------------------------
// U_NFSPrev - LA VENTANA DE ANTES. Es la que decide el circuito.
//
//   1 = facturar y NO mostrar la del estandar
//   2 = facturar MOSTRANDO la del estandar (boton "Cambiar serie / numero")
//   0 = no facturar
//
// POR QUE EL BOTON EN VEZ DE HACER UNA PANTALLA DE EDICION PROPIA
//
// Cambiar el numero de factura NO es escribir un campo: el estandar lo saca
// de la SX5, lo valida contra el control de folios (a468nChkNum) y, si choca,
// abre su propio circuito de renumeracion (a468nGetNum, mata468n.prx 8296).
// Rehacer eso por afuera es jugar con numeracion fiscal: numeros repetidos o
// salteados. Entonces no se rehace nada: el boton devuelve 2, factdire deja
// lMSAuto en .F. y aparece la ventana del estandar ENTERA, con su doble clic
// y su validacion intactos.
//
// En el camino normal -Confirmar- esa ventana no se ve, y con ella no se ve
// el previo que no cuadra (ver el comentario de arriba).
//
// MV_XVERNFS = "S" saltea esta ventana y va derecho a la del estandar.
//-----------------------------------------------------------------------------
User Function NFSPrev(cxPed)

	Local nxRet := 1

	Default cxPed := ''

	// Sin pantalla -job, ExecAuto, WebService- se factura sin preguntar
	If IsBlind()
		Return 1
	EndIf

	// Vuelta al comportamiento anterior, sin compilar nada
	If AllTrim(Upper(SuperGetMV('MV_XVERNFS', .F., 'N'))) == 'S'
		Return 2
	EndIf

	If Empty(cxPed)
		Return 1
	EndIf

	nxRet := NFGPrTel(cxPed)

Return nxRet

//-----------------------------------------------------------------------------
// NFGPrTel - El dialogo de antes.
//
// A PROPOSITO SE PARECE A LA DEL ESTANDAR: mismo titulo, mismo browse, mismas
// medidas (mata468n.prx 8207-8233) y las mismas columnas. Al cajero le tiene
// que resultar la de siempre. Las dos diferencias son:
//
//   1) el VALOR BRUTO esta calculado como lo hace la factura -el unitario
//      redondeado a 2 decimales por el SIAT, ver MSD2460-, no con 6 decimales
//      como el previo del estandar;
//   2) hay un boton "Ajustar serie / numero" que trae la ventana del estandar
//      entera cuando hay que tocar algo.
//
// EL NUMERO DE FACTURA ES UNA PREVISION. Lo asigna el estandar al grabar,
// contra la SX5 y el control de folios: aca solo se LEE el proximo de la serie
// para mostrarlo, no se consume ni se reserva nada. Por eso la leyenda de
// abajo lo dice con todas las letras.
//-----------------------------------------------------------------------------
Static Function NFGPrTel(cxPed)

	Local oxDlg  := Nil
	Local oxLbx  := Nil
	Local nxRet  := 0
	Local nxTasa := 0
	Local nxMoe  := 1
	Local nxTot  := 0
	Local cxSer  := ''
	Local axFila := {}
	Local axTit  := {}
	Local axTam  := {}
	Local cxPic  := PesqPict('SF2', 'F2_VALBRUT')
	Local cxNota := ''

	If Select('SC5') == 0
		ConOut('[NFSGEN] SC5 cerrada. Se factura sin preguntar.')
		Return 1
	EndIf

	nxMoe  := SC5->C5_MOEDA
	nxTasa := IIf(SC5->(FieldPos('C5_TXMOEDA')) > 0, SC5->C5_TXMOEDA, 0)

	If SC5->(FieldPos('C5_XSERIEE')) > 0
		cxSer := AllTrim(SC5->C5_XSERIEE)
	EndIf

	nxTot := NFGPrTot(cxPed, nxMoe, nxTasa)

	axTit := {'Factura', 'Serie', 'Cliente', 'Suc', 'Nombre', ;
	          'Cond. de pago', 'Valor Bruto', 'Total Factura'}
	axTam := {65, 22, 32, 16, 85, 50, 52, 52}

	AAdd(axFila, { NFGPrNum(cxSer), ;
	               cxSer, ;
	               SC5->C5_CLIENTE, ;
	               SC5->C5_LOJACLI, ;
	               Posicione('SA1', 1, xFilial('SA1') + SC5->C5_CLIENTE + ;
	                         SC5->C5_LOJACLI, 'A1_NREDUZ'), ;
	               Posicione('SE4', 1, xFilial('SE4') + SC5->C5_CONDPAG, 'E4_DESCRI'), ;
	               nxTot, ;
	               nxTot } )

	cxNota := 'Importes con el unitario a 2 decimales, igual que la factura. ' + ;
	          'El numero es el proximo de la serie: lo asigna el sistema al grabar.'

	DEFINE MsDialog oxDlg FROM 91, 61 TO 400, 861 TITLE 'Facturas que se generaran' PIXEL

	@ 03, 05 TO 130, 395 PIXEL OF oxDlg

	oxLbx := TWBrowse():New(07, 07, 385, 118, , axTit, axTam, oxDlg, ;
	                        , , , , , , , , , , , .F., , .T., , .F., , , )

	oxLbx:SetArray(axFila)

	oxLbx:bLine := {|| { axFila[oxLbx:nAt, 1], ;
	                     axFila[oxLbx:nAt, 2], ;
	                     axFila[oxLbx:nAt, 3], ;
	                     axFila[oxLbx:nAt, 4], ;
	                     axFila[oxLbx:nAt, 5], ;
	                     axFila[oxLbx:nAt, 6], ;
	                     Transform(axFila[oxLbx:nAt, 7], cxPic), ;
	                     Transform(axFila[oxLbx:nAt, 8], cxPic) } }

	@ 135, 010 SAY cxNota OF oxDlg PIXEL SIZE 210, 018

	@ 136, 230 BUTTON 'Ok'                      SIZE 040, 013 ;
	           ACTION (nxRet := 1, oxDlg:End()) OF oxDlg PIXEL
	@ 136, 275 BUTTON 'Ajustar serie / numero'  SIZE 075, 013 ;
	           ACTION (nxRet := 2, oxDlg:End()) OF oxDlg PIXEL
	@ 136, 355 BUTTON 'Anular'                  SIZE 035, 013 ;
	           ACTION (nxRet := 0, oxDlg:End()) OF oxDlg PIXEL

	ACTIVATE MsDialog oxDlg CENTERED

Return nxRet

//-----------------------------------------------------------------------------
// NFGPrNum - El PROXIMO numero de la serie, solo para mostrarlo.
//
// Mismo camino que el estandar (mata468n.prx 7995): SX5, tabla '01' + serie.
// NO consume ni reserva nada: si entre esta ventana y el grabado se factura
// otra cosa, el definitivo sera otro. Por eso la pantalla avisa que es el
// proximo de la serie y no el numero final.
//
// Si algo no esta como se espera se devuelve vacio: es una columna de aviso,
// no puede cortar una facturacion.
//-----------------------------------------------------------------------------
Static Function NFGPrNum(cxSer)

	Local cxNum  := ''
	Local cxDes  := ''
	Local cxKey  := ''
	Local nxTam  := 0
	Local axArea := GetArea()
	Local axSX5  := Nil

	If Empty(cxSer)
		RestArea(axArea)
		Return ''
	EndIf

	If Select('SX5') == 0
		DbSelectArea('SX5')
	EndIf

	axSX5 := SX5->(GetArea())
	nxTam := TamSX3('F2_DOC')[1]
	cxKey := xFilial('SX5') + PadR('01', TamSX3('X5_TABELA')[1]) + PadR(cxSer, TamSX3('X5_CHAVE')[1])

	SX5->(DbSetOrder(1))

	If SX5->(DbSeek(cxKey))
		cxDes := AllTrim(X5Descri())
		If !Empty(cxDes)
			If FindFunction('LocConvNota')
				cxNum := LocConvNota(cxDes, nxTam)
			Else
				cxNum := StrZero(Val(cxDes), nxTam)
			EndIf
		EndIf
	EndIf

	SX5->(RestArea(axSX5))
	RestArea(axArea)

Return cxNum
//-----------------------------------------------------------------------------
// NFGPrTot - El total del pedido en bolivianos, con la cuenta de la FACTURA.
//
// Es la MISMA cuenta que hace FLRODAP en el pie del pedido y PEDVEN en el
// impreso: el unitario se redondea a 2 decimales ANTES de multiplicar por la
// cantidad, porque es lo que hace la factura por el SIAT (ver MSD2460).
//
// Se lee la SC6 y no la SC9, aunque la SC9 seria lo que realmente se factura:
// factdire cierra la SC9 (DbCloseArea) antes de llamar a a468NFatura, asi que
// a esta altura ya no esta. Por eso la etiqueta dice "Total del pedido" y la
// pantalla avisa que una facturacion parcial sale por menos.
//-----------------------------------------------------------------------------
Static Function NFGPrTot(cxPed, nxMoe, nxTasa)

	Local nxMerc  := 0
	Local nxTot   := 0
	Local nxBruOr := 0
	Local nxNetOr := 0
	Local nxDesBs := 0
	Local axSC6   := Nil

	If Select('SC6') == 0
		ConOut('[NFSGEN] SC6 cerrada. No se puede calcular el total del pedido.')
		Return 0
	EndIf

	axSC6 := SC6->(GetArea())

	SC6->(DbSetOrder(1))   // C6_FILIAL+C6_NUM+C6_ITEM+C6_PRODUTO

	If SC6->(DbSeek(xFilial('SC6') + cxPed))
		While !SC6->(Eof()) .And. SC6->C6_FILIAL == xFilial('SC6') .And. SC6->C6_NUM == cxPed

			// Item cancelado: no se factura
			If SC6->(FieldPos('C6_BLQ')) > 0 .And. AllTrim(SC6->C6_BLQ) == 'R'
				SC6->(DbSkip())
				Loop
			EndIf

			// C6_PRCVEN y C6_VALOR ya incluyen el descuento de item (C6_VALDESC):
			// no se vuelve a restar para evitar doble descuento.
			If nxMoe > 1 .And. nxTasa > 0
				// Con descuento de linea (C6_PRUNIT > C6_PRCVEN), la factura
				// (MATA468N + MSD2460) redondea a 2 dec. el precio de lista
				// y resta el descuento (bruto - neto). Sin descuento, igual que antes.
				If SC6->C6_PRUNIT > 0 .And. SC6->C6_PRUNIT > SC6->C6_PRCVEN
					nxBruOr := Round(SC6->C6_PRUNIT * nxTasa * SC6->C6_QTDVEN, 2)
					nxNetOr := Round(SC6->C6_PRCVEN * nxTasa * SC6->C6_QTDVEN, 2)
					nxDesBs := Round(nxBruOr - nxNetOr, 2)
					nxMerc  += Round(Round(Round(SC6->C6_PRUNIT * nxTasa, 2) * SC6->C6_QTDVEN, 2) - nxDesBs, 2)
				Else
					// El unitario YA redondeado a 2, como en la factura
					nxMerc += Round(Round(SC6->C6_PRCVEN * nxTasa, 2) * SC6->C6_QTDVEN, 2)
				EndIf
			Else
				nxMerc += SC6->C6_VALOR
			EndIf

			SC6->(DbSkip())
		EndDo
	EndIf

	SC6->(RestArea(axSC6))

	If nxMoe > 1 .And. nxTasa > 0
		nxTot := Round(nxMerc + Round(SC5->C5_FRETE * nxTasa, 2), 2)
	Else
		nxTot := Round(nxMerc + SC5->C5_FRETE, 2)
	EndIf

Return nxTot

//-----------------------------------------------------------------------------
// U_NFSGen - Muestra las facturas generadas para un pedido.
//
// Devuelve .T. si llego a mostrar la ventana. NUNCA corta nada ni modifica
// nada: es un aviso, la factura ya esta hecha.
//-----------------------------------------------------------------------------
User Function NFSGen(cxPed)

	Local axFact := {}
	Local axArea := GetArea()

	Default cxPed := ''

	If Empty(cxPed)
		Return .F.
	EndIf

	// Sin pantalla -job, ExecAuto, WebService- no hay a quien avisarle
	If IsBlind()
		Return .F.
	EndIf

	// Apagado por default: la ventana que decide el circuito es la PREVIA
	// (U_NFSPrev). Esta se enciende con MV_XVERNFG = "S" cuando se quiera ver
	// ademas el numero de factura definitivo.
	If AllTrim(Upper(SuperGetMV(NFG_PARAM, .F., 'N'))) != 'S'
		Return .F.
	EndIf

	// Los dos alias tienen que estar abiertos. En factdire este aviso va ANTES
	// de ajustarD2_UDESC justamente por eso: esa rutina termina con
	// SD2->(DbCloseArea()). Si igual llegan cerrados, se avisa y se sale: un
	// aviso no puede tumbar una facturacion que ya quedo bien grabada.
	If Select('SD2') == 0 .Or. Select('SF2') == 0
		ConOut('[NFSGEN] SD2 o SF2 cerradas. No se muestra el aviso del pedido ' + ;
		       AllTrim(cxPed))
		Return .F.
	EndIf

	axFact := NFGBusca(cxPed)

	If Len(axFact) == 0
		RestArea(axArea)
		Return .F.
	EndIf

	NFGTela(cxPed, axFact)

	RestArea(axArea)

Return .T.

//-----------------------------------------------------------------------------
// NFGBusca - Las facturas generadas para el pedido.
//
// Se entra por la SD2 con el indice 20 (D2_FILIAL+D2_PEDIDO) y se juntan los
// documentos distintos: es EL MISMO recorrido que hacen ajustarSE1 y
// ajustarD2_UDESC en factdire, asi las tres rutinas ven las mismas facturas.
//
// Cada fila queda:
//   1 documento  2 serie  3 cliente  4 sucursal
//   5 nombre     6 condicion de pago
//   7 valor bruto (F2_VALBRUT)       8 total a cobrar (F2_VALFAT)
//-----------------------------------------------------------------------------
Static Function NFGBusca(cxPed)

	Local axRet  := {}
	Local axDoc  := {}
	Local cxK    := ''
	Local nxI    := 0
	Local axSD2  := SD2->(GetArea())
	Local axSF2  := SF2->(GetArea())

	SD2->(DbSetOrder(20))

	If SD2->(DbSeek(xFilial('SD2') + cxPed))
		While !SD2->(Eof()) .And. SD2->D2_PEDIDO == cxPed
			cxK := SD2->D2_DOC + '|' + SD2->D2_SERIE + '|' + ;
			       SD2->D2_CLIENTE + '|' + SD2->D2_LOJA
			If aScan(axDoc, {|x| x == cxK}) == 0
				AAdd(axDoc, cxK)
				AAdd(axRet, {SD2->D2_DOC, SD2->D2_SERIE, ;
				             SD2->D2_CLIENTE, SD2->D2_LOJA})
			EndIf
			SD2->(DbSkip())
		EndDo
	EndIf

	SF2->(DbSetOrder(1))   // F2_FILIAL+F2_DOC+F2_SERIE+F2_CLIENTE+F2_LOJA

	For nxI := 1 To Len(axRet)

		If SF2->(MsSeek(xFilial('SF2') + axRet[nxI][1] + axRet[nxI][2] + ;
		                axRet[nxI][3] + axRet[nxI][4]))

			AAdd(axRet[nxI], Posicione('SA1', 1, xFilial('SA1') + ;
			                 SF2->F2_CLIENTE + SF2->F2_LOJA, 'A1_NREDUZ'))
			AAdd(axRet[nxI], Posicione('SE4', 1, xFilial('SE4') + ;
			                 SF2->F2_COND, 'E4_DESCRI'))
			AAdd(axRet[nxI], SF2->F2_VALBRUT)

			If SF2->(FieldPos('F2_VALFAT')) > 0
				AAdd(axRet[nxI], SF2->F2_VALFAT)
			Else
				AAdd(axRet[nxI], SF2->F2_VALBRUT)
			EndIf

		Else
			// No deberia pasar, pero antes que reventar el array se completa
			AAdd(axRet[nxI], '')
			AAdd(axRet[nxI], '')
			AAdd(axRet[nxI], 0)
			AAdd(axRet[nxI], 0)
		EndIf

	Next nxI

	SF2->(RestArea(axSF2))
	SD2->(RestArea(axSD2))

Return axRet

//-----------------------------------------------------------------------------
// NFGTela - El dialogo.
//
// Las medidas son las del dialogo del estandar (mata468n.prx 8207-8233), solo
// mas ancho porque van dos columnas mas. Un solo boton: la factura ya esta
// grabada, aca no hay nada que confirmar ni que anular.
//-----------------------------------------------------------------------------
Static Function NFGTela(cxPed, axFact)

	Local oxDlg := Nil
	Local oxLbx := Nil
	Local axTit := {}
	Local axTam := {}
	Local cxPic := PesqPict('SF2', 'F2_VALBRUT')
	Local cxTit := 'Facturas generadas  -  Pedido ' + AllTrim(cxPed)

	axTit := {'Factura', 'Serie', 'Cliente', 'Suc', 'Nombre', ;
	          'Cond. de pago', 'Valor Bruto', 'Total Factura'}
	axTam := {40, 20, 35, 15, 85, 55, 50, 50}

	DEFINE MsDialog oxDlg FROM 91, 61 TO 400, 841 TITLE cxTit PIXEL

	@ 03, 05 TO 130, 385 PIXEL OF oxDlg

	oxLbx := TWBrowse():New(07, 07, 375, 120, , axTit, axTam, oxDlg, ;
	                        , , , , , , , , , , , .F., , .T., , .F., , , )

	oxLbx:SetArray(axFact)

	oxLbx:bLine := {|| { axFact[oxLbx:nAt, 1], ;
	                     axFact[oxLbx:nAt, 2], ;
	                     axFact[oxLbx:nAt, 3], ;
	                     axFact[oxLbx:nAt, 4], ;
	                     axFact[oxLbx:nAt, 5], ;
	                     axFact[oxLbx:nAt, 6], ;
	                     Transform(axFact[oxLbx:nAt, 7], cxPic), ;
	                     Transform(axFact[oxLbx:nAt, 8], cxPic) } }

	@ 135, 010 SAY 'Importes YA GRABADOS: es lo que dice la factura, el titulo y el asiento.' ;
	           OF oxDlg PIXEL SIZE 300, 008

	DEFINE SBUTTON FROM 135, 340 TYPE 1 ACTION oxDlg:End() ENABLE OF oxDlg PIXEL

	ACTIVATE MsDialog oxDlg CENTERED

Return .T.
