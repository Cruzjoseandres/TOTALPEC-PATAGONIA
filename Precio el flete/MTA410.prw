#include 'protheus.ch'
#include 'parmtype.ch'
#include "topconn.ch"


/*
ÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜ
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ»±±
±±ºPrograma  MTA410    ºAutor  ³Erick Etcheverry    º Data ³  08/09/22   º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºDesc.     ³Punto de Entrada para validar el pedido de venta            º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ RESULTAR                                                   º±±
±±ÈÍÍÍÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¼±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/

User Function MTA410
	Local _lReturn := .T.
	Local _aArea    := GetArea()
	Local lBlind:= IsBlind()

	/*
	---- Compra Anticipada (MIT044 Bloque 3) --------------------------------
	Valida la cantidad contra el saldo previsto de ZY1, exige entrega futura y
	exige el almacen del circuito.

	Va PRIMERO, antes de todo lo demas, para que el usuario reciba el mensaje
	que explica el problema y no uno generico.

	Queda FUERA del IF de lBlind a proposito: un pedido generado por ExecAuto
	compromete mercaderia igual que uno digitado, y si no se valida, el saldo
	de ZY1 se puede pasar de largo sin que nadie se entere.

	Con MV_XCANTIC en N no hace nada.

	09/11/2026 - Traido de TOTALPEC PASAR\COMPRA ANTICIPADA\MTA410.prw al
	unificar las dos copias. Aquella estaba desactualizada: le faltaban
	ValidEstoq(), xValLote(), xValProdup() y xValDeposito(), que aca si estan.
	Esta es ahora la unica version; las dos carpetas tienen el mismo archivo.
	------------------------------------------------------------------------
	*/
	If FindFunction("U_CAVLDPV") .And. !U_CAVLDPV()
		RestArea(_aArea)
		Return .F.
	EndIf

	if !lBlind //es ciego esta generado por rutina automatica como venta futura?

		Begin Sequence

			If (INCLUI .Or. ALTERA ) .And. !ValidSerNf()    //Verifica se inseriu serie
				_lReturn := .F.
				BREAK
			EndIf

			// VALIDACIÓN DE PRECIOS - PARA TODOS LOS PEDIDOS
			If (INCLUI .Or. ALTERA) .And. !xValPrecios()
				_lReturn := .F.
				BREAK
			EndIf

			// 05/11/2026 COMPRA ANTICIPADA: bloque del circuito ANTERIOR (C5_XTPED '3') anulado. El circuito nuevo es C5_XTPED '2' y no usa lote ni reservas.
//			If M->C5_DOCGER == "3" .and. M->C5_XTPED == '3' .and. (INCLUI .Or. ALTERA)
//
//				If !xValDeposito()    //Valida estoque
//					_lReturn := .F.
//					BREAK
//				EndIf
//
//				//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//				//³Valida Lote que exista (EDUAR-11/04/2024) ³
//				//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
//
//				_lReturn := xValLote()
//				If !_lReturn
//					Return(_lReturn)
//				Endif
//
//				_lReturn := xValProdup()
//				If !_lReturn
//					Return(_lReturn)
//				Endif
//
//				If !ValidEstoq()    //Valida estoque
//					_lReturn := .F.
//					BREAK
//				EndIf
//
//			Endif

		End Sequence

	endif

	// ---- Composicion del Precio (MIT044 Bloque 3) --------------------------
	//
	// Trazabilidad de la cabecera: C5_XCANAL, C5_XJERARQ, C5_XCATCR,
	// C5_XCONDPG y el memo C5_XDETPRC.
	//
	// Va aca y no en el punto de entrada del precio porque A410TudOk corre UNA
	// sola vez, con el cliente, el vendedor, la lista y la condicion de pago ya
	// definitivos, y antes de grabar. El punto de entrada, en cambio, corre una
	// vez por item y solo puede devolver un numero.
	//
	// U_PrTrzGr() devuelve siempre .T. y no valida nada: es trazabilidad, no
	// puede impedir que se grabe el pedido. Queda fuera del IF de lBlind a
	// proposito, para que la venta futura y el presupuesto efectivizado tambien
	// dejen registrado como se compuso el precio.
	//
	// Con MV_XPRCCOM en N no hace nada.
	// -----------------------------------------------------------------------
	If _lReturn .And. FindFunction("U_PrTrzGr")
		U_PrTrzGr()
	EndIf

	RestArea(_aArea)

Return _lReturn

//Valida preenchimento do campo C5_XSERIEE para serie a facturar
Static Function ValidSerNf()
	Local _lRet	:=	.T.

	If Empty(M->C5_XSERIEE) .and. M->C5_DOCGER <> '2'   //M->C5_DOCGER = '3'	.And.
		Alert("Informar el campo serie")
		_lRet	:=	.F.
	EndIf

