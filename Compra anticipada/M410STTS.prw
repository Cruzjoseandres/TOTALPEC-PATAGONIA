#INCLUDE "Totvs.ch"

/*/
ÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜ
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÚÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄ¿±±
±±³Fun‡„o	 ³ M410STTS  ³ Autor ³ Etcheverry           ³ Data ³ 09/10/25 ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄ´±±
±±³Descri‡„o ³ Genera reserva de venta futura	 	 	 	 	 	      ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³Sintaxe	 ³ M410STTS()												  ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³ Uso		 ³ VENDAS	  												  ³±±
±±ÀÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/

User Function M410STTS()
	Local _nOper := PARAMIXB[1]
	Local aArea  := GetArea()
	Private _lJob := .f.

	/* ---- RETIRADO el 13/10/2026 ------------------------------------------
	   Aca habia un bloque  If SC5->C5_DOCGER == "3" .and. SC5->C5_XTPED == '3'
	   que manejaba RESERVAS de stock por lote: liberaba con U_LibResPed en la
	   alteracion y la exclusion, y las re-creaba con U_CriaResPed.

	   Era del circuito ANTERIOR de compra anticipada, que controlaba por saldo
	   REAL de la SB8. El valor '3' de C5_XTPED se reusa ahora para el circuito
	   nuevo, que controla por la tabla ZY1 y NO por stock: al grabar el pedido
	   no hay mercaderia que reservar porque todavia no llego, asi que las
	   reservas se crearian contra un saldo que no existe.

	   LO QUE SIGUE EN ESTE FUENTE NO SE TOCO. U_CriaReserva, U_ExcReserva,
	   U_LibResPed, U_ChkResPed, U_CriaResPed y U_ReservaPV quedan intactas
	   porque NO son solo de este circuito y las llaman desde afuera:
	      U_LibResPed  <- M460FIM.PRW:359 (estatica LibReserva)
	      U_ChkResPed  <- A468VNUM.prw:64 de Costo Preliminar
	      U_ExcReserva <- BorraPed.prw y DelEmpan.prw (otro ambiente)
	   Un stub que dejara solo M410STTS se las habria llevado del RPO.
	   -------------------------------------------------------------------- */

	RestArea( aArea )

Return Nil

//Inclui uma reserva
User Function CriaReserva(_cNumPed,_cEmpRes,_cFilRes,_cProduto,_cLocal,_cLote,_cLocaliz,_nQuant,_aHeader,_aCols)
// Local   _cNumero     := GetSX8Num("SC0","C0_NUM")
	Local   _aOperacao  := {}
	Local   _aLote      := {"",_cLote,_cLocaliz,""}
	Local	_aRet		:=	{}
	Local aArea   := GetArea()
	Local aFalla  := {}
	Local cDetalle:= ""
	Local nI      := 0

	_aOperacao:= {   1,;        //[1] -> [Operacao : 1 Inclui,2 Altera,3 Exclui]
	"PD",;                      //[2] -> [Tipo da Reserva]
	_cNumPed,;                  //[3] -> [Documento que originou a Reserva]
	UsrRetName(RetCodUsr()),;   //[4] -> [Solicitante]
	_cFilRes}                   //[5] -> [Filial da Reserva]

	lReservOk := a430Reserv(_aOperacao,/**/,_cProduto,_cLocal,_nQuant,_aLote,_aHeader,_aCols)

	If	lReservOk
		_aRet	:=	{lReservOk,SC0->C0_NUM}
	Else
		_aRet	:=	{lReservOk,""}
	EndIf

	RestArea( aArea )

Return _aRet

//Exclui uma reserva
User Function ExcReserva(_cEmpRes,_cFilRes,_aOperacao,_cNumero,_cProduto,_cLocal,_nQuant,_aLote)
	Local aArea   := GetArea()
	Local aFalla  := {}
	Local cDetalle:= ""
	Local nI      := 0

	lReservOk := a430Reserv(_aOperacao,;
		_cNumero,;
		_cProduto,;
		_cLocal,;
		_nQuant,;
		_aLote)

	RestArea( aArea )

