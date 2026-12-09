#include "rwmake2.ch"
#include "protheus.ch"
#include "topconn.ch"

/*
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ"±±
±±ºPrograma  ³  ConEsPv  ºAutor ³Marco Melgar º   º Date 08/04/2025   º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±Descripcion Connsulta f3 ajustada 		 	 	 	                  º±±
±±º          ³                                                            º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ TOTALPEC	                                                  º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
*/

User Function ConEsPV(_lSXB)

	Local _aArea    := GetArea()
	Local oOK := LoadBitmap(GetResources(),'LBOK') 		//checkbox marcado
	Local oNo := LoadBitmap(GetResources(),'LBNO')		//checkbox sin marcar
	Local lDimPixels    := .T.
	Local nObjLinha     := 0
	Local nObjColun     := 0
	Local nObjLargu     := 0
	Local nObjAltur     := 0

	Private nTempo := 1000 //1000 milissegundos e igual a 1 segundos
	Private lUpdate := .F.
	Private c5_xtipo := ALLTRIM(M->C5_XTIPO)
	Private esProduccion := GETADVFVAL("SBM","BM_XPRODUC",XFILIAL("SBM")+c5_xtipo,1,"N/E")
	Private cFontNome   := 'Tahoma'
	Private oFontPadrao := TFont():New(cFontNome, , -12)
	Private bBlocoIni   := {|| /*fSuaFuncao()*/ } //Aqui voce pode acionar funcoes customizadas que irao ser acionadas ao abrir a dialog
	//objeto0
	Private oGetGeneral
	private oGetCodigo
	private oGetDescripcion
	private oGetEspecifica
	Private cGetGeneral := Space(80)
	Private cGetCodigo := Space(20)
	Private cGetDescipcion := Space(80)
	Private cGetEspecifica := Space(80)
	//objeto1
	Private oSayInfo
	Private cSayInfo    := '...'

	Private objtBusqueda
	Private textoBusqueda

	Private teclaEnter := 46;


	Private _aBuscaProd	:= {{.F.,"","","",""}}		//lista que usa la ventana oListProd
	Private aViewB2		:= {{"","","","","","","","","","",""}}	//lista que usa oListBox
	Private aViewFinal	:= {{"","",0,""}}	//lista que usa la 3ra ventana oListFinal
	Private _aProdSim	:= {{"","","",""}}
	Private _cProdSel	:= ""
	Private lBrowse 	:= .t.
	PRIVATE INCLUI  	:= .F.
	PRIVATE cCadastro	:= "Consulta General del Producto"
	Private oDlg
	private oSayProd
	Private L110AUTO:=.F.
	Private guardado := .F.
	Private listaPrd := {},aColsAux:={}, nPosCodd, nPosItem, nPosQtd, nPosLoc, nPosTes, nPosUm, nPosDesc, nPosFecha, nPosLeg
	Private nCanTotal := 0
	Private hayDisponible := .t.
	Private nCanSelec := 0
	DEFAULT _lSXB	:= .T.




