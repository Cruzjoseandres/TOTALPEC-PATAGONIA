/* =============================================================================
   COMPRA ANTICIPADA (03/11/2026): copia del oficial
   (TOTALPEC RESULTAR\SIGAFAT\Rutinas\factdire.prw, identico al de
   TOTALPEC PASAR\Redondeo y precio y \Precios y Flete) con UN cambio: un
   pedido de remito (C5_DOCGER = "2") ya no se procesa aca. Ver el bloque
   "COMPRA ANTICIPADA" antes del control de bloqueos de la SC9.

   OJO: las otras dos copias de PASAR siguen sin este cambio. Si alguno de esos
   proyectos se pasa despues que este, su factdire pisa este en el RPO.
   ============================================================================= */
#INCLUDE "RWMAKE2.CH"
#INCLUDE "MATA410.CH"
#INCLUDE "PROTHEUS.CH"
#INCLUDE "XMLXFUN.CH"
#INCLUDE "TBICONN.CH"
#INCLUDE "FWEVENTVIEWCONSTS.CH"
#INCLUDE "FWADAPTEREAI.CH"
#INCLUDE "FWMVCDEF.CH"
#INCLUDE "CRMDEF.CH"
#INCLUDE "APWIZARD.CH"
/*/
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÚÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÂÄÄÄÄÄÄÂÄÄÄÄÄÄÄÄÄÄÄ¿±±
±±³Fun‡„o    ³MA410PvNfs³ Autor ³ Eduardo Riera         ³ Data ³25.07.2005 ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³          ³Funcao de calculo preparação do doocumento de saída.         ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³Parametros³ExpC1: Alias do Pedido de Venda                              ³±±
±±³          ³                                                             ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³Retorno   ³Nenhum                                                       ³±±
±±³          ³                                                             ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³Descri‡„o ³Esta funcao efetua a preparação do documento de saída, para o³±±
±±³          ³pedido de venda posicionado.                                 ³±±
±±ÃÄÄÄÄÄÄÄÄÄÄÅÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ´±±
±±³Uso       ³ Generico                                                    ³±±
±±ÀÄÄÄÄÄÄÄÄÄÄÁÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
/*/
user Function factdire(cAlias,nReg,nOpc)
	Local bloqueoPorStock := .F.
	Local bloqueoPorCredito := .F.
	Local aArea		:= GetArea()
	Local aAreaSF2	:= {}
	Local aPvlNfs		:= {}
	Local aRegistros	:= {}
	Local aTexto		:= {}
	Local aBloqueio	:= {{"","","","","","","",""}}
	Local aNotas		:= {}
	Local lQuery		:= .F.
	Local cAliasSC9	:= "SC9"
	Local cAliasSC6	:= "SC6"
	Local nPrcVen		:= 0
	Local nQtdLib		:= 0
	Local nItemNf		:= 0
	Local nX			:= 0
	Local cSerie		:= ""
	Local lOk			:= .F.
	Local oWizard		:= NIL
	Local oListBox	:= NIL
	Local lContinua	:= .T.
	Local lCond9		:= GetNewPar("MV_DATAINF",.F.)	//Caso existam diferentes códigos de serviço no Pedido de Vendas, deverá ser gerada uma nota fiscal para cada código.
	Local cFunName	:= FunName()
	Local lTxMoeda	:= .F.
	#IFDEF TOP
		Local cQuery	:= ""
	#ENDIF
	Local dDataMoe	:= dDataBase
	Local lConfirma	:= .T.
	Local lDataFin	:= .F.
	Local lNfeQueb	:= GetNewPar("MV_NFEQUEB",.F.) .And. cPaisLoc == "BRA"
	Local lBlqISS		:= .T.
	Local bCondExec	:= {||}
	Local nY			:= 0
	Local lReajuste	:= .F.
	Local aTotsNF		:= {}
	Local lUsaNewKey	:= TamSX3("F2_SERIE")[1] == 14 // Verifica se o novo formato de gravacao do Id nos campos _SERIE esta em uso
	Local cSerieId	:= IIf( lUsaNewKey , SerieNfId("SF2",4,"F2_SERIE",dDataBase,A460Especie(cSerie),cSerie) , cSerie )
	Local lIntACD		:= SuperGetMV("MV_INTACD",.F.,"0") == "1"
	Local lM410ALDT	:= ExistBlock("M410ALDT")
	Local lM461DINF	:= ExistBlock("M461DINF")
	Local lAGRUBS		:= SuperGetMV("MV_AGRUBS",.F.,.F.)
	Local cTrcNum		:= ""
	Local lTrcNum		:= IIf(lAGRUBS,SC5->(ColumnPos("C5_TRCNUM"))>0,.F.)	//Campo da Agroindustria
	Local lAgrMoeda	:= .F.
	Local aAgrArea	:= {}
	Local cOldArea	:= ""
	Local cFilSF2		:= xFilial("SF2")
	Local tipoPago := ""