Return _lRet


Static Function ValidEstoq()

	Local   _lRet       :=  .t.
	Local   _i
	Local   _cErros     :=  ""

	For _i:=1 To Len(aCols)

		If ATail(aCols[_i])//borrado
			Loop
		EndIf

		_cFilDes    :=   xFilial("SC6")
		_cProd      :=   GdFieldGet("C6_PRODUTO",_i)
		_cLocal     :=   GdFieldGet("C6_LOCAL",_i)
		_nQuant     :=   GdFieldGet("C6_QTDVEN",_i)
		_cLote      :=   GdFieldGet("C6_XLOTECT",_i)

		If SB1->(!DbSeek(xFilial("SB1")+_cProd))
			Alert("Produto não encontrado na tabela SB1: "+_cProd)
			Return .F.
		EndIf

		If SB1->B1_RASTRO = 'L'
			_aParams := {_cFilDes,_cProd,_cLocal,_cLote}
			_cQuery :=  "SELECT B8_SALDO QUANT,B8_EMPENHO EMPENHO "
			_cQuery +=  " FROM "+RetSqlName("SB8")+" SB8 "
			_cQuery +=  " WHERE B8_FILIAL = ? AND B8_PRODUTO = ? AND B8_LOCAL = ? "
			_cQuery +=  "  AND B8_LOTECTL = ? AND SB8.D_E_L_E_T_ = ' ' "
		Else
			_aParams := {_cFilDes,_cProd,_cLocal}
			_cQuery :=  "SELECT B2_QATU QUANT,B2_RESERVA EMPENHO "
			_cQuery +=  " FROM "+RetSqlName("SB2")+" SB2 "
			_cQuery +=  " WHERE B2_FILIAL = ? AND B2_COD = ? AND B2_LOCAL = ? "
			_cQuery +=  "   AND SB2.D_E_L_E_T_ = ' ' "
		EndIf

		DBUseArea(.T., "TOPCONN", TCGenQry2(NIL,NIL,_cQuery, _aParams ), "_TMP" , .F., .T. )

		If _TMP->(!Eof())
			_nSaldo :=  _TMP->QUANT-_TMP->EMPENHO
		Else
			_nSaldo :=  0
		Endif

		If _nQuant > _nSaldo

			If  Empty(_cErros)
				//MD-08/04/2022 - Ajustar idioma
				_cErros +=  "Los artículos no estan disponibles en stock: "+CHR(13)+CHR(10)+CHR(13)+CHR(10)
			EndIf

			_cErros += _cProd+" "+_cLote +CHR(13)+CHR(10)

		EndIf

		_TMP->(DbCloseArea())

	Next

	If !Empty(_cErros)
		Aviso("Atención ",_cErros,{"OK"},3)
		_lRet   :=  .F.
	EndIf

Return _lRet

Static Function xValLote()
	Local nI 		:= 0
	Local cProd		:= ""
	Local cLote		:= ""
	Local dDtVto	:= ""
	Local cLocal	:= ""
	Local cFilPrd	:= ""
	Local cMensage	:= ""
	Local lRet		:= .T.

	For nI:=1 To Len(aCols)
		If !ATail(aCols[nI])//SI ESTA BORRADO?
			cProd	:= GdFieldGet("C6_PRODUTO"	,nI)
			cLote	:= GdFieldGet("C6_XLOTECT"	,nI)
			dDtVto	:= GdFieldGet("C6_XDTVALI"	,nI)
			cLocal	:= GdFieldGet("C6_LOCAL"	,nI)
			cFilPrd	:= xFilial("SC6")

			SB1->(DbSetOrder(1))
			SB1->(DbSeek(xFilial("SB1")+cProd))

			If SB1->B1_RASTRO == "L"
				If Empty(cLote) .OR. Empty(dDtVto)
					cMensage := "El Producto '" + cProd + "' controla LOTE" + CRLF
					cMensage += "Sin embargo no fue informado el Lote /Vencto'" + CRLF
					cMensage += "Favor volver a seleccionar el Producto desde la consulta"
					lRet := .F.
					Aviso("Validación Producto",cMensage,{"Ok"})
				Else
					DbSelectArea("SB8")
					DbSetOrder(3)
					If !DbSeek(cFilPrd + cProd + cLocal + cLote)
						cMensage := "El Producto '" + cProd + "' controla LOTE" + CRLF
						cMensage += "Sin embargo no fue encontrado en SB8 -Producto /Almacén /Lote" + CRLF
						cMensage += "Favor volver a seleccionar el Producto desde la consulta"
						lRet := .F.
						Aviso("Validación Producto",cMensage,{"Ok"})
					EndIf
				Endif
			EndIf

			If SB1->B1_RASTRO == "N"
				If !Empty(cLote) .OR. !Empty(dDtVto)
					cMensage := "El Producto '" + cProd + "' No controla LOTE" + CRLF
					cMensage += "Sin embargo fue informado el Lote '"+ cLote + "'" + CRLF
					cMensage += "Desea limpiar estos datos? "

					If Aviso("Validación Producto",cMensage,{"Si","No"}) == 1
						GdFieldPut("C6_XLOTECT"	,Space(TamSX3("C6_XLOTECT")[1])	,nI)
						GdFieldPut("C6_XDTVALI"	,Space(TamSX3("C6_XDTVALI")[1])	,nI)
					Else
						lRet := .F.
					Endif
				Endif
			Endif

		Endif
	Next nI