//Alert("Caso esta rotina seja utiliza, avise-nos pois dentro de dias a mesma sera removida !!! ")

	_aGets := {}
	AADD(_aGets,{"B1_COD",cGetCodigo})
	AADD(_aGets,{"B1_DESC",cGetDescipcion})
	AADD(_aGets,{"B1_ESPECIF",cGetEspecifica})
	AADD(_aGets,{"B1_UM",Space(2)})
	AADD(_aGets,{"",cGetGeneral})

	_aOrdem  := {"Ascendente","Descendente"}
	_cOrdem  :=_aOrdem[1]


	If lBrowse

		@ 000,000 To 600,905 DIALOG oDlg TITLE "Consulta de Productos"

		@ 010,005 SAY "GENERAL" Object oSayG
		@ 025,005 SAY "CODIGO" Object oSayProd
		@ 040,005 SAY "DESCRIPCION" Object oSayDesc
		@ 055,005 SAY "ESPECÍFICA" Object oSayDescEsp

		nObjLinha := 10
		nObjColun := 60
		nObjLargu := 100
		nObjAltur := 8

		oGetGeneral  := TGet():New(nObjLinha, nObjColun, {|u| Iif(PCount() > 0 , cGetGeneral := u, cGetGeneral)}, oDlg, nObjLargu, nObjAltur, /*cPict*/, {|self| busquedaDinamica(self)}, /*nClrFore*/, /*nClrBack*/, oFontPadrao, , , lDimPixels)
		//oGetGeneral:bGetKey := {|self, cText, nKey| busquedaDinamica(self,cText, nKey)}

		nObjLinha := 25

		oGetCodigo  := TGet():New(nObjLinha, nObjColun, {|u| Iif(PCount() > 0 , cGetCodigo := u, cGetCodigo)}, oDlg, nObjLargu, nObjAltur, "@!", {|self| busquedaDinamica(self)}, /*nClrFore*/, /*nClrBack*/, oFontPadrao, , , lDimPixels)
		//oGetCodigo:bGetKey      := {|self, cText, nKey| /*busquedaDinamica(self,cText, nKey)*/}

		nObjLinha := 40

		oGetDescripcion  := TGet():New(nObjLinha, nObjColun, {|u| Iif(PCount() > 0 , cGetDescipcion := u, cGetDescipcion)}, oDlg, nObjLargu, nObjAltur, "@!", {|self| busquedaDinamica(self)}, /*nClrFore*/, /*nClrBack*/, oFontPadrao, , , lDimPixels)
		//oGetDescripcion:bGetKey      := {|self, cText, nKey| .T.}

		nObjLinha := 55

		oGetEspecifica  := TGet():New(nObjLinha, nObjColun, {|u| Iif(PCount() > 0 , cGetEspecifica := u, cGetEspecifica)}, oDlg, nObjLargu, nObjAltur, "@!", {|self| busquedaDinamica(self)}, /*nClrFore*/, /*nClrBack*/, oFontPadrao, , , lDimPixels)
		//oGetEspecifica:bGetKey      := {|self, cText, nKey| .F.}

		//Botones
		@ 010,190 BUTTON "&Buscar" SIZE 040,010 ACTION BuscaProd() Object oBnt
		@ 025,190 BUTTON "&Incluir" SIZE 040,010 ACTION  AxInclui('SB1',,3,,,,,,,,,,,.T.) Object oBnt
		@ 040,190 BUTTON "&Confirmar" SIZE 040,010 ACTION GuardarCambios() Object oBnt

		//Ventana 1 (Busqueda)
		oListProd := TCBrowse():New(  070,05,445,080,,{"","Codigo","Descripción","Específica","Unidad_Medida"},{10,40,150,150,10},oDlg,,,,,,,,,,,,.F.,,.T.,,.F.,,,)
		oListProd :SetArray(_aBuscaProd)

		oListProd :bLine := { || if(Len(_aBuscaProd)>0,{;
			GetCheckBox(_aBuscaProd[oListProd:nAT][1],oOK,oNo),;
			_aBuscaProd[oListProd:nAT][2],;
			_aBuscaProd[oListProd:nAT][3],;
			_aBuscaProd[oListProd:nAT][4],;
			_aBuscaProd[oListProd:nAT][5]};
			,.t.)}

		oListProd:bLDblClick := {|| _aBuscaProd[oListProd:nAT,1] := !_aBuscaProd[oListProd:nAT,1], oListProd:Refresh(), IF(valCanti(_aBuscaProd[oListProd:nAT,2]), noPermitir(),(IF(LEN(_aBuscaProd)>0, MostraEst(_aBuscaProd[oListProd:nAT,2],.T.), NIL), Agregar(_aBuscaProd[oListProd:nAT]))) }

		oListProd:bChange:= {||IF(LEN(_aBuscaProd)>0 .AND. _aBuscaProd[1][2] != "",MostraEst(_aBuscaProd[oListProd:nAT,2],.T.),.t.)}

		//Ventana 2
		oListBox := TWBrowse():New( 160,05,445,050,,{"Empresa","Alm.","Nombre Alm.", "Disponible","Saldo Actual","Entrega Futura","Segundo Pedido","Pedido Directo","Prev. Entrada (S/Sol.Cmp)","Reservada S.A.","Reservada"},{30,15,42,42,42,42,42,42,42,42,42,42},oDlg,,,,,,,,,,,,.F.,,.T.,,.F.,,,)
		oListBox:SetArray(aViewB2)
		oListBox:bLine := { || If(Len(aViewB2)>0,aViewB2[oListBox:nAT],.t.)}

		//Ventana 3
		oListFinal := TWBrowse():New( 220,05,445,080,,{"Codigo","Descripcion","Cantidad", "UM"},{40,150,40,10},oDlg,,,,,,,,,,,,.F.,,.T.,,.F.,,,)
		oListFinal:SetArray(aViewFinal)
		oListFinal:bLine := { || If(Len(aViewFinal)>0,aViewFinal[oListFinal:nAT],.t.)}
		oListFinal:bLDblClick:= {||lEditCell(aViewFinal, oListFinal, "@E 999999.99", 3), validarCantidades()}

		//oTimer := TTimer():New(nTempo, {|| fAtualiza() }, oDlg)
		ACTIVATE DIALOG oDlg CENTERED

	EndIf
	RestArea(_aArea)

	If(guardado)
		&(READVAR()) := listaPrd[1][1]
		aCols := aClone(aColsAux)
	EndIf

Return(.T.)

Static Function validarCantidades()
	Local _p
	for _p := 1 to Len(aViewFinal)
		if aViewFinal[_p][3] <= 0 .AND. !Empty(aViewFinal[_p][1])
			aViewFinal[_p][3] :=1
		EndIf
		nCanSelec := aViewFinal[_p][3]
		IF esProduccion <> "1"
			if (nCanSelec > nCanTotal)
				Aviso("Cantidad del producto mayor al disponible","Se asignara la cantidad disponible",{"OK"})
				aViewFinal[_p][3] := nCanTotal
				RETURN
			EndIf
		ENDIF
	Next _p
	oListFinal:refresh()
Return

Static function noPermitir()
	Aviso("Importante","Cantidad del producto no disponible",{"OK"})
	_aBuscaProd[oListProd:nAT][1] := .F.
return

Static Function busquedaDinamica(oObjeto)

	_aGets[5,2] := oGetGeneral:cText
	_aGets[1,2] := oGetCodigo:cText
	_aGets[2,2] := oGetDescripcion:cText
	_aGets[3,2] := oGetEspecifica:cText

	if Empty(_aGets[5,2]) .AND. Empty(_aGets[1,2]) .AND. Empty(_aGets[2,2]) .AND. Empty(_aGets[3,2])
		return
	EndIf
	BuscaProd()

Return .T.


