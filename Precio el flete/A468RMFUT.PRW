/**
* @author: Denar Terrazas Parada
* @since: 04/07/2022
* @description: Punto de entrada para el 2do pedido de venta futura.
* @help: https://tdn.totvs.com/pages/releaseview.action?pageId=6784046 
*        https://centraldeatendimento.totvs.com/hc/es/articles/4402124206615-Cross-Segmentos-TOTVS-BackOffice-L%C3%ADnea-Protheus-MI-Facturaci%C3%B3n-SIGAFAT-Uso-de-Punto-de-Entrada-A468RMFUT
*/

///OJO LOS DISPARADORES MOVIAN LOS VALORES
User Function A468RMFUT()
	Local aArea 	:= GetArea()
	Local aCabPV    := PARAMIXB[1]
	Local aItemPV   := PARAMIXB[2]
	Local nI
	Local nPosNum	:= 0
	Local nPosItem := 0
	Local nPosLocal := 0
	Local nPosProd := 0
	Local cxPedAnt := SC5->C5_NUM


	AADD(aCabPV, {"C5_XNOTAEF",  SF2->F2_DOC  , NIL})//Campo personalizado - Depósito
	AADD(aCabPV, {"C5_XSERIEF",  SF2->F2_SERIE  , NIL})//Campo personalizado - Serie Factura
	AADD(aCabPV, {"C5_XTPED"  ,  SC5->C5_XTPED  , NIL})
	AADD(aCabPV, {"C5_XTIPO"  ,  SC5->C5_XTIPO  , NIL})
	AADD(aCabPV, {"C5_CONDPAG",  SC5->C5_CONDPAG, NIL})
	AADD(aCabPV, {"C5_ULOCAL",  SC5->C5_ULOCAL, NIL})
	AADD(aCabPV, {"C5_XDEPDES",  SC5->C5_XDEPDES, NIL})
	AADD(aCabPV, {"C5_TABELA",  SC5->C5_TABELA, NIL})
	AADD(aCabPV, {"C5_FECENT",  SC5->C5_FECENT, NIL})

	//-- EL 2do PEDIDO QUEDA IGUAL QUE EL 1ro (22/10/2026, pedido del usuario).
	//
	//   La moneda y su cotizacion van PRIMERO y no son un adorno: los importes
	//   que se copian mas abajo estan expresados en la moneda del 1er pedido.
	//   Si el 2do naciera en otra, o con la cotizacion del dia en que se genera
	//   -que puede ser un mes despues-, los numeros copiados significarian otra
	//   cosa.
	//
	//   Despues el flete: el importe de cabecera, el peso bruto, el tipo de
	//   flete -sin el, el estandar no lo pasa a la factura en Bolivia- y los
	//   tres codigos de logistica con la tarifa.
	//
	//   Van por PonerCab y no con AADD directo para que un ambiente que todavia
	//   no tenga el bloque de flete instalado no reviente aca: si el campo no
	//   existe en la SC5, se saltea.
	PonerCab(aCabPV, "C5_MOEDA"  )
	PonerCab(aCabPV, "C5_TXMOEDA")
	PonerCab(aCabPV, "C5_FRETE"  )
	PonerCab(aCabPV, "C5_PBRUTO" )
	PonerCab(aCabPV, "C5_TPFRETE")
	PonerCab(aCabPV, "C5_XCAMION")
	PonerCab(aCabPV, "C5_XRUTAFL")
	PonerCab(aCabPV, "C5_XDISTFL")
	PonerCab(aCabPV, "C5_XFRETE" )
	PonerCab(aCabPV, "C5_XCAMMAN")
	PonerCab(aCabPV, "C5_XRECALM")
	// Y EL MODO DE COBRO. Sin el, el 2do pedido nace con el campo vacio, cae al
	// parametro y puede cobrar el flete de otra manera que el 1ro.
	PonerCab(aCabPV, "C5_XFLEMOD")

	If Len(aItemPV) > 0

		aAreaSC6 := GetArea("SC6")

		nPosNum		:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_NUM'} )
		nPosItem	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_ITEM'} )
		nPosProduto	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_PRODUTO'} )
		nPosPrunit	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_PRUNIT'} )
		nPosPrcv	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_PRCVEN'} )
		nPosvalor	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_VALOR'} )
		nPosdesc	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_DESCONT'} )
		nPosValdes	:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_VALDESC'} )
		nPosQtd		:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_QTDVEN'} )
		nPosQtl		:= Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_QTDLIB'} )  //cantidada liberada
		nPosLocal:=    Ascan( aItemPV[1], { |x| Alltrim( x[1] ) == 'C6_LOCAL'} )

		If nPosNum > 0 .and. nPosItem > 0 .and. nPosProduto > 0 .and. nPosPrunit > 0 .and. nPosPrcv > 0 .and. nPosvalor > 0 .and. nPosdesc > 0 .and. nPosValdes > 0 .and. nPosQtl > 0 .and. nPosLocal > 0

			DbSelectArea("SC6")
			SC6->(dbSetOrder(1))
			SC6->(DbGoTop())

			// busca la SD2 PARA VER EL ORDEN QUE DEBO RECORRRER
			nNotaAct := Ascan( ANOTAS, { |x| x[1]  == SF2->(RECNO())} )

			//pedido origen
			cPedCorre := GetAdvFVal("SD2", "D2_PEDIDO", xFilial("SD2") + SF2->F2_DOC + SF2->F2_SERIE + SF2->F2_CLIENTE + SF2->F2_LOJA ,3, "")//D2_FILIAL+D2_DOC+D2_SERIE+D2_CLIENTE+D2_LOJA+D2_COD+D2_ITEM

			For nI:= 1 To Len(aItemPV)

				SC6->(DbGoTop())

				SD2->(MsGoTo(ANOTAS[nNotaAct][2][NI])) // POSICIONO EL RECNO DE LA SD2.

				//nI C6_FILIAL+C6_NUM+C6_ITEM+C6_PRODUTO
				IF SC6->(MsSeek(xFilial("SC6")+cPedCorre + SD2->D2_ITEMPV + alltrim(aItemPV[nI,nPosProduto][2])))

					//-- EL 2do PEDIDO QUEDA IGUAL QUE EL 1ro (22/10/2026).
					//
					//   Antes estos cinco se forzaban a 1 y a 0. El MsSeek de
					//   arriba ya deja la SC6 parada en la linea del pedido
					//   ORIGINAL -para eso se busca-, asi que ahora se copia de
					//   ahi, que es lo que el comentario viejo decia y el codigo
					//   no hacia.
					aItemPV[nI,nPosPrunit][2]	:= SC6->C6_PRUNIT
					aItemPV[nI,nPosPrcv][2]		:= SC6->C6_PRCVEN
					aItemPV[nI,nPosvalor][2]	:= SC6->C6_VALOR
					aItemPV[nI,nPosdesc][2] 	:= SC6->C6_DESCONT
					aItemPV[nI,nPosValdes][2] 	:= SC6->C6_VALDESC

					aItemPV[nI,nPosQtl][2]	:=  aItemPV[nI,nPosQtd][2]  // nPosQtd

					aItemPV[nI,nPosLocal][2] := SC5->C5_XDEPDES

					AAdd(aItemPV[nI],{"C6_XITEM", SD2->D2_ITEMPV ,Nil})

					//-- Peso y flete de la linea. Son campos NUESTROS: el
					//   estandar arma aItemPV con los suyos, asi que puede que
					//   no vengan y haya que agregarlos. De eso se ocupa PonerCpo.
					PonerCpo(aItemPV, nI, "C6_XPESO" )
					PonerCpo(aItemPV, nI, "C6_XVLFRE")

				ENDIF

			Next nI

		Endif

		RestArea(aAreaSC6)

	endif

	/* ---- RETIRADO el 12/10/2026 ------------------------------------------
	   Aca habia un bloque  if SC5->C5_XTPED $ '3'  que, para el pedido de
	   compra anticipada, traia el lote del pedido anterior (C6_XLOTECT y
	   C6_XDTVALI pasados a C6_LOTECTL y C6_DTVALID) y forzaba el almacen del
	   2do pedido al de MV_XDEPEND (PE00).

	   Era del circuito ANTERIOR de compra anticipada, que nunca se uso. El
	   valor '3' de C5_XTPED se reusa ahora para el circuito nuevo, que NO
	   trabaja con lote y cuyo almacen es el de MV_XALMCA, no PE00. Con el
	   bloque en pie, el 2do pedido saldria del almacen equivocado y con un
	   lote que no existe.

	   El almacen del 2do pedido ahora sale de C5_XDEPDES, como en cualquier
	   venta futura (lo pone la linea nPosLocal de mas arriba).
	   -------------------------------------------------------------------- */

	RestArea(aArea)