Local nNFSOpc  := 0       // que decidio U_NFSPrev (ver NFSGEN.prw)
	Local lGerouNF := .F.
	Local nSD2Ant  := 0
	Local cPedFat  := ""

	// Se lMudouNum for .T. significa que o usuario alterou o numero da nota em MV_TPNRNFS == "3"
	// e o sistema deve respeitar o novo numero contido em cNumero
	Private lMudouNum		:= .F.
	Private cNumero		:= ""
	Private cIdPV			:= ""
	Private cPV410		:= ""
	// variaveis criadas para chamada da funcao A460AcumIt() no fonte MATA460 - calcular o total da nota e bloquear se total inferior ao valor minimo a faturar (parametro 12 do pergunte MT460A)
	Private nAcresFin		:= SC5->C5_ACRSFIN
	Private cMVARREFAT	:= SuperGetMv("MV_ARREFAT")
	Private aTamSX3		:= TamSX3("F2_VALBRUT")
	Private nBaseFIcm		:= 0
	Private nBaseFIpi		:= 0
	Private nBaseISS		:= 0
	Private nBaseIRF		:= 0
	Private nBItemInss	:= 0
	Private nBaseInss		:= 0
	Private nDecimal		:= TamSx3("F2_VALBRUT")[2]
	// EET 16/07/2026 - El estandar (A468NIMP) pasa nPrcBruto a M468ACRE, pero en
	// esa funcion la variable se llama nPrcBrut (typo del padrao). Se declara aca
	// (factdire queda en el stack durante a468NFatura) para que el ExecBlock no
	// reviente con 'variable does not exist NPRCBRUTO'. M468ACRE ignora PARAMIXB[2],
	// asi que el valor da igual.
	Private nPrcBruto := 0
	Private _aM460Dlt := {}   // M460FIM publica aca el delta de redondeo por factura
	private cCondiPago := SC5->C5_CONDPAG// nahim factura directa
	private lDire := .t.

	//	private lMSAuto := .T. // nahim factura directa

	//-- COMPRA ANTICIPADA (03/11/2026): esta rutina solo FACTURA. Un pedido de
	//-- remito (C5_DOCGER = "2") no se procesa aca: el remito se genera con la
	//-- rutina estandar de generacion de remitos, que toma solo lo liberado.
	//-- Va antes del control de bloqueos a proposito: MT410INC llama a esta
	//-- rutina al incluir CUALQUIER pedido, incluido el segundo pedido de la
	//-- entrega futura, y ahi el remito no tiene stock todavia (la mercaderia
	//-- llega con el despacho real) y cortaba con "Pedido con bloqueo de stock".
	//-- Llamada desde MT410INC: sale en silencio. Desde el menu: avisa.
	If SC5->C5_DOCGER == "2"
		If !FWIsInCallStack("U_MT410INC")
			FWAlertWarning("Este pedido es de remito. Los remitos se generan desde la rutina estandar de generacion de remitos.", "Facturacion directa")
		EndIf
		RestArea(aArea)
		Return
	EndIf
	//Oscar: Validando si existe bloqueo en el pedido de venta antes de iniciar facturacion

	DbSelectArea("SC9")
	DbSetOrder(14)

	If dbSeek(xFilial("SC9")+SC5->C5_NUM)
		While !EOF() .AND. C9_PEDIDO == SC5->C5_NUM
			if SC9->C9_BLEST == "02"
				bloqueoPorStock := .T.
				EXIT
			EndiF
			if SC9->C9_BLCRED == "01"
				bloqueoPorCredito := .T.
				EXIT
			EndiF
			SC9->(dbSkip())
		end
	EndIf

	SC9->(DbCloseArea())
	RestArea(aArea)

	if bloqueoPorStock
		FWAlertWarning("La facturación y cobro automaticos no se efectuaran para este pedido", "Pedido con bloqueo de stock")
		return
	endif
	if bloqueoPorCredito
		FWAlertWarning("La facturación y cobro automaticos no se efectuaran para este pedido", "Pedido con bloqueo por credito")
		return
	EndIf

	if(SC5->C5_CONDPAG != "000")
		PUBLIC bloqueEdicion := ""
	Endif


	lCond9   := IIf(ValType(lCond9)<>"L",.F.,lCond9)
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³Retorna o SetFunName que iniciou a rotina                               ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	SetFunName("MATA461")
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³ Montagem da Interface                                                  ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	aadd(aTexto,{})
	aTexto[1] := STR0278+CRLF //"Esta rotina tem como objetivo ajuda-lo na preparação do documento "
	aTexto[1] += STR0279+SC5->C5_NUM+STR0280+CRLF+CRLF //"de saída do pedido de venda número: "###"."
	aTexto[1] += STR0281 //"O próximo passo será verificar o status de liberação do pedido de venda."
	aadd(aTexto,"")
	aTexto[2] := PadC(STR0282+SC5->C5_NUM,160)+CRLF+CRLF //"Pedido de Venda: "
	aTexto[2] += STR0283 //"O assistente identificou que o pedido de venda encontra-se liberado e irá utilizar "
	aTexto[2] += STR0284+CRLF+CRLF //"os itens aptos a faturar para preparar o documento de saída."
	aTexto[2] += STR0285  //"Caso o pedido não esteja totalmente liberado, os itens não liberados serão desprezados."
	aadd(aTexto,"")
	aTexto[3] := PadC(STR0282+SC5->C5_NUM,160)+CRLF+CRLF //"Pedido de Venda: "
	aTexto[3] += STR0286 //"O assistente identificou que o pedido de venda não possui itens liberados e irá realizar "
	aTexto[3] += STR0287  //"a liberação de todos os itens do pedido de venda, conforme os parâmetros do sistema."
	aadd(aTexto,"")
	aTexto[4] := PadC(STR0282+SC5->C5_NUM,160)+CRLF+CRLF //"Pedido de Venda: "
	aTexto[4] += STR0288 //"O assistente identificou que o pedido de venda esta liberado (totalmente ou parcialmente) e irá utilizar "
	aTexto[4] += STR0289  //"os itens liberados para preparar o documento de saída."
	aadd(aTexto,"")
	aTexto[5] := PadC(STR0282+SC5->C5_NUM,160)+CRLF+CRLF //"Pedido de Venda: "
	aTexto[5] += STR0290 //"O assistente concluiu com sucesso todos os passos para preparação do documento "
	aTexto[5] += STR0291 +CRLF+CRLF //"de saída. "
	aTexto[5] += STR0292 //"O documento de saída será gerado após a confirmação da série do documento de saída."
	aadd(aTexto,"")
	aTexto[6] := PadC(STR0282+SC5->C5_NUM,160)+CRLF+CRLF //"Pedido de Venda: "
	aTexto[6] += STR0290 //"O assistente concluiu com sucesso todos os passos para preparação do documento "
	aTexto[6] += STR0291 +CRLF+CRLF //"de saída. "
	aTexto[6] += STR0293 //"O documento de saída não será gerado neste momento, pois não há itens aptos a faturar. "
	If lNfeQueb
		aadd(aTexto,"")
		aTexto[7] := PadC(STR0282+SC5->C5_NUM,160)+CRLF+CRLF //"Pedido de Venda: "
		aTexto[7] += STR0306 +CRLF+CRLF //"O documento de saída não poderá será gerado por esta rotina, pois este pedido de vendas possui itens com códigos de serviço diferentes."
		aTexto[7] += STR0307 +CRLF+CRLF	//"De acordo com configuração do parâmetro MV_NFEQUEB, será gerado uma nota fiscal para cada código de serviço, portanto utilize a rotina de preparação de Documento de Saída para faturar este pedido."
		aTexto[7] += STR0308			//"Esta rotina está localizada em Atualizações-> Faturamento-> Documento de Saída (MATA460A) e irá fazer o tratamento de quebra dos itens gerando as notas fiscais."
	EndIf
	If ( ExistBlock("M410PVNF") )
		lContinua := ExecBlock("M410PVNF",.f.,.f.,nReg)
	EndIf
	//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
	//³Verifica se o usuario tem premissao para gerar   o ³
	//³documento de saida                                 ³
	//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
	If cPaisLoc <> "BRA" .AND. FieldPos("C5_CATPV") > 0 .AND. !Empty(SC5->C5_CATPV)
		If AliasIndic("AGS") //Tabela que relaciona usuario com os Tipos de Pedidos de vendas que ele tem acesso
			DBSelectArea("AGS")
			DBSetOrder(1)
			If DBSeek(xFilial("AGS") + __cUserId) //Se não encontrar o usuário na tabela, permite ele alterar o pedido
				If !DBSeek(xFilial("AGS") + __cUserId + SC5->C5_CATPV) //Verifica se o usuario tem premissao
					MsgStop(STR0300 + " " + STR0301 + " " + STR0302)//"Este usuario nao tem permissao para gerar documentos de saida para pedidos de venda com esse tipo."
					lContinua := .F.
				EndIf
			EndIf
		EndIf
	EndIf
	If lIntACD
		(cAliasSC9)->(Dbsetorder(1))
		If (cAliasSC9)->(dbSeek(xFilial(cAliasSC9)+SC5->C5_NUM))
			If !Empty ((cAliasSC9)->C9_ORDSEP)
				CB7->(DBsetorder(1))
				If CB7->(DbSeek(xFilial("CB7")+SC9->C9_ORDSEP))
					If !(!'*03' $ CB7->CB7_TIPEXP .AND. CB7->CB7_STATUS >= "4" .AND. !"*09" $ CB7->CB7_TIPEXP)
						MsgAlert('Pedido '+SC5->C5_NUM+' com ordem de separação '+SC9->C9_ORDSEP+' não concluida')
						lContinua:=.F.
					EndIf
				EndiF
			EndIf
		Endif
	Endif
	If lContinua .AND. Substr(cAcesso,51,1) != "S"
		cOldArea	:= Alias()
		aAreaSF2	:= SF2->(GetArea())
		SF2->(DbSetOrder(3))	//F2_FILIAL+F2_ECF+DTOS(F2_EMISSAO)+F2_PDV+F2_SERIE+F2_MAPA+F2_DOC
		SF2->(MsSeek(cFilSF2+Space(Len(SF2->F2_ECF))+"z",.T.))
		SF2->(DbSkip(-1))
		If ( dDataBase < SF2->F2_EMISSAO )
			Help(" ",1,"DATNF")
			lContinua := .F.
		EndIf
		If lContinua
			SF2->(MsSeek(cFilSF2+"S"+"z",.T.))
			SF2->(DbSkip(-1))
			If ( dDataBase < SF2->F2_EMISSAO )
				Help(" ",1,"DATNF")
				lContinua := .F.
			EndIf
		EndIf
		RestArea(aAreaSF2)
		DbSelectArea(cOldArea)
	EndIf
	If lContinua
		If !lNfeQueb
			bCondExec := {|| Ma410LbNfs(1,@aPvlNfs,@aBloqueio),oWizard:SetPanel(IIf(!Empty(aPvlNfs) .Or. !Empty(aBloqueio),1,2))}
		Else
			//Verifica se existem itens com códigos de serviço diferentes quando o parâmetro MV_NFEQUEB estiver ativo.
			lBlqISS := A410BloqIss(SC5->C5_NUM)
			If !lBlqISS
				bCondExec := {|| oWizard:SetPanel(7)}
			Else
				bCondExec := {|| Ma410LbNfs(1,@aPvlNfs,@aBloqueio),oWizard:SetPanel(IIf(!Empty(aPvlNfs) .Or. !Empty(aBloqueio),1,2))}
			EndIF
		EndIf

		Ma410LbNfs(1,@aPvlNfs,@aBloqueio) // Nahim
		Ma410LbNfs(2,@aPvlNfs,@aBloqueio) // Nahim
		lOk := .T. // Nahim

		If Empty(aBloqueio) .AND. !Empty(aPvlNfs) .And. lOk
			If cPaisLoc<>"BRA"
				aReg:={}
				For nX:=1 To Len(aPvlNfs)
					Aadd(aReg,aPvlNfs[nX][8])
				Next
				If SC5->C5_DOCGER=="2"		//gerar remision
					ProcRegua(Len(aReg))
					Pergunte("MT462A",.F.)
					aParams:={MV_PAR09,MV_PAR10,MV_PAR11,MV_PAR12,01,SC5->C5_MOEDA}
					cMarca:=GetMark(,'SC9','C9_OK')
					cMarcaSC9:=cMarca
					For nX:=1 To Len(aReg)
						IncProc()
						SC9->(DbGoTo(aReg[nX]))
						RecLock("SC9",.F.)
						Replace SC9->C9_OK With cMarca
						SC9->(MsUnLock())
					Next
					If cPaisLoc == "ARG"
						If !Pergunte("PVXARG",.T.)
							Return .F.
						Endif
						cLocxNFPV := MV_PAR01
						lLocxAuto  := .F.
						cIdPVArg := POSICIONE("CFH",1, xFilial("CFH")+cLocxNFPV,"CFH_IDPV")
						If !F083ExtSFP(MV_PAR01, .T.)
							Return .F.
						EndIf
					EndIf
					SetInvert(.F.)
					A462ANGera(Nil,cMarca,.T.,aReg,.F.,aParams)
				Else						//gerar fatura

					///hay algun bloqueado antes de facturar
					bloqueoPorStock := .F.
					bloqueoPorCredito := .F.

					DbSelectArea("SC9")
					DbSetOrder(14)

					If dbSeek(xFilial("SC9")+SC5->C5_NUM)
						While !EOF() .AND. C9_PEDIDO == SC5->C5_NUM
							if SC9->C9_BLEST == "02"
								bloqueoPorStock := .T.
								EXIT
							EndiF
							if SC9->C9_BLCRED == "01"
								bloqueoPorCredito := .T.
								EXIT
							EndiF
							SC9->(dbSkip())
						end
					EndIf

					SC9->(DbCloseArea())
					RestArea(aArea)

					if bloqueoPorStock
						FWAlertWarning("La facturación y cobro automaticos no se efectuaran para este pedido", "Pedido con bloqueo de stock")
						return
					endif
					if bloqueoPorCredito
						FWAlertWarning("La facturación y cobro automaticos no se efectuaran para este pedido", "Pedido con bloqueo por credito")
						return
					EndIf

					Pergunte("MTA410FAT",.F.) // nahim confirma
					aParams :=	{SC5->C5_NUM,SC5->C5_NUM,; //Pedido de - ate
					SC5->C5_CLIENTE,SC5->C5_CLIENTE,; //Cliente de - ate
					SC5->C5_LOJACLI,SC5->C5_LOJACLI,; //Loja de - ate
					MV_PAR01,MV_PAR02,; //Grupo de - ate
					MV_PAR03,MV_PAR04,; //Agregador de - ate
					MV_PAR05,MV_PAR06,MV_PAR07,; //lDigita # lAglutina # lGeraLanc
					2       ,MV_PAR08,MV_PAR09,; //lInverte# lAtuaSA7  # nSepara
					MV_PAR10, 2,; //nValorMin# proforma
					"",'zzzzzzzzzzz',;//Trasnportadora de - ate
					MV_PAR11,MV_PAR12,;//Reajusta na mesma nota  # Fatura Ped. Pela
					MV_PAR13,MV_PAR14,; // Moeda para Faturamento
					If(SC5->C5_TIPO<>"N",2,1)} // Tipo de Pedido
						If (cPaisLoc == "ARG")
							//Controle de ponto de venda para argentina.
							If Pergunte("PVXARG",.T.)
								If F083ExtSFP(MV_PAR01, .T.)
									cPV410 := MV_PAR01
									cIdPV	:= POSICIONE("CFH",1, xFilial("CFH")+MV_PAR01,"CFH_IDPV")
									a468NFatura("SC9",aParams,aReg,Nil)
								EndIf
							EndIf
						Else
							// LA VENTANA "Facturas que se generaran" DEL ESTANDAR SE OCULTA.
							//
							// Mostraba un previo que no coincide con la factura: convierte el
							// precio a bolivianos con 6 decimales (mata468n.prx 10285/10286)
							// y recien despues multiplica por la cantidad, mientras que la
							// factura redondea el UNITARIO a 2 por el SIAT (ver MSD2460).
							// Pedido 024022: la ventana decia 12.383,82 y la factura sale en
							// 12.384,00. Corregir ESE numero no se puede -aFacs y aTitles son
							// LOCAL de a468nNotas y no hay ExistBlock antes del Activate-.
							//
							// lMSAuto es Private y el estandar la declara SOLO si no existe
							// (mata468n.prx 7881): puesta en .T. desde aca, la 8172 no arma el
							// dialogo y confirma derecho. Mismo criterio que NOLA.
							//
							// MV_XVERNFS = "S" para volver a ver la del estandar.
							//
							// Primero va NUESTRA ventana (U_NFSPrev), que devuelve:
							//   1 = facturar sin la del estandar
							//   2 = facturar mostrandola, para cambiar serie o numero
							//   0 = no facturar
							// Si NFSGEN no esta compilado se cae al comportamiento por
							// parametro, sin preguntar.
							nNFSOpc := 1
							If FindFunction('U_NFSPrev')
								nNFSOpc := U_NFSPrev(SC5->C5_NUM)
							Else
								nNFSOpc := IIf(SuperGetMV("MV_XVERNFS", .F., "N") == "S", 2, 1)
							EndIf

							If nNFSOpc == 0
								RestArea(aArea)
								Return .F.
							EndIf

							Private lMSAuto     := ( nNFSOpc == 1 )
							Private lMsErroAuto := .F.

							cPedFat := SC5->C5_NUM
							nSD2Ant := QtdSD2Ped(cPedFat)

							a468NFatura("SC9",aParams,aReg,Nil)

							// En modo automatico los errores NO abren dialogo solos: si algo
							// fallo hay que mostrarlo, no tragarlo.
							If lMSAuto .And. lMsErroAuto
								MostraErro()
							EndIf

							// lMSAuto era SOLO para el grid del faturamento: se resetea para
							// que no se filtre a lo que viene despues en este mismo fuente.
							lMSAuto := .F.

							lGerouNF := (QtdSD2Ped(cPedFat) > nSD2Ant)

							If lGerouNF
								ajustarSE1()   // cuadra el titulo (SE1) con el total redondeado (SD2 aun abierta)

								// LA VENTANA PROPIA. Aca la SF2 y la SE1 ya estan grabadas y
								// cuadradas, asi que muestra el numero de factura y el importe DE
								// VERDAD, no una prevision. Ver NFSGEN.prw.
								//
								// OJO AL ORDEN: va ANTES de ajustarD2_UDESC porque esa termina con
								// SD2->(DbCloseArea()) y NFSGen entra por la SD2 (indice 20) para
								// saber que facturas salieron de este pedido.
								If FindFunction('U_NFSGen')
									U_NFSGen(cPedFat)
								EndIf

								ajustarD2_UDESC()
							EndIf
						EndIf
						//					Endif
					Endif
				EndIf
			EndIf
		EndIf
		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³Retorna o SetFunName que iniciou a rotina                               ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		SetFunName(cFunName)
		//Mensagem para o usuário em caso de existirem notas com datas onde não foram encontrados valores de moeda cadastrados
		If lTxMoeda
			Aviso(STR0295,STR0303,{STR0304}) //"Mensagens"###"Alguns pedidos nao foram gerados pois nao existe taxa para a moeda na data!"
		EndIf
		If lDataFin
			Aviso(STR0295,STR0305,{STR0304})	//"Alguns itens não foram gerados, pois não são permitidas movimentações financeiras com datas menores que a data limite de movimentações no Financeiro. Verificar o parâmetro MV_DATAFIN."
		EndIf
		//Limpa controle de quebra de NF / Rateio de Frete.
		__lNumItem := .F.
		MaNfsEnd(.T.)
		//ÚÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄ¿
		//³Carrega perguntas do MATA410                                            ³
		//ÀÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÄÙ
		Pergunte("MTA410",.F.)
		RestArea(aArea)
        /* Se comento esta parte para que solo se genere la factura y no el cobro automatico 01/07/2024
		If FunName() == "MATA410"
			tipoPago := SC5->C5_XTIPAGO
			cBancoSelected := SC5->C5_BANCTRN 
		ENDIF
	
        //Se Cancelará el cobro automatico por el momento
		If Type("renSE1") <> "U" .AND. !Empty(tipoPago) .AND. !(tipoPago $ "05|06") 
			//		Fina087A(renSE1)
			u_cobAutom(cBancoSelected)
			//SERVICIO
			// agora sim limpa o objeto ou , limpa a instancia usando freeobj()
		Else
			FWAlertSuccess("Se ha generado la factura y documento por cobrar exitosamente", "Facturación exitosa")

		EndIf*/

		If lGerouNF
			FWAlertSuccess("Se ha generado la factura y documento por cobrar exitosamente", "Facturación exitosa")
		ElseIf nNFSOpc == 1
			FWAlertWarning("No se generó ninguna factura para este pedido.", "Facturación directa")
		EndIf

		bloqueEdicion := NIL
		FreeObj(bloqueEdicion)

		renSE1 := NIL
		FreeObj(renSE1)
	// agora sim limpa o objeto ou , limpa a instancia usando freeobj()
		_nValFac := NIL
		FreeObj(_nValFac)

		nValBrut := NIL	//Oscar 28/01/2025
		FreeObj(nValBrut)

		cCondiPago := NIL
		FreeObj(cCondiPago)
		lDesdFact := nil
		FreeObj(lDesdFact)