//MODIFICAR CON TABLA CORRESPONDIENTE---------------------
Static Function GuardarCambios()
	Local nX, j, k
	Local cItem := "01"
	oDlg:End()
	If Len(aViewFinal)==0
		return
	Endif

	If (Empty(aViewFinal[1][1]))
		return
	EndIf



	listaPrd := aClone(aViewFinal)
	legendaCor := "BR_BRANCO"

	For nX=1 to Len(aHeader)
		If Trim(aHeader[nX][2]) == "C6_ITEM"
			nPosItem := nX
		ElseIf Trim(aHeader[nX][2]) == "C6_PRODUTO"
			nPosCodd := nX
		ElseIf Trim(aHeader[nX][2]) == "C6_QTDVEN"
			nPosQtd := nX
		EndIf
	Next nX

	aColsAux := aClone(aCols)
	cItem := (aColsAux[Len(aColsAux)][1])

	For k := 1 To Len(listaPrd)
		SB1->(dbSeek(xFilial("SB1")+listaPrd[k,1]))
		If !Empty(aColsAux[Len(aColsAux)][nPosCodd])
			Aadd(aColsAux,{})
			cItem := Soma1(cItem)
		Else
			aColsAux[Len(aColsAux)] := {}
		EndIf

		For j := 1 To Len(aHeader)
			Do Case
			Case j == nPosItem
				Aadd(aColsAux[Len(aColsAux)],cItem)
			Case j == nPosCodd
				Aadd(aColsAux[Len(aColsAux)],listaPrd[k,1])
			Case j == nPosQtd
				Aadd(aColsAux[Len(aColsAux)],listaPrd[k,3])
			Otherwise
				If AllTrim(aHeader[j,2]) == "C6_REC_WT"
					Aadd(aColsAux[Len(aColsAux)],0)
				ElseIf AllTrim(aHeader[j,2]) == "C6_ALI_WT"
					Aadd(aColsAux[Len(aColsAux)],"SC6")
				Else
					Aadd(aColsAux[Len(aColsAux)],CriaVar(aHeader[j][2],.F.))
				EndIf
			EndCase
		Next j

		Aadd(aColsAux[Len(aColsAux)],.F.)
		aCols := aClone(aColsAux)

		If ExistTrigger("C6_PRODUTO")
			RunTrigger(2,Len(aCols),,,"C6_PRODUTO")
		EndIf

		If ExistTrigger("C6_PRCVEN")
			RunTrigger(2,Len(aCols),,,"C6_PRCVEN")
		EndIf

		If ExistTrigger("C6_PRUNIT")
			RunTrigger(2,Len(aCols),,,"C6_PRUNIT")
		EndIf

		If ExistTrigger("C6_QTDVEN")
			RunTrigger(2,Len(aCols),,,"C6_QTDVEN")
		EndIf

		// EL PRECIO (07/12/2026).
		//
		// Los gatillos de arriba dejan C6_PRCVEN con B1_PRV1, que en TOTALPEC
		// esta en cero en toda la SB1. El precio de verdad lo trae la
		// VALIDACION del campo -a410Produto()-, y esta ventana no la corre:
		// arma la linea a mano y dispara gatillos nomas. Por eso el producto
		// entraba sin precio.
		//
		// U_PrLinea hace la misma cuenta que U_PrRecal -tabla de precios mas
		// composicion- pero para UNA linea, asi no se pisan los descuentos
		// cargados a mano en las lineas que ya estaban.
		//
		// Se llama directo, sin FindFunction: si OM010PRC no esta compilado
		// conviene el error a la vista y no un pedido sin precios en silencio.
		U_PrLinea(Len(aCols))

		aColsAux := aClone(aCols)

	Next k
	guardado := .T.

return

Static function busquedaGeneral()
	local cQueryBusquedaGeneral
	Local _cBuscaG:=Alltrim(_aGets[5,2])
	cQueryBusquedaGeneral := "SELECT * FROM SB1010 WHERE "
	cQueryBusquedaGeneral += "("
	cQueryBusquedaGeneral += "UPPER(" + _aGets[1, 1] + ") LIKE UPPER('%" + _cBuscaG + "%') OR "
	cQueryBusquedaGeneral += "UPPER(" + _aGets[2, 1] + ") LIKE UPPER('%" + _cBuscaG + "%') OR "
	cQueryBusquedaGeneral += "UPPER(" + _aGets[3, 1] + ") LIKE UPPER('%" + _cBuscaG + "%') OR "
	cQueryBusquedaGeneral += "UPPER(" + _aGets[4, 1] + ") LIKE UPPER('%" + _cBuscaG + "%')) AND "
	cQueryBusquedaGeneral += "D_E_L_E_T_ != '*'"
	cQueryBusquedaGeneral += "ORDER BY B1_COD DESC"

RETURN cQueryBusquedaGeneral


Static Function Agregar(lista)
	Local _e

	if(Empty(lista[2]))
		return
	EndIf

	if len(aViewFinal) == 1 .AND. Empty(aViewFinal[1][2])
		ASIZE(aViewFinal, 0)
	EndIf

	if(lista[1])	//si el producto se esta agregando a la lista final
		nDesc := GETADVFVAL("SB1","B1_DESC",XFILIAL("SB1")+lista[2],1,"N/E")
		nUM := GETADVFVAL("SB1","B1_UM",XFILIAL("SB1")+lista[2],1,"N/E")
		aAdd(aViewFinal, {lista[2], nDesc, 1, nUM})
	Else			//si el producto se esta eliminando de la lista final (fue desmarcado en tabla 1)
		listaM = aClone(aViewFinal)
		ASIZE(aViewFinal, 0)
		for _e:=1 to Len(listaM)
			if listaM[_e][1] != lista[2]
				aAdd(aViewFinal, listaM[_e])
			EndIf
		Next _e
	EndIf

	oListFinal:Refresh()
Return

Static Function GetQuant()
	Local oDlgGet, nQuant, cTit:="Cantidad", nOpcGet:=2, nPos

	nPos:=oListFinal:nAt

	If !Empty(aViewFinal[nPos,2])
		cProd:=Alltrim(aViewFinal[nPos,2])+" - "+Alltrim(aViewFinal[nPos,3])
		nQuant:=aViewFinal[nPos,3]
		DEFINE MSDIALOG oDlgGet TITLE OemtoAnsi(cTit) FROM  200,80 TO 300,560 PIXEL OF oDlg
		@ 01,03 TO 25, 231 LABEL "" OF oDlgGet PIXEL
		@ 10,10 say OemToAnsi(cProd) SIZE 150,08 OF oDlgGet PIXEL
		@ 10,179 MSGET nQuant PICTURE "@E 99999999999" VALID NaoVazio(nQuant) SIZE 50,08 OF oDlgGet PIXEL
		DEFINE SBUTTON FROM 30, 175 TYPE 1 ACTION (nOpcGet:=1,oDlgGet:End()) ENABLE OF oDlgGet
		DEFINE SBUTTON FROM 30, 204 TYPE 2 ACTION (nOpcGet:=2,oDlgGet:End()) ENABLE OF oDlgGet
		ACTIVATE MSDIALOG oDlgGet
		If nQuant>0
			aViewFinal[nPos,3]:=nQuant
			oListFinal:Refresh()
		Endif
	Endif

Return NIL

Static Function GetCheckBox(booleano, checkOk, checkNo)
	if booleano
		return checkOk
	ENDIF
