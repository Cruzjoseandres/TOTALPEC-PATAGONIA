#include 'protheus.ch'
#include 'parmtype.ch'
#include "Topconn.ch"

/*
ÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜ
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ»±±
±±ºPE  ³ M410AGRV ºAutor  ³Erick Etcheverry ºFecha ³  11/12/17 			  º±±
±±						  												  ¹±±
±±ºDesc.     ³ Ejecutado antes de la grabación de la información		  º±±
±±ºDesc.     ³ de un Pedido de Venta		 							  º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ Totvs/UNION BONIFICACION MANUAL                            º±±
±±ÈÍÍÍÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¼±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/

user function M410AGRV()
	Local __aHeader := aHeader
	Local nQUANT   := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_QTDVEN"})
	Local nTOTAL   := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_VALOR"})
	Local nPRCVEN  := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_PRCVEN"})
	Local nPRUNIT  := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_PRUNIT"})
	Local nPPDESC  := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_DESCONT"})
	Local nPVDESC  := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_VALDESC"})
	Local nPPROD  := aScan(__aHeader,{|x| AllTrim(x[2]) == "C6_PRODUTO"})
	Local _nOper := PARAMIXB[1] //_nOper == 1 INCLUI 2 ALTERA 3 EXCLUI
	Local aArea := GetArea()
	Local nVlFretProt := 0
	Local i
	Local lSegPed	:= FWIsInCallStack("A468RemFut")
	Local lCopia := FWIsInCallStack("A410COPIA")

	// FLETE NUEVO ENCENDIDO: ESTE PRORRATEO NO VA MAS.
	//
	// Hasta el pase de Precio y Flete el flete se cobraba ACA, metiendolo adentro
	// del precio del item, y C5_FRETE quedaba en cero: por eso nunca llego flete
	// a la factura. El desarrollo nuevo lo deja APARTE en C5_FRETE, que es el
	// campo estandar y el que viaja a F2_FRETE.
	//
	// LOS DOS A LA VEZ LO COBRAN DOS VECES, porque este PE dispara con
	// M->C5_XFRETE > 0 y el motor nuevo escribe justo ese campo con su tarifa.
	//
	// MV_XFLECOM ES EL CONMUTADOR ENTRE LOS DOS CIRCUITOS, no solo el encendido
	// del nuevo: en "S" manda el nuevo y este PE se sale; en "N" vuelve este,
	// intacto, sin recompilar nada. Asi el volver atras del pase sigue siendo
	// mover un parametro.
	If AllTrim(SuperGetMV("MV_XFLECOM", .F., "N")) == "S"

		// DE PASO SE SELLA EL MODO DEL PEDIDO QUE NACE DE UNA COPIA (14/12/2026)
		//
		// A410Copia hereda C5_XFLEMOD del original con RegToMemory("SC5",.F.,.F.)
		// -no aplica el X3_RELACAO-, y A468RMFUT.PRW lo copia con PonerCab. Si el
		// original lo tenia vacio, el pedido nuevo nace vacio, y el vacio se
		// propaga a la copia de la copia y al remito de la copia.
		//
		// Para FlActiv ese campo vacio es la firma del pedido anterior al pase.
		// Un pedido nuevo con la firma equivocada quedaba a merced de lo que
		// diga FlFleAnt() cada vez que se lo abre, y eso es fragil: alcanza con
		// que alguien le borre el flete para que pase por viejo.
		//
		// Asi que si el pedido tiene flete APARTE -C5_FRETE cargado, que solo lo
		// escribe el motor nuevo- se le pone el modo y deja de ser dudoso.
		//
		// SE SELLA EN "2" y no en lo que tuviera el original, porque es el valor
		// con el que nace el campo por su X3_RELACAO y porque es lo que ya venia
		// aplicando FlModo(): esa funcion devuelve "1" solo con un "1" explicito,
		// asi que para el motor vacio y "2" eran lo mismo. El sellado no cambia
		// ninguna cuenta, cambia el diagnostico.
		//
		// NO SE SELLA SI NO HAY FLETE: un pedido viejo con el flete adentro del
		// precio tiene el motor apagado y C5_FRETE en cero, asi que no entra. Si
		// entrara, la proxima modificacion le cobraria el flete otra vez.
		If Type("M->C5_XFLEMOD") == "C" .And. Empty(AllTrim(M->C5_XFLEMOD)) .And. ;
		   Type("M->C5_FRETE") == "N" .And. Round(M->C5_FRETE, 2) != 0
			M->C5_XFLEMOD := "2"
		EndIf

		RestArea(aArea)
		Return
	EndIf
	///tratamiento del flete
	if lSegPed .OR. lCopia //si no es segundo pedido

		return

		RestArea(aArea)

	endif

	If _nOper == 1  //Incluir

		if M->C5_XFRETE > 0 //REALIZAMOS EL PRORRATEO DE PRECIOS

			for i:= 1 to len(aCols)

				nPrecVenAct = acols[i][nPRCVEN]  /// precio anterior de venta

				nPreLis = acols[i][nPRUNIT]

				nVlFretProt = M->C5_XFRETE  //valor que se va prorratear   flete 2 decimales

				nxPeso = Posicione("SB1", 1, xFilial("SB1") + aCols[i][nPPROD], "B1_XPESO")///ACTUALIZAR A B1_XPESO

				nCantPed = acols[i][nQUANT]

				nTotPeso = nxPeso * nCantPed  //total um kilos

				nTotProrr = round(nTotPeso * nVlFretProt , 4) //monto prorrateo para sumar

				nTotyFrete = round(acols[i][nTOTAL] + nTotProrr , 4 ) // nuevo total para luego sacar el precio


				//valor descuento
				nValDescAct = acols[i][nPVDESC]

				if nValDescAct > 0

					//nuevo % descuento
					acols[i][nPPDESC] = round((nValDescAct* 100) / (nTotyFrete + nValDescAct) ,2)

				endif

				//actualizamos el nuevo precio
				nActPreco = round(nTotyFrete / nCantPed , 4)

				nDifPrec = round(nActPreco - nPrecVenAct,4)

				acols[i][nPRUNIT] = round(nPreLis + nDifPrec , 4)

				acols[i][nPRCVEN] := nActPreco   //precio venta
				//acols[i][nPRUNIT] := nActPreco   ///precio lista
				acols[i][nTOTAL] := nTotyFrete

			next i

		endif

	elseif _nOper == 2

		if M->C5_XFRETE > 0 //REALIZAMOS EL PRORRATEO DE PRECIOS

			lPrecoAlt := .f.

			for i:= 1 to len(aCols)

				nVlFretProt = M->C5_XFRETE  //valor que se va prorratear   flete 2 decimales

				nxPeso = Posicione("SB1", 1, xFilial("SB1") + aCols[i][nPPROD], "B1_XPESO")///ACTUALIZAR A B1_XPESO

				nCantPed = acols[i][nQUANT]     ///SI NO TIENE PESO QUE NO HAGA NADA

				nTotPeso = nxPeso * nCantPed  //total um kilos

				nTotProrr = round(nTotPeso * nVlFretProt , 4) //monto prorrateo para sumar

				///recalculamos por el descuento
				nPreList = u_UPrecioProd(acols[i][nPPROD], M->C5_TABELA, M->C5_MOEDA)

				nTotPreL = round(nPreList * nCantPed,4) //total de precio lista

				///valor descuento
				nPrcDes = acols[i][nPVDESC]

				if nTotPreL - nPrcDes < 0
					lPrecoAlt := .t.

					nPrcDes := ROUND(nTotPreL * ( acols[i][nPPDESC] / 100),2)  ///nuevo valor de descuento por problema bajada de precio

				endif

				acols[i][nTOTAL] = nTotPreL - nPrcDes

				///obtuvimos los precios anteriores
				///ahora obtenemos el precio y aplicamos descuento
				nNuevoPrec = round(acols[i][nTOTAL] / nCantPed,4)

				nTotyFrete = round(acols[i][nTOTAL] + nTotProrr , 4 )

				nActPreco = round(nTotyFrete / nCantPed , 4)

				nDifPrec = round(nActPreco - nNuevoPrec,4)

				nTotyFrete = round(acols[i][nTOTAL] + nTotProrr , 4 ) // nuevo total para luego sacar el precio

				if nPrcDes > 0

					nVlrDesc = nPrcDes * 100

					acols[i][nPPDESC] = round(nVlrDesc / (nTotyFrete + nPrcDes),2)

				endif

				acols[i][nPRUNIT] = round(nPreList + nDifPrec , 4)
				acols[i][nPRCVEN] := nActPreco   //precio venta
				acols[i][nTOTAL] := nTotyFrete

			next i

			if lPrecoAlt
				alert("Precio alterado por lista de precio actualizada, revise pedido modificado")
			endif

		endif

	endif

	RestArea(aArea)

return