Return

static function ajustarD2_UDESC()
	DbSelectArea("SD2")
	DbSetOrder(20) 
	If dbSeek(xFilial("SD2")+SC5->C5_NUM) 
		While !EOF() .AND. D2_PEDIDO == SC5->C5_NUM
			RecLock("SD2",.F.)
			SD2->D2_UDESC := GETADVFVAL("SB1","B1_DESC",XFILIAL("SB1")+SD2->D2_COD,1,"N/E")
			SD2->(MSUnlock())
			SD2->(dbSkip())
		end
	EndIf
	
	SD2->(DbCloseArea())
return

/*
-------------------------------------------------------------------------------
 ajustarSE1 - Cuadra el/los titulo(s) de la SE1 con el total de la factura
              DESPUES de que MSD2460/M460FIM la redondearon a 2 decimales.

 El estandar genera los titulos (a468nDupl, mata468n.prx 3788) con el total
 ACUMULADO del loop = el VIEJO (antes del redondeo). M460FIM arregla la SF2
 pero corre ANTES de generarse la SE1, asi que el titulo queda con el importe
 viejo. Aca, ya con todo grabado, se cuadra la suma de titulos contra el
 F2_VALBRUT y el delta (centavos de redondeo) se pone en la ULTIMA parcela.

 Guard de tolerancia: solo se toca si la diferencia es de redondeo (centavos).
 Si es grande (retenciones u otra cosa), NO se toca.
-------------------------------------------------------------------------------
*/
static function ajustarSE1()
	Local aArea    := GetArea()
	Local aAreaSD2 := SD2->(GetArea())
	Local aAreaSF2 := SF2->(GetArea())
	Local aAreaSE1 := SE1->(GetArea())
	Local aFacts   := {}
	Local cK       := ""
	Local nI       := 0

	// Facturas generadas para este pedido (mismo indice que ajustarD2_UDESC)
	SD2->(DbSetOrder(20))
	If SD2->(dbSeek(xFilial("SD2") + SC5->C5_NUM))
		While !SD2->(Eof()) .And. SD2->D2_PEDIDO == SC5->C5_NUM
			cK := SD2->D2_DOC + "|" + SD2->D2_SERIE + "|" + SD2->D2_CLIENTE + "|" + SD2->D2_LOJA
			If aScan(aFacts, {|x| x[1] == cK}) == 0
				AAdd(aFacts, {cK, SD2->D2_DOC, SD2->D2_SERIE, SD2->D2_CLIENTE, SD2->D2_LOJA})
			EndIf
			SD2->(DbSkip())
		EndDo
	EndIf

	For nI := 1 To Len(aFacts)
		CuadraTit(aFacts[nI][2], aFacts[nI][3], aFacts[nI][4], aFacts[nI][5])
	Next nI

	SE1->(RestArea(aAreaSE1))
	SF2->(RestArea(aAreaSF2))
	SD2->(RestArea(aAreaSD2))
	RestArea(aArea)