return checkNo
Static Function BuscaProd()
	Local _cQueryProd,_nCont,_nContCpo:=0, _i

	_nContPre:=0   //Conta campos preenchidos
	For _nCont:=1 to Len(_aGets)
		If !Empty(_aGets[_nCont,2])
			_nContPre++
		Endif
	Next _nCont

	If _nContPre == 0
		Aviso("Importante","Necesario llenar uno de los campos para la búsqueda",{"OK"})
		Return
	Endif

	_cProdSel := ""

	If Select("BUSCAPROD") > 0
		BUSCAPROD->(DbCloseArea())
	Endif

	_cQueryProd:="SELECT SB1.* "
	_cQueryProd+=" FROM " + RetSqlName("SB1") +" SB1 "
	_cQueryProd+=" WHERE "

//Processando matriz de GETS
	For _nCont:=1 to Len(_aGets)

		If !Empty(_aGets[_nCont,2])
			_nContCpo++
			If _nContCpo > 1
				_cQueryProd+=" AND "
			End
			_cBusca:=Alltrim(_aGets[_nCont,2])
			_lContinua:=.T.
			_nContEsp:=1
			While _lContinua

				If _nContEsp > 1
					_cQueryProd+=" AND "
				End

				_nPos:= At(" ",_cBusca)

				If _nPos == 0
					//NT Adicionado para buscar en Nombre y Descripción
					If _nCont == 2
						_cQueryProd+= _aGets[_nCont,1]+" + "+_aGets[_nCont+1,1]  + " LIKE '%" + _cBusca + "%' "
						_lContinua:=.F.
					Else
						_cQueryProd+= _aGets[_nCont,1] + " LIKE '%" + _cBusca + "%' "
						_lContinua:=.F.
					EndIf
				Else
					If _nCont == 2
						_cQueryProd+= _aGets[_nCont,1]+" + "+_aGets[_nCont+1,1] + " LIKE '%" + Subst(_cBusca,1,(_nPos-1)) + "%' "
						_cBusca:=Subst(_cBusca,(_nPos+1))
					Else
						_cQueryProd+= _aGets[_nCont,1] + " LIKE '%" + Subst(_cBusca,1,(_nPos-1)) + "%' "
						_cBusca:=Subst(_cBusca,(_nPos+1))
					EndIf
				End
				_nContEsp++
			End
		End
	Next _nCont

	_cQueryProd+=" AND SB1.D_E_L_E_T_ <> '*'"
	_cQueryProd+=" ORDER BY B1_COD "
	If(Left(_cOrdem,1))=='D'
		_cQueryProd+=" DESC"
	End

	If(Len(Alltrim(_aGets[5,2])) == 0)	//si esta vacio el campo de busqueda general ejecuta el query de la busqueda normal
		TCQUERY _cQueryProd NEW ALIAS "BUSCAPROD"
	Else	//caso contrario realiza la funcion que devuelve el query de busqueda general
		TCQUERY busquedaGeneral() NEW ALIAS "BUSCAPROD"
	EndIf



//MEMOWRITE('BUSCAPROD.SQL', _cQueryProd)


//carga los datos obtenidos por el query en la tabla 1

	IF BUSCAPROD->(!EOF()) .AND. BUSCAPROD->(!BOF())
		BUSCAPROD->(DbGoTop())

		ASIZE(_aBuscaProd,BUSCAPROD->(RecCount()))
		ASIZE(aViewB2,0)
		_nCont:=0


		WHILE BUSCAPROD->(!EOF())

			nMarcado := .F.
			if len(aViewFinal)>0
				for _i:=1 to Len(aViewFinal)
					if aViewFinal[_i][1] == BUSCAPROD->B1_COD
						nMarcado := .T.
					EndIf
				Next _i
			ENDIF


			if _nCont==1

				_aBuscaProd[1,1]:= nMarcado
				_aBuscaProd[1,2]:=BUSCAPROD->B1_COD
				_aBuscaProd[1,3]:=BUSCAPROD->B1_DESC
				_aBuscaProd[1,4]:=alltrim(BUSCAPROD->B1_ESPECIF)
				_aBuscaProd[1,5]:=BUSCAPROD->B1_CONTA

				_nCont++
			Else
				AADD(_aBuscaProd,{nMarcado,BUSCAPROD->B1_COD,BUSCAPROD->B1_DESC,alltrim(BUSCAPROD->B1_ESPECIF),BUSCAPROD->B1_UM})
			End
			BUSCAPROD->(DbSkip())
		END
	End

	oListProd:Refresh()
Return


Static Function MostrarProducto(cProduto,_lSim,_lSXB)
	_cProdSel:= cProduto

	If _lSXB
		oDlg:End()
	End
Return cProduto

Static Function MostraEst(cProduto,_lSim,cArmazem,lBrowse,aArmazem)
	Local aStruSB2  := {}
	Local oCursor	:= LoadBitMap(GetResources(),"LBNO")
	Local nTotDisp	:= 0
	Local nSaldo	:= 0
	Local nTotalRemi := 0
	Local nTotalDirect	:= 0
	Local nSalpedi	:= 0
	Local nReserva	:= 0
	Local nQempSA	:= 0
	Local nX        := 0
	Local cPedidoFut  := 0
	Local nxPedDirect := 0
	Local nxPedRem	:= 0
	Local ncantLib := 0
	Local nTPedfut := 0
	Local cQuery    := ""
	Local _cNomeEmp := ""
	Local _cCodEmp  := ""
	Local cDepositos := ""
	Local y := 1
	Local nSaldo :=0
//default aArmazem := {}

	_cProdSel:= cProduto
//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//³ Trata parametro de pesquisa por Armazem. Caso o parametro nao seja     ³
//³ passado, listara todos os armazens encontrados.                        ³
//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	If ValType(cArmazem) == 'U'
		cArmazem := "I"
	EndIf

	If ValType(aArmazem) == 'U'
		aArmazem := {}
	EndIf

//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//³ Trata parametro de visualizacao do Browse. Caso o parametro nao seja   ³
//³ passado, apresenta o Browse de consulta.                               ³
//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	If ValType(lBrowse) == 'U'
		lBrowse := .t.
	EndIf


	cDepositos := GETMV("MV_UCONESP")

	cDepositos := StrTokArr(AllTrim(cDepositos), ",")