Return lReservOk

/*
-------------------------------------------------------------------------------
 U_LibResPed - Libera TODAS las reservas (SC0) de un pedido.

   UNICA rutina de borrado. La usan:
      - M410STTS   cuando se altera (4) o se excluye (5) el pedido
      - M460FIM    al facturar, antes de que A468RemFut genere el 2do pedido
                   (mata468n.prx:2794)

   Antes esta logica estaba DUPLICADA en los dos fuentes y ya habia divergido:
      * una filtraba por C0_FILRES y la otra por C0_FILIAL
      * M460FIM tenia la filial "0101" hardcodeada
      * el lote del PRIMER registro se aplicaba a todas las reservas
   Cualquiera de las tres dejaba reservas vivas y el 2do pedido moria con
   A440ACILOT (cantidad aprobada mayor al saldo disponible en los lotes).

 @param cPedido  numero del pedido (C0_DOCRES)
 @param cFilPed  filial del pedido
 @param lAviso   .T. muestra Aviso al usuario. Va .F. cuando se llama DENTRO
                 de una transaccion (caso M460FIM): un modal ahi retiene los
                 locks hasta que alguien haga clic.

 @return .T. si no quedo ninguna reserva viva
-------------------------------------------------------------------------------
*/
User Function LibResPed(cPedido, cFilPed, lAviso)
	Local aArea     := GetArea()
	Local aAreaSM0  := SM0->(GetArea())
	Local cFilBkp   := cFilAnt
	Local cAlias    := GetNextAlias()
	Local aOperacao := {}
	Local aLote     := {}
	Local lResp     := .F.
	Local cQry      := ""
	Local cErros    := ""
	Local nOk       := 0
	Local nErro     := 0
	Local nSobra    := 0

	Default cPedido := ""
	Default cFilPed := ""
	Default lAviso  := .F.

	If Empty(cPedido)
		ConOut("[LibResPed] Pedido vacio. No hay nada que liberar.")
		Return .F.
	EndIf

	If Empty(cFilPed)
		cFilPed := cFilAnt
	EndIf

	//-----------------------------------------------------------------
	// Me paro en la filial del PEDIDO. Antes M460FIM saltaba a "0101"
	// fijo: si el pedido era de otra filial, el query no matcheaba nada
	// y no se borraba ninguna reserva.
	//-----------------------------------------------------------------
	If cFilAnt != cFilPed
		If SM0->(DbSeek(cEmpAnt + cFilPed))
			cFilAnt := SM0->M0_CODFIL
		Else
			ConOut("[LibResPed] No encontre la filial "+cFilPed+" en la SM0. Sigo en "+cFilAnt)
		EndIf
	EndIf

	//-----------------------------------------------------------------
	// Filtro por las DOS columnas de filial: C0_FILIAL es la del registro
	// y C0_FILRES la de la reserva. No siempre coinciden, y cada rutina
	// filtraba por una distinta.
	//-----------------------------------------------------------------
	cQry := " SELECT C0_NUM, C0_PRODUTO, C0_LOCAL, C0_QUANT, C0_TIPO, "
	cQry += "        C0_DOCRES, C0_SOLICIT, C0_FILRES, "
	cQry += "        C0_NUMLOTE, C0_LOTECTL, C0_LOCALIZ, C0_NUMSERI "
	cQry += "   FROM " + RetSQLName("SC0")
	cQry += "  WHERE C0_DOCRES  = '" + cPedido + "' "
	cQry += "    AND ( C0_FILIAL = '" + xFilial("SC0") + "' "
	cQry += "       OR C0_FILRES = '" + cFilPed + "' ) "
	cQry += "    AND D_E_L_E_T_ = ' ' "

	dbUseArea(.T., "TOPCONN", TCGenQry(,,cQry), cAlias, .F., .T.)

	While (cAlias)->(!Eof())

		//-------------------------------------------------------------
		// Los arrays se arman POR REGISTRO.
		//
		// ESTE ERA EL BUG PRINCIPAL: antes se armaban UNA sola vez con
		// el primer registro y se reusaban en todo el loop. El producto
		// y la cantidad avanzaban con el While, pero el LOTE no. En
		// pedidos con mas de un lote, las reservas 2..n se intentaban
		// borrar con el lote equivocado, no se borraban, y el 2do pedido
		// moria con A440ACILOT. Por eso fallaba de forma intermitente:
		// dependia de cuantos lotes tuviera el pedido.
		//-------------------------------------------------------------
		aOperacao := { 3, ;                        // 3 = Excluir
			(cAlias)->C0_TIPO, ;
			(cAlias)->C0_DOCRES, ;
			(cAlias)->C0_SOLICIT, ;
			(cAlias)->C0_FILRES }

		aLote := { (cAlias)->C0_NUMLOTE, ;
			(cAlias)->C0_LOTECTL, ;
			(cAlias)->C0_LOCALIZ, ;
			(cAlias)->C0_NUMSERI }

		lResp := U_ExcReserva(cEmpAnt, ;
			(cAlias)->C0_FILRES, ;
			aOperacao, ;
			(cAlias)->C0_NUM, ;
			(cAlias)->C0_PRODUTO, ;
			(cAlias)->C0_LOCAL, ;
			(cAlias)->C0_QUANT, ;
			aLote)

		If lResp
			nOk++
		Else
			// NO corto el loop. Antes se hacia Return en el primer fallo
			// y las reservas siguientes quedaban vivas, que es justo lo
			// que rompe el 2do pedido.
			nErro++
			cErros += AllTrim((cAlias)->C0_PRODUTO)+"/"+AllTrim((cAlias)->C0_LOTECTL)+"  "
			ConOut("[LibResPed] Fallo el borrado. Pedido "+cPedido+ ;
				" Prod "+AllTrim((cAlias)->C0_PRODUTO)+ ;
				" Lote "+AllTrim((cAlias)->C0_LOTECTL))
		EndIf

		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())

	//-----------------------------------------------------------------
	// Verificacion. Si sobrevivio alguna reserva, A468RemFut va a fallar
	// con A440ACILOT. Mejor enterarse aca y con el detalle.
	//-----------------------------------------------------------------
	nSobra := ContaRes(cPedido, cFilPed)

	ConOut("[LibResPed] Pedido "+cPedido+" fil "+cFilPed+ ;
		": borradas "+cValToChar(nOk)+ ;
		", fallidas "+cValToChar(nErro)+ ;
		", vivas "+cValToChar(nSobra))

	If nSobra > 0 .And. lAviso
		Aviso("Reservas no liberadas", ;
			"Quedaron "+cValToChar(nSobra)+" reserva(s) del pedido "+cPedido+"."+CRLF+ ;
			If(!Empty(cErros), "Productos: "+cErros+CRLF, "")+ ;
			"Si se factura asi, el 2do pedido va a fallar por saldo de lote.", {"OK"})
	EndIf

	// Dejo la filial como estaba
	cFilAnt := cFilBkp
	SM0->(RestArea(aAreaSM0))
	RestArea(aArea)