Return


// Cuadra el titulo (SE1) y F2_VALFAT de UNA factura con el delta de redondeo
// que M460FIM publico. F2_VALFAT (= importe a cobrar = VALBRUT - retencion) y
// los titulos se generan DESPUES de M460FIM con el importe VIEJO; aca se los
// corrige por ese mismo delta. El delta va en la ULTIMA parcela receivable.
static function CuadraTit(cDoc, cSerie, cCli, cLoja)
	Local nDelta  := 0
	Local nRecUlt := 0
	Local nP      := 0
	Local cKey    := ""
	Local cK      := AllTrim(cDoc) + "|" + AllTrim(cSerie) + "|" + AllTrim(cCli) + "|" + AllTrim(cLoja)

	// Delta calculado por M460FIM para esta factura
	If Type("_aM460Dlt") != "A"
		Return
	EndIf
	nP := aScan(_aM460Dlt, {|x| x[1] == cK})
	If nP == 0
		Return                      // esta factura no se redondeo
	EndIf
	nDelta := Round(_aM460Dlt[nP][2], 2)
	If nDelta == 0
		Return
	EndIf

	// 1) F2_VALFAT (importe a cobrar de la factura)
	SF2->(DbSetOrder(1))   // F2_FILIAL+F2_DOC+F2_SERIE+F2_CLIENTE+F2_LOJA
	If !SF2->(MsSeek(xFilial("SF2") + cDoc + cSerie + cCli + cLoja))
		Return
	EndIf
	If SF2->(FieldPos("F2_VALFAT")) > 0
		RecLock("SF2", .F.)
		SF2->F2_VALFAT := Round(SF2->F2_VALFAT + nDelta, 2)
		SF2->(MsUnLock())
	EndIf

	// 2) SE1: ubico la ULTIMA parcela receivable SIN cobrar. Mismo seek que el
	//    estandar (mata468n.prx 3036): orden 2 por cliente+prefijo+num.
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
		Return
	EndIf

	SE1->(DbGoTo(nRecUlt))
	RecLock("SE1", .F.)
	SE1->E1_VALOR := Round(SE1->E1_VALOR + nDelta, 2)
	SE1->E1_SALDO := Round(SE1->E1_SALDO + nDelta, 2)
	// E1_VLCRUZ = valor del titulo en moneda 1 (estandar disxfunb.prw:904).
	If SE1->(FieldPos("E1_VLCRUZ")) > 0
		If SE1->E1_MOEDA > 1
			SE1->E1_VLCRUZ := Round(xMoeda(SE1->E1_VALOR, SE1->E1_MOEDA, 1, SE1->E1_EMISSAO), 2)
		Else
			SE1->E1_VLCRUZ := SE1->E1_VALOR
		EndIf
	EndIf
	SE1->(MsUnLock())