//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//³ Posiciona o cadastro de produtos                                       ³
//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	DbSelectArea('SB1')
	DbSetOrder(1)
	If DbSeek(xFilial("SB1")+cProduto,.f.)
		cCursor   := "MAVIEWSB2"
		lQuery    := .T.
		aStruSB2  := SB2->(dbStruct())

		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Abre arquivo de empresas para obter empresas para consulta do estoque  ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		DbSelectArea("SM0")
		DbSetOrder(1)
		DbGoTop()

		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Monta cQuery para realizar select no SB2 de todas as Empresas e Filiais ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		_cOrdQuery:=1
		_cOrdQueryAux:=50
		_cOrdQueryAct:=0
		_aQuery:={}

		While !Eof()
			//Condição adicionada enquando se configura os arquivos da filial 02
       	/* 
       	If SM0->M0_CODIGO <> CEMPANT 
	       DbSkip()                 
	       Loop
        Endif
        */
			_cNomeEmp := Alltrim(SM0->M0_NOME)+" / "+Alltrim(SM0->M0_FILIAL)
			_cCodEmp  := SM0->(M0_CODIGO+M0_CODFIL)

			//cNom := 'HPM SRL / Sucre'
			//cCodE:= '03 / 05'

			//Aviso("SM0",_cNomeEmp,{"OK"})
			If 	TCCANOPEN("SB2"+SM0->M0_CODIGO+"0") // .and. TCCANOPEN("SC6"+SM0->M0_CODIGO+"0") .and.  TCCANOPEN("SF2"+SM0->M0_CODIGO+"0")
				If SM0->M0_CODIGO == CEMPANT .AND.SM0->M0_CODFIL == CFILANT
					_cOrdQuery:= 1
				Else
					If (SM0->M0_CODIGO == CEMPANT)
						_cOrdQuery++
					Else
						_cOrdQueryAct:=	_cOrdQuery
						_cOrdQuery+=_cOrdQueryAux
					Endif
				Endif
				//Aviso("SM0",_cNomeEmp,{"OK"})

				cQuery += "SELECT '"+_cNomeEmp+"' as NOMEFIL, '"+_cCodEmp+"' as CODFIL, '" + STR(_cOrdQuery)+"' as ORDFIL,"
				cQuery += "B2_COD,B2_LOCAL,B2_QATU,B2_QPEDVEN,B2_QEMP,B2_SALPEDI,B2_QEMPSA,B2_RESERVA,B2_QEMPPRJ,B2_QACLASS,B2_STATUS, B2_LOCALIZ "

				//cQuery += "B2_COD,B2_LOCAL,B2_QATU,B2_QPEDVEN,B2_QEMP,B2_SALPEDI,B2_QEMPSA,B2_RESERVA,B2_QEMPPRJ,B2_QACLASS,B2_STATUS, B2_LOCALIZ "
			/*cQuery += " ,(Select Sum(C6_QTDVEN-C6_QTDENT-C6_QTDEMP) SALDOPED "
			cQuery += " From SC6"+SM0->M0_CODIGO+"0 SC6 "
			cQuery += " Inner Join SF4"+SM0->M0_CODIGO+"0 SF4 On C6_TES = F4_CODIGO and SF4.D_E_L_E_T_ = '' "
			cQuery += " Left Outer Join SF2"+SM0->M0_CODIGO+"0 SF2 On F2_FILIAL = C6_FILIAL and F2_PEDPEND = C6_NUM and SF2.D_E_L_E_T_ = '' "
			cQuery += " Where C6_FILIAL = B2_FILIAL and "
			cQuery += "       C6_LOCAL = B2_LOCAL and "
			cQuery += "       C6_PRODUTO = B2_COD and "
			cQuery += "       C6_QTDVEN <> C6_QTDENT and "
			cQuery += "       C6_BLQ <> 'S"+Space(Len(SC6->C6_BLQ)-1)+"' and "
			cQuery += "       C6_BLQ <> 'R"+Space(Len(SC6->C6_BLQ)-1)+"' and "
			cQuery += "       (C6_QTDVEN > C6_QTDENT OR (C6_QTDVEN <= C6_QTDENT AND C6_ENTREG>='"+DTOS(dDataBase-31)+"')) AND "   
			
			If FunName() == 'MATA410' .and. Altera	
				cQuery += "SC6.C6_NUM <> '" + M->C5_NUM + "' and "
			Endif
			
			cQuery += "      F2_PEDPEND is null and "
			cQuery += "      F4_ESTOQUE = 'S' and "
			cQuery += "      SC6.D_E_L_E_T_ = '') SALPED "*/
			cQuery += "FROM SB2"+SM0->M0_CODIGO+"0 WHERE "
			cQuery += "B2_FILIAL = '"+SM0->M0_CODFIL+"' AND "

				_cOrdQuery:=	_cOrdQueryAct		
			//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
			//³ Faz tratamento para pesquisa dos Armazens.                              ³
			//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
			If Len(aArmazem) > 0
				
				If cArmazem == "E"
					cQuery += " B2_LOCAL NOT IN ("
				Else
					cQuery += "B2_LOCAL IN ("
				EndIf
				
				For y := 1 to Len(aArmazem)
					If y > 1
						cQuery += ","
					EndIf
					cQuery += "'"+aArmazem[y]+"'"
				Next
				cQuery += ") AND"
				
			EndIf
			
			cQuery += "B2_COD in ('"+cProduto+"') AND "
			cQuery += "D_E_L_E_T_ = '' "

			for nX := 1 to Len(cDepositos)
				cQuery += " AND "
				cQuery += "B2_LOCAL != '" + cDepositos[nX] + "'"
			Next nX

		Endif
		DbSkip()
		
		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Acrescenta clausula "Union" para juntar todas as select's.              ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		_cQuery:=""
		//Aviso("SM0",_cNomeEmp,{"OK"})
		IF TCCANOPEN("SB2"+SM0->M0_CODIGO+"0") // .and. TCCANOPEN("SC6"+SM0->M0_CODIGO+"0") .and. TCCANOPEN("SF2"+SM0->M0_CODIGO+"0")