Return (nSobra == 0)


/*
-------------------------------------------------------------------------------
 ContaRes - Cuantas reservas siguen vivas para el pedido. Mismo filtro que
            U_LibResPed, para que la verificacion sea consistente.
-------------------------------------------------------------------------------
*/
Static Function ContaRes(cPedido, cFilPed)
	Local cAlias := GetNextAlias()
	Local cQry   := ""
	Local nRet   := 0

	cQry := " SELECT COUNT(*) TOTREG "
	cQry += "   FROM " + RetSQLName("SC0")
	cQry += "  WHERE C0_DOCRES  = '" + cPedido + "' "
	cQry += "    AND ( C0_FILIAL = '" + xFilial("SC0") + "' "
	cQry += "       OR C0_FILRES = '" + cFilPed + "' ) "
	cQry += "    AND D_E_L_E_T_ = ' ' "

	dbUseArea(.T., "TOPCONN", TCGenQry(,,cQry), cAlias, .F., .T.)
	If (cAlias)->(!Eof())
		nRet := (cAlias)->TOTREG
	EndIf
	(cAlias)->(DbCloseArea())

Return nRet

/*
-------------------------------------------------------------------------------
 U_ChkResPed - Verifica que el pedido tenga reservadas TODAS sus lineas.

   Se llama desde A468VNUM antes de facturar.

   Reemplaza al GETADVFVAL por el orden 3 de la SC0, que tenia dos problemas:
      1) dependia de que ese indice fuera por C0_DOCRES (el estandar usa el
         orden 1 = C0_FILIAL+C0_NUM+C0_PRODUTO+C0_LOCAL, ver fatxfun.prx:5708)
      2) solo miraba si existia UNA reserva, asi que un pedido reservado a
         medias pasaba la validacion igual

   Aca se compara la SC6 contra la SC0 por SQL: no depende de ningun orden de
   indice y usa el mismo criterio de filial que U_LibResPed.

   Con la reserva atomica de M410STTS no deberia disparar nunca; queda como
   red de seguridad para pedidos viejos o tocados a mano.

 @param cPedido  numero del pedido
 @param cFilPed  filial del pedido
 @param lAviso   .T. (default) muestra el detalle al usuario

 @return .T. si TODAS las lineas tienen reserva
-------------------------------------------------------------------------------
*/
User Function ChkResPed(cPedido, cFilPed, lAviso)
	Local aArea   := GetArea()
	Local cAlias  := GetNextAlias()
	Local cQry    := ""
	Local cFalta  := ""
	Local nFalta  := 0

	Default cPedido := ""
	Default cFilPed := ""
	Default lAviso  := .T.

	If Empty(cPedido)
		Return .T.
	EndIf

	If Empty(cFilPed)
		cFilPed := cFilAnt
	EndIf

	//-----------------------------------------------------------------
	// Lineas de la SC6 que NO tienen su reserva en la SC0
	//-----------------------------------------------------------------
	cQry := " SELECT C6_ITEM, C6_PRODUTO, C6_LOCAL, C6_XLOTECT "
	cQry += "   FROM " + RetSQLName("SC6") + " SC6 "
	cQry += "  WHERE SC6.C6_FILIAL   = '" + xFilial("SC6", cFilPed) + "' "
	cQry += "    AND SC6.C6_NUM      = '" + cPedido + "' "
	cQry += "    AND SC6.D_E_L_E_T_  = ' ' "
	cQry += "    AND NOT EXISTS ( SELECT 1 FROM " + RetSQLName("SC0") + " SC0 "
	cQry += "                      WHERE SC0.C0_DOCRES  = SC6.C6_NUM "
	cQry += "                        AND SC0.C0_PRODUTO = SC6.C6_PRODUTO "
	cQry += "                        AND SC0.C0_LOCAL   = SC6.C6_LOCAL "
	cQry += "                        AND ( SC0.C0_FILIAL = '" + xFilial("SC0", cFilPed) + "' "
	cQry += "                           OR SC0.C0_FILRES = '" + cFilPed + "' ) "
	cQry += "                        AND SC0.D_E_L_E_T_ = ' ' ) "
	cQry += "  ORDER BY C6_ITEM "

	dbUseArea(.T., "TOPCONN", TCGenQry(,,cQry), cAlias, .F., .T.)

	While (cAlias)->(!Eof())
		nFalta++
		If nFalta <= 15
			cFalta += "   - item " + (cAlias)->C6_ITEM + "  " + AllTrim((cAlias)->C6_PRODUTO)
			If !Empty((cAlias)->C6_XLOTECT)
				cFalta += "  lote " + AllTrim((cAlias)->C6_XLOTECT)
			EndIf
			cFalta += CRLF
		EndIf
		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())

	If nFalta > 15
		cFalta += "   ... y " + cValToChar(nFalta - 15) + " mas" + CRLF
	EndIf

	If nFalta > 0
		ConOut("[ChkResPed] Pedido "+cPedido+": "+cValToChar(nFalta)+" linea(s) sin reserva.")
		If lAviso
			Aviso("Pedido sin reserva de stock", ;
				"El pedido " + AllTrim(cPedido) + " tiene " + cValToChar(nFalta) + ;
				" linea(s) sin reserva de stock:" + CRLF + CRLF + cFalta + CRLF + ;
				"Saque esos items del pedido, o reserve el stock, antes de facturar.", {"OK"})
		EndIf
	EndIf

	RestArea(aArea)