Return({aCabPV,aItemPV})

//-----------------------------------------------------------------------------
// PonerCab - Deja un campo de la SC5 en el arreglo de CABECERA del ExecAuto.
//
// Si el campo ya viene en el arreglo se le cambia el valor; si no viene, se
// agrega. El estandar arma aCabPV con los campos que el usa, y los nuestros no
// tienen por que estar.
//
// Si el campo NO EXISTE en la SC5 no se toca nada y se devuelve .F.: un
// ambiente donde todavia no se instalo el bloque de flete no tiene por que
// fallar al generar el 2do pedido.
//
// El arreglo se modifica en el lugar: en AdvPL los arreglos se pasan por
// referencia, asi que no hace falta devolverlo.
//-----------------------------------------------------------------------------
Static Function PonerCab(aCabPV, cCampo)

	Local nPos := 0

	If SC5->(FieldPos(cCampo)) == 0
		Return .F.
	EndIf

	nPos := Ascan(aCabPV, {|x| Alltrim(x[1]) == cCampo})

	If nPos > 0
		aCabPV[nPos][2] := SC5->(FieldGet(FieldPos(cCampo)))
	Else
		AAdd(aCabPV, {cCampo, SC5->(FieldGet(FieldPos(cCampo))), Nil})
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// PonerCpo - Lo mismo, pero en la linea nI del arreglo de ITEMS.
//
// El valor sale de la SC6, que el MsSeek del lazo ya dejo posicionada en la
// linea del pedido original.
//-----------------------------------------------------------------------------
Static Function PonerCpo(aItemPV, nI, cCampo)

	Local nPos := 0

	If SC6->(FieldPos(cCampo)) == 0
		Return .F.
	EndIf

	nPos := Ascan(aItemPV[nI], {|x| Alltrim(x[1]) == cCampo})

	If nPos > 0
		aItemPV[nI,nPos][2] := SC6->(FieldGet(FieldPos(cCampo)))
	Else
		AAdd(aItemPV[nI], {cCampo, SC6->(FieldGet(FieldPos(cCampo))), Nil})
	EndIf

Return .T.