/*	        if SM0->M0_CODIGO <> CEMPANT 
		        DbSkip()                 
	    	    loop
	        end				*/
			//Aviso("SM0",_cNomeEmp,{"OK"})
			If !Eof()
				cQuery += "UNION "
			Else
				cQuery += "ORDER BY ORDFIL"//,B2_COD, B2_LOCAL"
			EndIf
			Aadd(_aQuery,cQuery)
			cQuery:=""
		END
		
	EndDo
	If !Empty(cQuery)
		cQuery += "ORDER BY ORDFIL"//,B2_COD, B2_LOCAL"
	End

	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Valida Query a ser executada.                                           ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	// ALERT(STR(_aQuery))
	// ALERT(_aQuery[1] +  _aQuery[2] + _aQuery[3] + _aQuery[4] + '-----'+cQuery )

	//Memowrite("CONSESTjorge7.txt",If(LEN(_aQuery)>=1,_aQuery[1],'') + ' '+  If(LEN(_aQuery)>=2,_aQuery[2],'') + ' '+ If(LEN(_aQuery)>=3,_aQuery[3],'')  + ' '+ If(LEN(_aQuery)>=4,_aQuery[4],'')+ ' ' + If(LEN(_aQuery)>=5,_aQuery[5],'')+ ' '+ If(LEN(_aQuery)>=6,_aQuery[6],'')+ ' '+ If(LEN(_aQuery)>=7,_aQuery[7],'')+ ' '+ If(LEN(_aQuery)>=8,_aQuery[8],'')+ ' '+ If(LEN(_aQuery)>=9,_aQuery[9],'')+ ' '+ If(LEN(_aQuery)>=10,_aQuery[10],'')+ ' '+ If(LEN(_aQuery)>=11,_aQuery[11],'')+ ' ' + cQuery)	
	//MemoWrite("cQRY1.sql",cQuery)
	//cQuery := ChangeQuery(If(LEN(_aQuery)>=1,_aQuery[1],'') + ' '+  If(LEN(_aQuery)>=2,_aQuery[2],'') + ' '+ If(LEN(_aQuery)>=3,_aQuery[3],'')  + ' '+ If(LEN(_aQuery)>=4,_aQuery[4],'')+ ' ' + If(LEN(_aQuery)>=5,_aQuery[5],'')+ ' '+ If(LEN(_aQuery)>=6,_aQuery[6],'')+ ' '+ If(LEN(_aQuery)>=7,_aQuery[7],'')+ ' '+ If(LEN(_aQuery)>=8,_aQuery[8],'')+ ' '+ If(LEN(_aQuery)>=9,_aQuery[9],'')+ ' '+ If(LEN(_aQuery)>=10,_aQuery[10],'')+ ' '+ If(LEN(_aQuery)>=11,_aQuery[11],'')+ ' ' + cQuery)
	cQuery := ChangeQuery(If(LEN(_aQuery)>=1,_aQuery[1],'') + ' '+  If(LEN(_aQuery)>=2,_aQuery[2],'') + ' '+ If(LEN(_aQuery)>=3,_aQuery[3],'')  + ' '+ If(LEN(_aQuery)>=4,_aQuery[4],'')+ ' ' + If(LEN(_aQuery)>=5,_aQuery[5],'')+ ' '+ If(LEN(_aQuery)>=6,_aQuery[6],'')+ ' '+ If(LEN(_aQuery)>=7,_aQuery[7],'')+ ' '+ If(LEN(_aQuery)>=8,_aQuery[8],'')+ ' '+ If(LEN(_aQuery)>=9,_aQuery[9],'')+ ' '+ If(LEN(_aQuery)>=10,_aQuery[10],'')+ ' '+ If(LEN(_aQuery)>=11,_aQuery[11],'')+ ' ' + If(LEN(_aQuery)>=12,_aQuery[12],'') + ' ' + If(LEN(_aQuery)>=13,_aQuery[13],'') + ' ' + If(LEN(_aQuery)>=14,_aQuery[14],'') + ' ' + If(LEN(_aQuery)>=15,_aQuery[15],'') + ' ' + cQuery)
	

	//MemoWrite("cQRY2.sql",cQuery)
	
	SB2->(dbCommit())
	
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Cria Alias temporario com o resultado da Query.                         ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	dbUseArea(.T.,"TOPCONN",TcGenQry(,,cQuery),cCursor,.T.,.T.)
	
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Ajusta os campos que nao sao Caracter de acordo com a estrutura do SB2  ³
	//³ uma vez que a TcGenQuery retorna todos os campos como Caracter.         ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	For nX := 1 To Len(aStruSB2)
		If aStruSB2[nX][2]<>"C"
			TcSetField(cCursor,aStruSB2[nX][1],aStruSB2[nX][2],aStruSB2[nX][3],aStruSB2[nX][4])
		EndIf
	Next nX
	
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Inicia montagem do array (aViewB2) para visualizacao no Browse e        ³
	//³ posterior retorno da funcao.                                            ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	_cNomeEmp  := ""
	_cNomeEmpA := ""
	_cNomeEmpShort = ""
	
	_cCodEmp   := ""
	_cCodEmpA  := ""
	
	_cCodPro   := ""
	_cCodProA  := ""
	
	DbSelectArea(cCursor)
	
	ASIZE(aViewB2,(cCursor)->(RecCount()))
	
	DbSelectArea(cCursor)
	DbGoTop()
	While ( !Eof() )
		
		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Trata variaveis a serem passadas para o Array para nao poluir o Browse. ³
		//³ Caso lBrowse seja .f., deixa o Array sem os devidos tratamentos.        ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		If _cCodEmpA == Alltrim((cCursor)->CODFIL) .and. lBrowse
			_cNomeEmp := ""
			_cCodEmp  := ""
		Else
			_cNomeEmp := Alltrim((cCursor)->NOMEFIL)
			_cCodEmp  := Alltrim((cCursor)->CODFIL)
		EndIf
		
		_cNomeEmpA := Alltrim((cCursor)->NOMEFIL)
		_cCodEmpA  := Alltrim((cCursor)->CODFIL)
		
		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Trata variaveis a serem passadas para o Array para nao poluir o Browse. ³
		//³ Caso lBrowse seja .f., deixa o Array sem os devidos tratamentos.        ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		If _cCodProA == Alltrim((cCursor)->B2_COD) .and. lBrowse
			_cCodPro := ""
		Else
			_cCodPro := Alltrim((cCursor)->B2_COD)
		EndIf
		
		_cCodProA    := Alltrim((cCursor)->B2_COD)
		
		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Inicia montagem do Array.                                               ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		cPedidoFut := pedFut(Alltrim((cCursor)->B2_COD),(cCursor)->B2_LOCAL)
		
		nxPedRem := segunPedi(Alltrim((cCursor)->B2_COD),(cCursor)->B2_LOCAL)

		nxPedDirect := pedDirecto(Alltrim((cCursor)->B2_COD),(cCursor)->B2_LOCAL)

		nPrevistaEntrada := prevEntrada(Alltrim((cCursor)->B2_COD),(cCursor)->B2_LOCAL) // Efrain agregando calculo de prevista entrada (no contempla SC1 - Sol. Compras/Importacion)

		nDisponible :=  (cPedidoFut + nxPedDirect + nxPedRem)	
		
	

		
		_cNomeEmpShort := Subst(_cNomeEmp,1, 13)

		If lBrowse
			aAdd(aViewB2,{_cNomeEmpShort,;
			TransForm((cCursor)->B2_LOCAL,PesqPict("SB2","B2_LOCAL")),;
			TransForm((cCursor)->B2_LOCALIZ,PesqPict("SB2","B2_LOCALIZ")),;
			TransForm((cCursor)->B2_QATU - nDisponible + nPrevistaEntrada, PesqPict("SB2","B2_RESERVA")),; //Total disponible
			TransForm((cCursor)->B2_QATU,PesqPict("SB2","B2_QATU")),;//Saldo Actual
			TransForm(cPedidoFut,PesqPict("SB2","B2_RESERVA")),; //Pedido futuro 
			TransForm((nxPedRem),PesqPict("SB2","B2_RESERVA")),; //Pedido futuro Remision
			TransForm((nxPedDirect),PesqPict("SB2","B2_RESERVA")),; //Pedido directo
			TransForm(nPrevistaEntrada,PesqPict("SB2","B2_SALPEDI")),; // Pedidos en abierto
			TransForm((cCursor)->B2_QEMPSA,PesqPict("SB2","B2_QEMPSA")),;
			TransForm((cCursor)->B2_RESERVA,PesqPict("SB2","B2_RESERVA"))})
		Else
			aAdd(aViewB2,{_cNomeEmpShort,;
			(cCursor)->B2_LOCAL,;
			(cCursor)->B2_LOCALIZ,;//Nombre del Almacen
			(cCursor)->B2_QATU-nDisponible + nPrevistaEntrada,; //Total del stock (Saldo SB2 - PedidosFuturos (Sin facturar))
			(cCursor)->B2_QATU,; //Cantidad en el almacen
			 cPedidoFut,; //Cantidad de pedidos futuros
			 nxPedRem,; //Cantidad de pedidos futuros de remision
			 nxPedDirect,; //Cantidad de pedidos directos
			 nPrevistaEntrada,; //Pedidos que estan en abierto
			(cCursor)->B2_QEMPSA,; //Reservada S.A.
			(cCursor)->B2_RESERVA}) //cantidad de pedidos reservados

		EndIf
		
		

		nTotDisp	+= ((cCursor)->B2_QATU - nDisponible + nPrevistaEntrada)
		nSaldo	+= (cCursor)->B2_QATU
		//nQtPV	+= (cCursor)->B2_QPEDVEN
		//nQemp	+= (cCursor)->B2_QEMP
		nSalpedi	+= nPrevistaEntrada
		nReserva	+= (cCursor)->B2_RESERVA
		nQempSA	+= (cCursor)->B2_QEMPSA
		nTPedfut	+= cPedidoFut
		nTotalRemi  += nxPedRem
		nTotalDirect  += nxPedDirect
		
		DbSelectArea(cCursor)
		DbSkip()

	EndDo
	if nSaldo != 0
		AAdd(aViewB2,{"TOTAL:","","",TransForm(nTotDisp, PesqPict("SB2", "B2_QATU")),TransForm(nSaldo, PesqPict("SB2", "B2_QATU")), /*TransForm(nQtPV, PesqPict("SB2", "B2_QPEDVEN")),*/TransForm(nTPedfut, PesqPict("SB2", "B2_RESERVA")),TransForm(nTotalRemi, PesqPict("SB2", "B2_RESERVA")),TransForm(nTotalDirect, PesqPict("SB2", "B2_RESERVA")),TransForm(nSalpedi, PesqPict("SB2", "B2_SALPEDI")),TransForm(nQempSA, PesqPict("SB2", "B2_QEMPSA")), TransForm(nReserva, PesqPict("SB2", "B2_RESERVA"))})
	EndIf

	nCanTotal := nTotDisp 


	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Fecha arquivo temporario da TcGenQuery                                  ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	DbSelectArea(cCursor)
	DbCloseArea()
	DbSelectArea("SB2")

	oListBox:Refresh()