Return (nFalta == 0)

/*
-------------------------------------------------------------------------------
 U_CriaResPed - Crea las reservas (SC0) de TODAS las lineas de un pedido.
                Espejo de U_LibResPed. La usan M410STTS y el boton U_ReservaPV.

   Es TODO O NADA: si falla aunque sea una linea, se borran tambien las que si
   entraron. Un pedido reservado a medias es lo peor de los dos mundos: pasa la
   validacion previa a facturar y despues rompe la generacion del 2do pedido.

   Los items salen de la SC6 con C6_QTDVEN. NO se usa la SC9: contra stock
   ficticio la liberacion sale bloqueada por estoque y el pedido quedaba sin
   reserva (ese era el "a veces falla").

 @param cPedido  numero del pedido
 @param cFilPed  filial del pedido
 @param lAviso   .T. (default) avisa al usuario si quedo sin reserva

 @return .T. si quedaron TODAS las lineas reservadas
-------------------------------------------------------------------------------
*/
User Function CriaResPed(cPedido, cFilPed, lAviso)
	Local aArea    := GetArea()
	Local aHeader  := {}
	Local aCols    := {}
	Local aFalla   := {}
	Local aRet     := {}
	Local cAlias   := GetNextAlias()
	Local cQry     := ""
	Local cDetalle := ""
	Local nI       := 0
	Local nCreadas := 0

	Default cPedido := ""
	Default cFilPed := ""
	Default lAviso  := .T.

	If Empty(cPedido)
		ConOut("[CriaResPed] Pedido vacio. No hay nada que reservar.")
		Return .F.
	EndIf

	If Empty(cFilPed)
		cFilPed := cFilAnt
	EndIf

	// aHeader/aCols con la fecha de validez de la reserva (C0_VALIDA)
	dbSelectArea("SX3")
	dbSetOrder(2)
	If dbSeek("C0_VALIDA")
		aAdd(aHeader,{TRIM(X3Titulo()),SX3->X3_CAMPO,SX3->X3_PICTURE,SX3->X3_TAMANHO,SX3->X3_DECIMAL,SX3->X3_VALID,SX3->X3_USADO,SX3->X3_TIPO,SX3->X3_F3,SX3->X3_CONTEXT,SX3->X3_CBOX,SX3->X3_RELACAO,".T.",SX3->X3_VISUAL,SX3->X3_VLDUSER,SX3->X3_PICTVAR})
		aAdd(aCols, dDataBase)
	EndIf

	cQry := " SELECT C6_FILIAL, C6_PRODUTO, C6_LOCAL, C6_XLOTECT, C6_QTDVEN "
	cQry += "   FROM " + RetSQLName("SC6")
	cQry += "  WHERE C6_FILIAL  = '" + xFilial("SC6", cFilPed) + "' "
	cQry += "    AND C6_NUM     = '" + cPedido + "' "
	cQry += "    AND D_E_L_E_T_ = ' ' "
	cQry += "  ORDER BY C6_ITEM "

	dbUseArea(.T., "TOPCONN", TCGenQry(,,cQry), cAlias, .F., .T.)

	If (cAlias)->(Eof())
		(cAlias)->(DbCloseArea())
		ConOut("[CriaResPed] Sin lineas en la SC6 para el pedido "+cPedido+".")
		If lAviso
			Aviso("Reserva de stock", "No encontre lineas del pedido "+AllTrim(cPedido)+".", {"OK"})
		EndIf
		RestArea(aArea)
		Return .F.
	EndIf

	While (cAlias)->(!Eof())

		aRet := U_CriaReserva(cPedido, ;
			"01", ;
			(cAlias)->C6_FILIAL, ;
			(cAlias)->C6_PRODUTO, ;
			(cAlias)->C6_LOCAL, ;
			(cAlias)->C6_XLOTECT, ;
			"", ;
			(cAlias)->C6_QTDVEN, ;
			aHeader, ;
			aCols)

		If aRet[1]
			nCreadas++
		Else
			aAdd(aFalla, AllTrim((cAlias)->C6_PRODUTO) + ;
				If(!Empty((cAlias)->C6_XLOTECT), "  lote "+AllTrim((cAlias)->C6_XLOTECT), ""))
			ConOut("[CriaResPed] Fallo la reserva. Pedido "+cPedido+ ;
				" Prod "+AllTrim((cAlias)->C6_PRODUTO)+ ;
				" Lote "+AllTrim((cAlias)->C6_XLOTECT))
		EndIf

		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())

	//-----------------------------------------------------------------
	// TODO O NADA
	//-----------------------------------------------------------------
	If Len(aFalla) > 0

		// .F. = sin modal: el aviso consolidado lo doy yo aca abajo
		U_LibResPed(cPedido, cFilPed, .F.)

		cDetalle := ""
		For nI := 1 To Len(aFalla)
			cDetalle += "   - " + aFalla[nI] + CRLF
		Next nI

		ConOut("[CriaResPed] Pedido "+cPedido+" quedo SIN reserva: fallaron "+cValToChar(Len(aFalla))+" item(s).")

		If lAviso
			Aviso("Pedido sin reserva de stock", ;
				"No se pudo reservar " + cValToChar(Len(aFalla)) + " item(s), asi que el pedido " + ;
				AllTrim(cPedido) + " quedo SIN ninguna reserva." + CRLF + CRLF + ;
				"No se pudo reservar:" + CRLF + cDetalle + CRLF + ;
				"Saque esos items del pedido y guardelo de nuevo.", {"OK"})
		EndIf

		RestArea(aArea)
		Return .F.
	EndIf

	ConOut("[CriaResPed] Pedido "+cPedido+": "+cValToChar(nCreadas)+" reserva(s) creadas.")

	RestArea(aArea)