Return(lRet)

Static Function xValProdup()
	Local nI 		:= 0
	Local cProd		:= ""
	Local cLote		:= ""
	Local cLocal	:= ""
	Local cMensage	:= ""
	Local lRet		:= .T.

	Local nPProd    := aScan(aHeader,{|x| AllTrim(x[2])=="C6_PRODUTO" })
	Local nxLote    := aScan(aHeader,{|x| AllTrim(x[2])=='C6_XLOTECT' })
	Local nxLocal   := aScan(aHeader,{|x| AllTrim(x[2])=='C6_LOCAL' })

	//C6_PRODUTO C6_XLOCAL C6_XLOTE
	///recorremos y validamos
	if nPProd > 0 .and. nxLote > 0 .and. nxLocal > 0

		For nI:=1 To Len(aCols)

			If !ATail(aCols[nI]) //si es borrado, ignorar

				cProd	:= aCols[nI][nPProd]
				cLote	:= aCols[nI][nxLote]
				cLocal	:= aCols[nI][nxLocal]

				nPos := aScan(aCols,{|x| AllTrim(x[nPProd])== alltrim(cProd) .and. AllTrim(x[nxLote])== alltrim(cLote) .and. AllTrim(x[nxLocal])== alltrim(cLocal) },nI+1)

				If nPos > 0

					if !ATail(aCols[nPos]) //si es diferente de borrado, ignorar

						cMensage := "El Producto '" + cProd + "' con lote '"+ cLote + "' " +CRLF
						cMensage += "se encuentra duplicado con los datos de lote y deposito" + CRLF
						cMensage += "Favor volver a seleccionar otro Producto/Lote desde la consulta"

						Aviso("Validación Producto",cMensage,{"Ok"})

						return .f.
					endif

				EndIf
			ENDIF

		Next nI

	endif
Return(lRet)

Static Function xValDeposito()
	Local nI 		:= 0
	Local cLocal	:= ""
	Local lRet		:= .T.

	Local nxLocal   := aScan(aHeader,{|x| AllTrim(x[2])=='C6_LOCAL' })

	//C6_PRODUTO C6_XLOCAL C6_XLOTE
	///recorremos y validamos
	if nxLocal > 0

		For nI:=1 To Len(aCols)

			If !ATail(aCols[nI]) //si es borrado, ignorar

				cLocal	:= aCols[nI][nxLocal]

				if ALLTRIM(GetNewPar("MV_XDEVAFU", "VA00")) <> ALLTRIM(cLocal) // EL DEPOSITO NO ES CA00 ?
					Aviso("Validación Deposito","Para este tipo de pedido, informe el deposito compra anticipada",{"Ok"})
					lRet := .F.
				endif

			ENDIF

		Next nI

	endif
Return(lRet)


//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//³Valida que el precio del PV esten rellenados (Efrain-15/08/2025)³
//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
Static Function xValPrecios()
	Local nI         := 0
	Local nPrcVen    := 0
	Local nPrUnit    := 0
	Local cMensage   := ""
	Local lRet       := .T.

	// Obtener posiciones de los campos en aHeader
	Local nPosPrcVen := aScan(aHeader,{|x| AllTrim(x[2])=="C6_PRCVEN" })
	Local nPosPrUnit := aScan(aHeader,{|x| AllTrim(x[2])=="C6_PRUNIT" })

	// Recorrer todos los items del pedido
	For nI := 1 To Len(aCols)

		If !ATail(aCols[nI]) // Si NO esta borrado

			nPrcVen  := aCols[nI][nPosPrcVen]
			nPrUnit  := aCols[nI][nPosPrUnit]

			// Validar C6_PRCVEN
			If nPrcVen <= 0
				cMensage += "Precio de venta no rellenado."

				Aviso("Validación Precio",cMensage,{"Ok"})
				lRet := .F.
				Exit
			EndIf

			// Validar C6_PRUNIT
			If nPrUnit <= 0

				cMensage += "Precio unitario no rellenado."

				Aviso("Validación Precio",cMensage,{"Ok"})
				lRet := .F.
				Exit
			EndIf

		EndIf

	Next nI

Return lRet