End

if !_lSim
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Carregando browse de Produtos Similares                                 ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	MontaSim(cProduto)
End

Return _cProdSel

/*
ÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜ
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ»±±
±±ºPrograma  ³MontaSim  ºAutor  ³Microsiga           º Data ³  12/06/04   º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºDesc.     ³                                                            º±±
±±º          ³                                                            º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ AP                                                         º±±
±±ÈÍÍÍÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¼±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/
Static Function MontaSim(_cProduto)

	ASIZE(_aProdSim,0)
//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//³ Inicia montagem da Matriz com Dados de Produtos Similares               ³
//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	DbSelectArea("SZ3")
	DbSetOrder(2) // Filial + Produto

	If DbSeek(xFilial("SZ3")+_cProduto,.f.)
		cFamilia := SZ3->Z3_FAMILIA
		cItem    := "0000"

		DbSetOrder(1) // Filial + Familia
		DbSeek(xFilial("SZ3")+cFamilia,.f.)

		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³ Adiciona todos os produtos no array, relacionados a familia ...        ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		While !Eof() .and. SZ3->Z3_FAMILIA == cFamilia

			If SZ3->Z3_PRODUTO == _cProduto
				DbSelectArea("SZ3")
				SZ3->(DbSkip())
				Loop
			EndIf

			cItem := Soma1(cItem)
			Aadd(_aProdSim,{SZ3->Z3_PRODUTO,Posicione("SB1",1,xFilial("SB1")+SZ3->Z3_PRODUTO,"B1_DESC"),SB1->B1_UM,SB1->B1_PRV1})
			DbSelectArea("SZ3")
			SZ3->(DbSkip())
		End

	EndIf

	oListSim:Refresh()

Return


Static Function ConsProd(_cProduto)
	Local _cArea:=GetArea()
//alert(_cProduto)
	If !Empty(_cProduto)
		SB1->(DbSetOrder(1))
		If SB1->(DbSeek(xFilial("SB1")+_cProduto))
			if pergunte("MTC050",.T.)
				MC050Con()
			end
		End
	End
	RestArea( _cArea)
Return


Static Function ConsKard(_cProduto,_cAlm)
	Local _cArea:=GetArea()

	If !Empty(_cProduto)
		_cAlm:=aViewB2[oListBox:nAT,2]
		SB1->(DbSetOrder(1))
		If SB1->(DbSeek(xFilial("SB1")+_cProduto))

			If SX1->(DbSeek("MTR911"+Space(4)+"01"))
				Reclock("SX1",.F.)
				SX1->X1_CNT01:=_cProduto
				SX1->(MSUNLOCK())
			End

			If SX1->(DbSeek("MTR911"+Space(4)+"02"))
				Reclock("SX1",.F.)
				SX1->X1_CNT01:=_cProduto
				SX1->(MSUNLOCK())
			End

			If SX1->(DbSeek("MTR911"+Space(4)+"08"))
				Reclock("SX1",.F.)
				SX1->X1_CNT01:=_cAlm
				SX1->(MSUNLOCK())
			End
			U_Matr911K()
		End
	End
	RestArea( _cArea)
Return



Static Function MostraFoto(_cProduto)
	Local _cArea:=GetArea()

//FSigamat()
//Return

	If !Empty(_cProduto)
		//_cAlm:=aViewB2[oListBox:nAT,2]
		SB1->(DbSetOrder(1))
		If SB1->(DbSeek(xFilial("SB1")+_cProduto))

			@ 000,000 To 405,400 DIALOG oDlgT TITLE "Foto del Producto"

			@05,05 TO 200,200 LABEL ("Foto") OF oDlgT PIXEL  //"Foto" 193/105
			If Empty(SB1->B1_BITMAP)
				@ 80,30 SAY ("Foto No Disponible") SIZE 50,8 PIXEL COLOR CLR_BLUE OF oDlgT //"Foto n?o disponivel"
			Else
				//@ 10,10 REPOSITORY oBitPro OF oDlgT NOBORDER SIZE 350,350 PIXEL
				@ 05,05 REPOSITORY oBitPro OF oDlgT NOBORDER SIZE 200,200 PIXEL
				Showbitmap(oBitPro,SB1->B1_BITMAP,"")
				oBitPro:lStretch:=.T. //Ajustar al tamaño del Dialog
				oBitPro:Refresh()
			Endif
			ACTIVATE DIALOG ODLGT CENTERED
		End
	End
Return


//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
//³ Función que muestra los datos del Sigamat - Tabla SM0                   ³
//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
Static Function FSigamat
	Local _aQuery 	:=	{}
	Local cSM0		:= 	""

	DbSelectArea("SM0")
	DbSetOrder(1)
	DbGoTop()

	While !Eof()
		_cNomeEmp := Alltrim(SM0->M0_FILIAL)+" / "+Alltrim(SM0->M0_NOME)
		_cCodEmp  := SM0->M0_CODIGO+" / "+SM0->M0_CODFIL
		cSM0 += _cCodEmp + "-----"+_cNomeEmp+Chr(13)+Chr(10)
		DbSkip()
	EndDo
	Aviso("SM0",cSM0,{"OK"})
Return

static function valCanti(cProduto)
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

	IF esProduccion == "1"
		RETURN .F.
	ENDIF
	cDepositos := GETMV("MV_UCONESP")

	cDepositos := StrTokArr(AllTrim(cDepositos), ",")

	//cQuery := "SELECT  SUM(B2_QATU) B2_QATU, SUM(B2_SALPEDI) B2_SALPEDI "

	// Efrain modificando la consulta para obtener stock actual
	cQuery := "SELECT B2_LOCAL, B2_QATU "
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

/*
	IF Select("QRY_CANT")> 0  .And. !QRY_CANT->(Eof())
		nB2Saldi := QRY_CANT->B2_SALPEDI
		nB2Qatu := QRY_CANT->B2_QATU

		If Select("QRY_CANT") > 0
			QRY_CANT->(DbCloseArea())
		EndIf

		RestArea(aArea)
	EndIf
*/
	// Efrain agregando calculo de prevista entrada (no contempla SC1 - Sol. Compras/Importacion)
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

	RestArea(aArea)

	nPedFut := pedFut2(cProd)
	nPedRem := segunPed2(cProd)
	nPedDir := pedDirect2(cProd)
	nDisponible := (nPedFut + nPedRem + nPedDir)
	nTotDisp := (nB2Qatu - nDisponible + nB2Saldi)

	If nTotDisp <= 0
		return .T.
	EndIf

return  .F.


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
	cQryAux += "   AND SC6.C6_LOCAL = '" + cxLocal + "' "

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
	cQryAux += "   AND SC6.C6_LOCAL = '" + cxLocal + "' "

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
	cQryAux += "   AND SC6.C6_LOCAL = '" + cxLocal + "' "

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





// Cantidad pedida en ventas ( venta futura)

Static Function pedFut2(cxProd, cxLocal)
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
Static Function segunPed2(cxProd, cxLocal)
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





Static function pedDirect2(cxProd, cxLocal)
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

/**********************************************************************
	Efrain Agregando funcion para calcular la prevista entrada
	No toma en cuenta las solicitudes de compra y de Importacion (SC1)
	08/01/2026
***********************************************************************/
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