Return .T.


/*
-------------------------------------------------------------------------------
 U_ReservaPV - Opcion "Reservar Stock" del menu del Pedido de Venta.
               Se engancha desde MA410MNU.

   Para que sirve: al facturar, M460FIM libera la reserva. Si despues se anula
   la NF, el pedido vuelve a pendiente pero SIN reserva. Este boton la rehace.

   OJO: se dispara desde el browse de MATA410, asi que le puede caer CUALQUIER
   pedido de CUALQUIER tipo. Por eso valida todo antes de tocar nada.
-------------------------------------------------------------------------------
*/
User Function ReservaPV()
	Local aArea  := GetArea()
	Local cPed   := ""
	Local cFil   := ""
	Local cMsg   := ""
	Local nItems := 0
	Local nRes   := 0

	If Select("SC5") == 0 .Or. SC5->(Eof())
		Aviso("Reservar stock", "No hay un pedido seleccionado.", {"OK"})
		Return
	EndIf

	cPed := SC5->C5_NUM
	cFil := SC5->C5_FILIAL

	//--- 1) tiene que ser venta futura ---
	If SC5->(FieldPos("C5_XTPED")) == 0 .Or. ;
		!( SC5->C5_DOCGER == "3" .And. SC5->C5_XTPED == "3" )
		Aviso("Reservar stock", ;
			"El pedido " + AllTrim(cPed) + " no es de venta futura." + CRLF + CRLF + ;
			"Esta opcion solo aplica a pedidos con Doc.Generar = 3 y Tipo = 3.", {"OK"})
		RestArea(aArea)
		Return
	EndIf

	//--- 2) no puede estar facturado: reservar ahora duplicaria el apartado ---
	If !Empty(SC5->C5_NOTA)
		Aviso("Reservar stock", ;
			"El pedido " + AllTrim(cPed) + " ya esta facturado con la NF " + ;
			AllTrim(SC5->C5_NOTA) + "/" + AllTrim(SC5->C5_SERIE) + "." + CRLF + CRLF + ;
			"Reservar ahora duplicaria el stock apartado.", {"OK"})
		RestArea(aArea)
		Return
	EndIf

	//--- 3) que tenga lineas ---
	nItems := ContaItens(cPed, cFil)
	If nItems == 0
		Aviso("Reservar stock", "El pedido " + AllTrim(cPed) + " no tiene lineas.", {"OK"})
		RestArea(aArea)
		Return
	EndIf

	//--- 4) que hay reservado hoy ---
	nRes := ContaRes(cPed, cFil)

	If nRes == 0
		cMsg := "El pedido " + AllTrim(cPed) + " no tiene ninguna reserva." + CRLF + CRLF + ;
			"Se van a reservar sus " + cValToChar(nItems) + " linea(s)." + CRLF + CRLF + "Confirma?"

	ElseIf U_ChkResPed(cPed, cFil, .F.)
		cMsg := "El pedido " + AllTrim(cPed) + " YA tiene sus " + cValToChar(nItems) + ;
			" linea(s) reservadas." + CRLF + CRLF + ;
			"Si continua se borra la reserva actual y se rehace desde cero." + CRLF + CRLF + "Confirma?"

	Else
		cMsg := "El pedido " + AllTrim(cPed) + " tiene una reserva PARCIAL (" + ;
			cValToChar(nRes) + " de " + cValToChar(nItems) + " linea(s))." + CRLF + CRLF + ;
			"Se borra lo que hay y se rehace completa." + CRLF + CRLF + "Confirma?"
	EndIf

	If !MsgYesNo(cMsg, "Reservar stock")
		RestArea(aArea)
		Return
	EndIf

	//--- 5) limpio y rehago. U_CriaResPed ya es todo o nada e informa si falla ---
	U_LibResPed(cPed, cFil, .F.)

	If U_CriaResPed(cPed, cFil, .T.)
		Aviso("Reservar stock", ;
			"Listo. El pedido " + AllTrim(cPed) + " quedo con sus " + ;
			cValToChar(nItems) + " linea(s) reservadas.", {"OK"})
	EndIf

	RestArea(aArea)

Return


/*
-------------------------------------------------------------------------------
 ContaItens - Cuantas lineas tiene el pedido en la SC6.
-------------------------------------------------------------------------------
*/
Static Function ContaItens(cPedido, cFilPed)
	Local cAlias := GetNextAlias()
	Local cQry   := ""
	Local nRet   := 0

	cQry := " SELECT COUNT(*) TOTREG "
	cQry += "   FROM " + RetSQLName("SC6")
	cQry += "  WHERE C6_FILIAL  = '" + xFilial("SC6", cFilPed) + "' "
	cQry += "    AND C6_NUM     = '" + cPedido + "' "
	cQry += "    AND D_E_L_E_T_ = ' ' "

	dbUseArea(.T., "TOPCONN", TCGenQry(,,cQry), cAlias, .F., .T.)
	If (cAlias)->(!Eof())
		nRet := (cAlias)->TOTREG
	EndIf
	(cAlias)->(DbCloseArea())

Return nRet