Return

//-----------------------------------------------------------------------------
// QtdSD2Ped - Cuenta los documentos (SD2) de un pedido por SQL parametrizado
//             (sin depender de indice SIX) para detectar si a468NFatura genero
//             factura o si el usuario cancelo la ventana estandar.
//-----------------------------------------------------------------------------
Static Function QtdSD2Ped(cPed)
	Local aArea  := GetArea()
	Local cAlias := GetNextAlias()
	Local cSql   := ""
	Local oStmt  := Nil
	Local nQtd   := 0

	If Empty(cPed)
		RestArea(aArea)
		Return 0
	EndIf

	cSql := "SELECT COUNT(DISTINCT D2_DOC + D2_SERIE) AS QTD "
	cSql += "FROM " + RetSqlName("SD2") + " SD2 "
	cSql += "WHERE SD2.D2_FILIAL = ? "
	cSql += "  AND SD2.D2_PEDIDO = ? "
	cSql += "  AND SD2.D2_ESPECIE = 'NF' "
	cSql += "  AND SD2.D_E_L_E_T_ = ' ' "

	cSql := ChangeQuery(cSql)
	oStmt := FWPreparedStatement():New(cSql)
	oStmt:SetString(1, xFilial("SD2"))
	oStmt:SetString(2, AllTrim(cPed))
	cSql := oStmt:GetFixQuery()
	oStmt:Destroy()

	MpSysOpenQuery(cSql, cAlias)
	If !(cAlias)->(Eof())
		nQtd := (cAlias)->QTD
	EndIf
	(cAlias)->(DbCloseArea())

	RestArea(aArea)

Return nQtd
