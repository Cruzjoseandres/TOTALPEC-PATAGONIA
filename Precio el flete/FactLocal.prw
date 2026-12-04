#INCLUDE "RWMAKE2.CH"
#INCLUDE "PROTHEUS.CH"
#INCLUDE "TOPCONN.CH"
#INCLUDE "FONT.CH"
#DEFINE DMPAPER_LETTER 1   // Letter 8 1/2 x 11 in
#DEFINE FL_YINIDET 1020    // Y inicial del detalle (debajo de cabecera de tabla en 1005)
#DEFINE FL_YMAXDET 2220    // Tope vertical del detalle antes de Subtotal (en Y=2260)
#DEFINE FL_YPASO     50    // Paso vertical entre renglones del detalle
#DEFINE FL_TAMDESC   55    // Maximo de caracteres por renglon de descripcion (X=430..1230)

/*
----------------------------------------------------------------------------
||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||
||+----------------------------------------------------------------------+||
|| Programa  | FactLocal  autor |   Edson             Data  | 22/11/2019  ||
||+----------------------------------------------------------------------+||
|| Descricao | Emision de Factura de salida con Codigo QR                 ||
||+----------------------------------------------------------------------+||
|| Uso       | MP12BIB      				                          	  ||
||+----------------------------------------------------------------------+||
||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||||
----------------------------------------------------------------------------
*/

User Function FactLocal(cxNro1,cxNro2,cxSerie,nLinInicial,cxTitulo)

	FatLocal('Factura De Salida Local',.F.,cxNro1,cxNro2,cxSerie,nLinInicial,cxTitulo)

Return nil

Static function FatLocal(cTitulo,bImprimir,cNroFat1,cNroFat2,cSerie,nLinInicial,cxTitulo)
	Private oPrn    := NIL
	Private oFont10  := NIL
	Private nTotPags := 1
	//private oDelete := delFiles():new()
	private nDespesa // nahim Terrazas 18/04/2019
	private lDespesUsada := .T. // nahim Terrazas 22/04/2019

	oPrn := TMSPrinter():New(cTitulo)
	oPrn:Setup()
	oPrn:SetCurrentPrinterInUse()
	oPrn:SetPortrait()
	oPrn:setPaperSize(DMPAPER_LETTER)

	DEFINE FONT oFont08 NAME "Arial" SIZE 0,08 OF oPrn
	DEFINE FONT oFont09 NAME "Arial" SIZE 0,09 OF oPrn
	DEFINE FONT oFont10 NAME "Arial" SIZE 0,10 OF oPrn
	DEFINE FONT oFont10N NAME "Arial" SIZE 0,10 Bold  OF oPrn
	DEFINE FONT oFont105N NAME "Arial" SIZE 0,10.5 Bold  OF oPrn
	DEFINE FONT oFont11 NAME "Arial" SIZE 0,11 OF oPrn
	DEFINE FONT oFont11N NAME "Arial" SIZE 0,11 Bold  OF oPrn
	DEFINE FONT oFont12 NAME "Arial" SIZE 0,12 OF oPrn
	DEFINE FONT oFont12N NAME "Arial" SIZE 0,12 Bold  OF oPrn
	DEFINE FONT oFont30N NAME "Arial" SIZE 0,30 OF oPrn
	DEFINE FONT oFont40N NAME "Arial" SIZE 0,40 OF oPrn
	FatMat(cNroFat1,cNroFat2,cSerie,cTitulo,bImprimir,1,nLinInicial,cxTitulo) //Impresion de factura
return Nil

static function FatMat(cDoc1,cDoc2,cSerie,cTitulo,bImprimir,nCopia,nLinInicial,cxTitulo)
	Local aDupla    := {}
	Local aDetalle  := {}
	Local nCantReg  := 0
	Local bSw	    := .T.
	Local cMsgFat   := ""
	Local NextArea  := GetNextAlias()
	Local cDireccion := ""
	Local cTelefono := ""
	Local cFilFact  := ""
	Local cPedid    := ""
	Local aDados
	Local nI
	Local i
	Local cCodCam   := ""
	Local cDescCam  := ""
	Local cTxtCam   := ""
	Local cCodRut   := ""
	Local cDescRut  := ""
	Local cTxtRut   := ""
	Local cCodDis   := ""
	Local cDescDis  := ""
	Local cTxtDis   := ""
	Local cTxtLug   := ""
	Local nFreteC5  := 0.0
	Local nPrcFrete := 0.0
	Local nFreteTot := 0.0
	Local cNomeCli  := ""
	Local cNitCli   := ""
	Local cSql	    := "SELECT F2_VALBRUT,A1_CGC,A1_NOME,F2_FILIAL,F2_REFTAXA,F2_REFMOED,F2_SERIE,F2_DOC,F2_NUMAUT,F2_EMISSAO,F2_UNOME,F2_UNITCLI,F2_COND,F2_VALFAT,ROUND(F2_DESCONT,2) F2_DESCONT,F2_BASIMP1,F2_CODCTR,FP_DTAVAL,F2_USRREG,D2_PEDIDO,A1_MUN, A1_BAIRRO,A1_END"
	cSql		    := cSql+",F2_CLIENTE,F2_LOJA,F2_ESPECIE,F2_VEND1,D2_REMITO,D2_SERIREM,D2_CLIENTE,D2_COD,D2_ITEM,D2_FILIAL,D2_LOJA ,F2_MOEDA,FP_UACTIVI,F2_FRETE "
	cSql		:= cSql+" FROM " + RetSqlName("SF2 ") +" SF2 JOIN " + RetSqlName("SA1") +" SA1 ON (A1_COD=F2_CLIENTE AND (F2_DOC BETWEEN '"+cDoc1+"' AND '"+cDoc2+ "' ) AND F2_SERIE='"+cSerie+"' AND SF2.D_E_L_E_T_ =' ' AND SA1.D_E_L_E_T_ =' ' AND A1_LOJA=F2_LOJA AND F2_ESPECIE='NF' ) "
	cSql		:= cSql+" JOIN " + RetSqlName("SD2") +" SD2 ON (D2_FILIAL=F2_FILIAL AND D2_DOC=F2_DOC AND D2_SERIE=F2_SERIE AND D2_LOJA=F2_LOJA AND D2_ITEM='01' AND SD2.D_E_L_E_T_ =' ') "
	cSql		:= cSql+" JOIN " + RetSqlName("SFP") +" SFP ON (FP_FILUSO=F2_FILIAL AND FP_SERIE=F2_SERIE AND SFP.D_E_L_E_T_ =' ') "
	cSql		:= cSql+" AND F2_FILIAL='" + xFilial("SF2") + "' "
	cSql		:= cSql+" Order By F2_DOC"

	// Aviso("",cSql,{'ok'},,,,,.t.)

	dbUseArea(.T.,"TOPCONN",TcGenQry(,,cSql),NextArea ,.T.,.F.)
	dbSelectArea(NextArea)
	dbGoTop()

	//D2_FILIAL+D2_DOC+D2_SERIE+D2_CLIENTE+D2_LOJA+D2_COD+D2_ITEM
	If !Empty(D2_REMITO)
		cPedid:= GETADVFVAL("SD2","D2_PEDIDO",D2_FILIAL+D2_REMITO+D2_SERIREM+D2_CLIENTE+D2_LOJA+D2_COD+D2_ITEM,3,"erro")
	else
		cPedid := D2_PEDIDO
	ENDIF

	//	Alert("FactLocal - F2_NUMAUT"+F2_NUMAUT)


	//AÑADIR PARAMETRO TIPO DE CAMBIO DOLAR SI/NO-Mauricio Cabrera

	if(! EMPTY(F2_NUMAUT))//No deja imprimir si el numero de autorizacion esta mal realizado
		dbSelectArea(NextArea)
		While !(NextArea)->(Eof())
			bSw		:= .T.
			//		If (F2_UNROIMP>0)
			//			If (VldImpFat()==.F.)
			//				bSw		º:= .F.
			//				cMsgFat := cMsgFat+AllTrim(F2_DOC)+";"
			//			EndIf
			//		EndIf

			If ( bSw == .T.)
				If !Empty((NextArea)->D2_REMITO)
					cPedid := GETADVFVAL("SD2","D2_PEDIDO",(NextArea)->D2_FILIAL+(NextArea)->D2_REMITO+(NextArea)->D2_SERIREM+(NextArea)->D2_CLIENTE+(NextArea)->D2_LOJA+(NextArea)->D2_COD+(NextArea)->D2_ITEM,3,"erro")
				Else
					cPedid := (NextArea)->D2_PEDIDO
				EndIf

				cCodCam   := ""
				cDescCam  := ""
				cTxtCam   := ""
				cCodRut   := ""
				cDescRut  := ""
				cTxtRut   := ""
				cCodDis   := ""
				cDescDis  := ""
				cTxtDis   := ""
				cTxtLug   := ""
				nFreteC5  := 0.0
				nPrcFrete := 0.0

				If !Empty(cPedid)
					SC5->(DbSetOrder(1))
					If SC5->(DbSeek(xFilial("SC5") + cPedid))
						If SC5->(FieldPos("C5_XCAMION")) > 0
							cCodCam := AllTrim(SC5->C5_XCAMION)
						EndIf
						If SC5->(FieldPos("C5_XRUTAFL")) > 0
							cCodRut := AllTrim(SC5->C5_XRUTAFL)
						EndIf
						If SC5->(FieldPos("C5_XDISTFL")) > 0
							cCodDis := AllTrim(SC5->C5_XDISTFL)
						EndIf
						If SC5->(FieldPos("C5_ULUGENT")) > 0
							cTxtLug := AllTrim(SC5->C5_ULUGENT)
						EndIf
						If SC5->(FieldPos("C5_FRETE")) > 0
							nFreteC5 := SC5->C5_FRETE
						EndIf
						If SC5->(FieldPos("C5_XFRETE")) > 0
							nPrcFrete := SC5->C5_XFRETE
						EndIf
					EndIf
				EndIf

				cDescCam := fDescLogis("ZAD", cCodCam)
				If !Empty(cDescCam)
					cTxtCam := cCodCam + " - " + cDescCam
				ElseIf !Empty(cCodCam)
					cTxtCam := cCodCam
				Else
					cTxtCam := "NO ASIGNADO"
				EndIf

				cDescRut := fDescLogis("ZAE", cCodRut)
				If !Empty(cDescRut)
					cTxtRut := cCodRut + " - " + cDescRut
				ElseIf !Empty(cCodRut)
					cTxtRut := cCodRut
				Else
					cTxtRut := "NO ASIGNADA"
				EndIf

				cDescDis := fDescLogis("ZAF", cCodDis)
				If !Empty(cDescDis)
					cTxtDis := cCodDis + " - " + cDescDis
				ElseIf !Empty(cCodDis)
					cTxtDis := cCodDis
				Else
					cTxtDis := "NO ASIGNADO"
				EndIf

				If Empty(cTxtLug)
					cTxtLug := "NO ESPECIFICADO"
				EndIf

				nFreteTot := (NextArea)->F2_FRETE
				If nFreteTot == 0 .And. nFreteC5 > 0
					nFreteTot := nFreteC5
				EndIf

				If !Empty((NextArea)->F2_UNOME)
					cNomeCli := (NextArea)->F2_UNOME
				Else
					cNomeCli := (NextArea)->A1_NOME
				EndIf

				If !Empty((NextArea)->F2_UNITCLI)
					cNitCli := (NextArea)->F2_UNITCLI
				Else
					cNitCli := (NextArea)->A1_CGC
				EndIf

				AADD(aDupla,(NextArea)->F2_FILIAL)		  	//1
				AADD(aDupla,(NextArea)->F2_SERIE)           //2
				AADD(aDupla,(NextArea)->F2_DOC)             //3
				AADD(aDupla,(NextArea)->F2_NUMAUT)          //4
				AADD(aDupla,(NextArea)->F2_EMISSAO)         //5
				AADD(aDupla,cNomeCli)                       //6
				AADD(aDupla,cNitCli)                        //7
				AADD(aDupla,(NextArea)->F2_COND)            //8
				AADD(aDupla,(NextArea)->F2_VALFAT)          //9
				AADD(aDupla,(NextArea)->F2_DESCONT)         //10
				AADD(aDupla,(NextArea)->F2_VALBRUT)  		//11
				AADD(aDupla,(NextArea)->F2_CODCTR)          //12
				AADD(aDupla,(NextArea)->FP_DTAVAL)          //13
				AADD(aDupla,NIL)		                    //14
				AADD(aDupla,cPedid)		                    //15
				AADD(aDupla,(NextArea)->A1_MUN)		    	//16
				AADD(aDupla,(NextArea)->A1_BAIRRO)		    //17
				AADD(aDupla,(NextArea)->A1_END)		        //18
				AADD(aDupla,(NextArea)->F2_USRREG)		    //19
				AADD(aDupla,(NextArea)->F2_CLIENTE)		    //20
				AADD(aDupla,(NextArea)->F2_LOJA)		    //21
				AADD(aDupla,(NextArea)->F2_ESPECIE)		    //22
				AADD(aDupla,NIL)			                //23
				AADD(aDupla,NIL)			                //24
				AADD(aDupla,(NextArea)->F2_VEND1)			//25
				AADD(aDupla,(NextArea)->F2_REFTAXA)			//26
				AADD(aDupla,(NextArea)->F2_REFMOED)			//27
				AADD(aDupla,(NextArea)->F2_MOEDA)			//28
				AADD(aDupla,' ')			                //29
				AADD(aDupla,(NextArea)->F2_CLIENTE)			//30
				AADD(aDupla,nFreteTot)                      //31 Flete Total
				AADD(aDupla,cTxtCam)                        //32 Camion
				AADD(aDupla,cTxtRut)                        //33 Ruta
				AADD(aDupla,cTxtDis)                        //34 Distancia
				AADD(aDupla,cTxtLug)                        //35 Lugar Entrega
				AADD(aDupla,nPrcFrete)                      //36 Precio Unitario Flete
				AADD(aDupla,.F.)                            //37 el flete ya salio en el detalle

				aDetalle:=FatDet(aDupla[3],aDupla[2])                	   	//Datos detalle de factura

				// EL FLETE COMO UN RENGLON MAS DEL DETALLE (11/11/2026).
				//
				// En Protheus el flete se cobra en la CABECERA -F2_FRETE- y ahi se
				// queda: no hay ningun item de flete en el documento. Lo que cambia
				// es la IMPRESION de la factura que NO se transmite: el flete sale
				// como un renglon mas del detalle, igual que en la electronica.
				//
				// FlDetFa agrega el renglon y marca aDupla[37], que es lo que hace
				// que PieFact no lo vuelva a sumar abajo. El total no cambia.
				FlDetFa(aDetalle, aDupla)

				//Aviso("Array IVA",u_zArrToTxt(aDetalle, .T.),{'ok'},,,,,.t.)

				nCantReg := Len(aDetalle)
				nTotPags := FlCalcPags(aDetalle)

				cFilFact := aDupla[1]
				SM0->(DBSETORDER(1))
				SM0->(DbSeek(cEmpAnt+cFilFact))

				cDireccion := AllTrim(SM0->M0_ENDENT)
				cTelefono := "Telefono: "+AllTrim(SM0->M0_TEL)+If(!Empty(SM0->M0_FAX)," Fax: "+AllTrim(SM0->M0_FAX),"")

				FatImp(cTitulo,bImprimir,aDupla,aDetalle,nLinInicial,cxTitulo,cDireccion,cTelefono)    	//Imprimir Factura
				//				FatImp(cTitulo,bImprimir,aDupla,aDetalle,nLinInicial,"COPIA",cDireccion,cTelefono)	    	//Imprimir Factura
				//				FatImp(cTitulo,bImprimir,aDupla,aDetalle,nLinInicial,"COPIA B",cDireccion,cTelefono)	    	//Imprimir Factura

				UpCntFat(aDupla[3],aDupla[2],aDupla[1],'NF')
				dbSelectArea(NextArea)
				aDupla:={}
			EndIf
			dbSelectArea(NextArea)
			(NextArea)->(DbSkip())
		EndDo
		#IFDEF TOP
			dBCloseArea(NextArea)
		#ENDIF
		If (Len(cMsgFat)>0)
			cMsgFat	 :=SubStr(cMsgFat,1,Len(cMsgFat)-1)
			cMsgFat  :="Su Cuenta de Usuario No Esta Habilitado Para Imprimir Las Siguientes Facturas Ya Impresas:" +cMsgFat
			MsgInfo (cMsgFat)
		EndIf
		oPrn:Refresh()
		If bImprimir
			oPrn:Print()
		Else
			oPrn:Preview()
		End If

		oPrn:End()//Fin de la impresion
	ELSE
		MSGINFO("Codigo de Dosificacion Invalido para imprimir la Factura")
	endif

return aDupla

//Private nContador := 0
static function FatImp(cTitulo,bImprimir,aMaestro,aDetalle,nLinInicial,cTipo,cDireccion,cTelefono)
	Local _nInterLin := FL_YINIDET
	Local aInfUser   := pswret()
	Local nI         := 0
	Local nDim       := 0
	Local aDescTot   := {}
	Local nDes1      := 0
	Local nDes2      := 0
	Local nDes3      := 0
	Local nDes4      := 0
	Local nIb        := 0
	Local cDetdesc   := ""
	Local nLinItem   := 0
	Local nYIniPag   := 0
	Local nYMaxPag   := 0
	Private nCont    := 0

	Default nLinInicial := 0

	nDim       := Len(aDetalle)
	nYIniPag   := FL_YINIDET + nLinInicial
	nYMaxPag   := FL_YMAXDET + nLinInicial
	_nInterLin := nYIniPag

	CabFact(nLinInicial,aMaestro,cTipo,cDireccion,cTelefono)

	For nI := 1 To nDim
		nDes1 := nDes1 + aDetalle[nI][9]
	Next nI
	AAdd(aDescTot, nDes1)

	For nI := 1 To nDim
		cDetdesc := FlDetDesc(aDetalle[nI])
		nLinItem := MLCount(cDetdesc, FL_TAMDESC, 4, .T.)
		If nLinItem < 1
			nLinItem := 1
		EndIf

		// Valida cambio de hoja antes de imprimir el item completo (incluyendo multilinea)
		If _nInterLin > nYIniPag .And. (_nInterLin + (nLinItem * FL_YPASO)) > nYMaxPag
			PieFact(nLinInicial, aMaestro, nCont, aDescTot)
			CabFact(nLinInicial, aMaestro, cTipo, cDireccion, cTelefono)
			_nInterLin := nYIniPag
		EndIf

		oPrn:Say(_nInterLin, 110, AllTrim(aDetalle[nI][1]), oFont08)
		oPrn:Say(_nInterLin, 430, AllTrim(MemoLine(cDetdesc, FL_TAMDESC, 1, 4, .T.)), oFont08)
		oPrn:Say(_nInterLin, 1330, FmtoValor(aDetalle[nI][4], 10, 0), oFont10)
		oPrn:Say(_nInterLin, 1890, FmtoValor(xMoeda(aDetalle[nI][5], aMaestro[28], 1, , 2, , ), 14, 2), oFont10, , , , 1)
		oPrn:Say(_nInterLin, 2300, FmtoValor(xMoeda(aDetalle[nI][6], aMaestro[28], 1, , 2, , ), 14, 2), oFont10, , , , 1)
		_nInterLin += FL_YPASO

		If nLinItem > 1
			For nIb := 2 To nLinItem
				oPrn:Say(_nInterLin, 430, AllTrim(MemoLine(cDetdesc, FL_TAMDESC, nIb, 4, .T.)), oFont08)
				_nInterLin += FL_YPASO
			Next nIb
		EndIf
	Next nI

	PieFact(nLinInicial, aMaestro, nCont, aDescTot)
return

Static Function CabFact(nLin,aMaestro,cTipo,cDireccion,cTelefono)
	Local cFecVen := ""
	local nLinInicial := nLin
	Local cDesCond := ""
	local i
	Local nLinAct := 0
	
	nCont ++ // cuenta hojas Erick
	oPrn:StartPage()
	cFechaPed := If(!Empty(aMaestro[15]),DTOC(Posicione("SC5",1,xFilial("SC5")+aMaestro[15],"C5_EMISSAO")),"") //fecha pedido

	oPrn:Say( nLinInicial + 270,  290,SM0->M0_FULNAME  ,oFont09 )
	oPrn:Say( nLinInicial + 310,  210,SM0->M0_ENDENT  ,oFont09 )
	oPrn:Say( nLinInicial + 350,  130,SM0->M0_BAIRENT  ,oFont09 )
	oPrn:Say( nLinInicial + 390,  160,SM0->M0_TEL ,oFont09 )
	oPrn:Say( nLinInicial + 430,  250,SM0->M0_CIDENT  ,oFont09 )

	oPrn:Say( nLinInicial + 100, 1600,"NIT: "  ,oFont12N )
	oPrn:Say( nLinInicial + 100, 1995, AllTrim(SM0->M0_CGC) ,oFont12N ) // NIT EMPRESA
	oPrn:Say( nLinInicial + 160, 1600,"Nro: "  ,oFont12N )
	oPrn:Say( nLinInicial + 160, 1995,AllTrim(str(val(aMaestro[3]))) ,oFont12N ) //Nro Factura
	oPrn:Say( nLinInicial + 220, 1600,"AUTORIZACION: "  ,oFont12 )
	oPrn:Say( nLinInicial + 220, 1995, aMaestro[4] ,oFont12 ) //Nro Autorizacion


	oPrn:Say( nLinInicial + 310, 1900 ,cTipo,oFont11N )

	cTexto  := TexToArray(aMaestro[29], 36)
	nLinAct := nLinInicial + 330
	For i := 1 To Len(cTexto)
		nLinAct += 45
		oPrn:Say(nLinAct, 1615, AllTrim(cTexto[i]), oFont10)
	Next i

//	oPrn:Say( nLinInicial + 375, 1615,"CONSTRUCCION DE EDIFICIOS COMPLETOS"  ,oFont10 )
//	oPrn:Say( nLinInicial + 420, 1680,"O PARTE DE EDIFICIOS; OBRAS DE"  ,oFont10 )
//	oPrn:Say( nLinInicial + 465, 1810,"INGENIERIA CIVIL"  ,oFont10 )

	if nTotPags >= 2
		oPrn:Say( nLinInicial + 375, 1100,"Pag: "+ cvaltochar(nCont) + " de " + cvaltochar(nTotPags) ,oFont09 )
	endif


	//Edson 22/03/2019
	oPrn:Say( nLinInicial + 430, 950,"NOTA DE REMISION" ,oFont30N )

	oPrn:Say( nLinInicial + 670, 80,"Lugar y Fecha: " ,oFont11N )

	nfechavalidez   := 		alltrim(aMaestro[5])
	cAnho			:= 		SubStr(nfechavalidez, 1,4 )
	cMes			:= 		SubStr(nfechavalidez, 5,2 )
	cDia			:= 		SubStr(nfechavalidez, 7,2 )
	nfechavalidez	:= 		"SANTA CRUZ, "+cDia + " de " + MesExtenso(cMes) + " de " + cAnho
	nCajero  		:= 		UPPER(UsrRetName(RETCODUSR()))
	nVendedor  		:= 		""

	oPrn:Say( nLinInicial + 670, 380, nfechavalidez ,oFont11 ) //Fecha Factura

	oPrn:Say( nLinInicial + 670, 1850,"Cajero: " ,oFont11N )
	oPrn:Say( nLinInicial + 670, 2100, nCajero ,oFont11 ) //Cajero 

	nLargo := 60
	cNombre := ALLTRIM(aMaestro[6])
	nLen := LEN(ALLTRIM(cNombre))

	cNombre1 := TextoCompleto(cNombre,nLargo)

	cDesCond := GETADVFVAL("SE4","E4_DESCRI",XFILIAL("SE4")+aMaestro[8],1,"N/E")

	

	IF nLen > nLargo
		cNombre1 := AllTrim(TextoCompleto(cNombre,nLargo))

		oPrn:Say( nLinInicial + 730, 80,"Senor(es): " ,oFont11N )
		oPrn:Say( nLinInicial + 730, 380, cNombre1 ,oFont11 )
		oPrn:Say( nLinInicial + 730, 1850, "NIT: " ,oFont11N )
		oPrn:Say( nLinInicial + 730, 2000, aMaestro[7] ,oFont11 ) //NIT del Cliente
		oPrn:Say( nLinInicial + 790, 80, AllTrim(SUBSTR(cNombre, Len(cNombre1)+1, nLen)),oFont11 )
		//oPrn:Say( nLinInicial + 850, 80,"Direccion: " ,oFont11N )
		//oPrn:Say( nLinInicial + 850, 80,"                      " + alltrim(aMaestro[18]) ,oFont11 )
	ELSE
		oPrn:Say( nLinInicial + 730, 80,"Senor(es): ",oFont11N )
		oPrn:Say( nLinInicial + 730, 380, cNombre1 ,oFont11 )
		oPrn:Say( nLinInicial + 730, 1850, "NIT: " ,oFont11N )
		oPrn:Say( nLinInicial + 730, 2000, aMaestro[7] ,oFont11 ) //NIT del Cliente
		//oPrn:Say( nLinInicial + 790, 80,"Direccion: ",oFont11N )
		//oPrn:Say( nLinInicial + 790, 80,"                      " + alltrim(aMaestro[18]) ,oFont11 )
	ENDIF
		oPrn:Say( nLinInicial + 795, 80,"Cond. Pago: ",oFont11N )
		oPrn:Say( nLinInicial + 795, 380, cDesCond ,oFont11 )

		// Datos Logisticos - Fila 1 (Camion y Ruta)
		oPrn:Say( nLinInicial + 795, 1200, "Camion: ", oFont10N )
		oPrn:Say( nLinInicial + 795, 1370, aMaestro[32], oFont10 )
		oPrn:Say( nLinInicial + 795, 1820, "Ruta: ", oFont10N )
		oPrn:Say( nLinInicial + 795, 1940, aMaestro[33], oFont10 )

	//Marquinho adiciona el vendedor 
	 
	IF !EMPTY(SF2->F2_VEND1)
        nVendedor := ObtenerVendedor(alltrim(SF2->F2_VEND1))
    Endif

	oPrn:Say( nLinInicial + 850, 80,"Vendedor: " ,oFont11N )
	oPrn:Say( nLinInicial + 850, 380, nVendedor ,oFont11 ) //Vendedor 

	// Datos Logisticos - Fila 2 (Distancia y Lugar de Entrega)
	oPrn:Say( nLinInicial + 850, 1200, "Distancia: ", oFont10N )
	oPrn:Say( nLinInicial + 850, 1370, aMaestro[34], oFont10 )
	oPrn:Say( nLinInicial + 850, 1820, "Lugar Ent.: ", oFont10N )
	oPrn:Say( nLinInicial + 850, 2010, SubStr(aMaestro[35], 1, 22), oFont10 )

	



	//Titulos reporte
	oPrn:Say(nLinInicial + 945, 110, "CODIGO" ,oFont11N )
	oPrn:Say(nLinInicial + 945, 430, "DESCRIPCION DEL PRODUCTO" ,oFont11N )
	oPrn:Say(nLinInicial + 945, 1250, "CANTIDAD" ,oFont11N )
	oPrn:Say(nLinInicial + 945, 1635, "PRECIO UNITARIO" ,oFont11N )
	oPrn:Say(nLinInicial + 945, 2150, "TOTAL" ,oFont11N )

//				x                 y     x      y
	oPrn:Box( nLinInicial + 930 , 80 , nLinInicial + 930 , 2360 )  // Edson  linea superior
	oPrn:Box( nLinInicial + 1005 , 80 , nLinInicial + 1005 , 2360 )  // Edson  linea superior
	oPrn:Box( nLinInicial + 2480 , 80 , nLinInicial + 2480 , 2360 )  // Edson  linea inferior
	oPrn:Box( nLinInicial + 2600 , 80 , nLinInicial + 2600 , 2360 )  // Edson  linea inferior
	//Lineas verticales
	oPrn:Box( nLinInicial + 930 , 80 , nLinInicial + 2600 , 80 )
	oPrn:Box( nLinInicial + 930 , 390 , nLinInicial + 2480 , 390 )
	oPrn:Box( nLinInicial + 930 , 1230 , nLinInicial + 2480 , 1230 )
	oPrn:Box( nLinInicial + 930 , 1560 , nLinInicial + 2480 , 1560 )
	oPrn:Box( nLinInicial + 930 , 2010 , nLinInicial + 2600 , 2010 )
	oPrn:Box( nLinInicial + 930 , 2360 , nLinInicial + 2600 , 2360 )

	cFLogo := GetSrvProfString("Startpath","") + "logopr2.png"
	oPrn:SayBitmap(nLinInicial + 80 , 110 , cFLogo,600,200)
	// Edson 22/03/2019
	/*cFLogo := GetSrvProfString("Startpath","") + "Logo01.bmp"
	oPrn:SayBitmap(090,80, cFLogo,200,200)
	oPrn:Say(280, 80, SM0->M0_NOME ,oFont11N )
	oPrn:Say(315, 80, "Casa Matriz" ,oFont10N )*/
	
	
Return Nil


Static Function PieFact(nLinInicial,aMaestro,nCont,aDesc)
	Local nTotGralFat := aMaestro[11]
	Local nFreteFat   := aMaestro[31]
	Local nDescFat    := aMaestro[10]
	// EL FLETE EN EL DETALLE (11/11/2026). Si FlDetFa agrego el renglon, el
	// flete ya esta sumado en los items, asi que NO se resta del total para
	// sacar el subtotal: el SUBTOTAL LO INCLUYE, y Subtotal - Descuentos da
	// el Total. El total general es el mismo en los dos casos, porque sale de
	// F2_VALFAT y no de sumar lo que se imprime.
	Local lxFleDet    := Len(aMaestro) >= 37 .And. ValType(aMaestro[37]) == "L" .And. aMaestro[37]
	Local nSubTotFat  := Round(nTotGralFat - IIf(lxFleDet, 0, nFreteFat) + nDescFat, 2)
	Local nxFreCua    := 0.0
	Local nMoedaFat   := aMaestro[28]
	Local nSubTotBs   := 0.0
	Local nFreteBs    := 0.0
	Local nDescBs     := 0.0
	Local nTotalBs    := 0.0
	Local cTxtSon     := ""
	Local nTCInf      := 0.0

	// Conversion a Bolivianos (Moneda 1)
	nSubTotBs := Round(xMoeda(nSubTotFat, nMoedaFat, 1, , 2, , ), 2)
	nFreteBs  := Round(xMoeda(nFreteFat,  nMoedaFat, 1, , 2, , ), 2)
	nDescBs   := Round(xMoeda(nDescFat,   nMoedaFat, 1, , 2, , ), 2)
	nTotalBs  := Round(xMoeda(nTotGralFat, nMoedaFat, 1, , 2, , ), 2)

	// EL FLETE PARA CUADRAR NO ES EL FLETE PARA MOSTRAR.
	//
	// Si el flete salio como renglon del detalle, ya esta DENTRO del subtotal,
	// asi que para cuadrar no se vuelve a sumar: vale cero. Pero nFreteBs se
	// deja intacto, porque la linea "Flete :" del pie se imprime igual y ahi
	// el numero es informativo -dice cuanto del subtotal es flete-.
	nxFreCua := IIf(lxFleDet, 0, nFreteBs)

	// Ajuste de cuadre por redondeo de centavos en conversion
	If Abs((nSubTotBs + nxFreCua - nDescBs) - nTotalBs) > 0.001 .And. Abs((nSubTotBs + nxFreCua - nDescBs) - nTotalBs) < 0.05
		nSubTotBs := nTotalBs - nxFreCua + nDescBs
	EndIf

	cTxtSon := "Son: " + Extenso(nTotalBs, .F., 1) + " BOLIVIANOS"

	// Monto en letras
	oPrn:Say( nLinInicial + 2510, 100, cTxtSon, oFont11 )

	// Subtotal de productos en Bolivianos
	oPrn:Say( nLinInicial + 2260, 1610, "Subtotal :", oFont12N )
	oPrn:Say( nLinInicial + 2260, 2300, FmtoValor(nSubTotBs, 14, 2), oFont12N, , , , 1 )

	// Flete Total en Bolivianos. SE IMPRIME SIEMPRE, a proposito: es donde se
	// mira el flete, y el campo de la cabecera del documento no se ve en el
	// papel. Cuando el flete salio como renglon del detalle este numero es
	// informativo: ya esta dentro del Subtotal y NO se le suma al total.
	oPrn:Say( nLinInicial + 2330, 1610, "Flete :", oFont12N )
	oPrn:Say( nLinInicial + 2330, 2300, FmtoValor(nFreteBs, 14, 2), oFont12N, , , , 1 )

	// Descuentos en Bolivianos
	oPrn:Say( nLinInicial + 2400, 1610, "Descuentos :", oFont12N )
	oPrn:Say( nLinInicial + 2400, 2300, FmtoValor(nDescBs, 14, 2), oFont12N, , , , 1 )

	// Total General de la Factura / Nota (en Bolivianos)
	oPrn:Say( nLinInicial + 2510, 2300, FmtoValor(nTotalBs, 14, 2), oFont12N, , , , 1 )

	oPrn:Say(nLinInicial + 3050, 085 , "''ESTA FACTURA CONTRIBUYE AL DESARROLLO DEL PAIS, EL USO ILICITO DE ESTA SERA SANCIONADA DE ACUERDO A LEY''" ,oFont10N )
	oPrn:Say(nLinInicial + 3100, 085, alltrim(U_GetExFis(aMaestro[2],aMaestro[1])) ,oFont10N )

	oPrn:Say(nLinInicial + 2650, 100, "CODIGO DE CONTROL:  "+aMaestro[12] ,oFont12 )
	oPrn:Say(nLinInicial + 2700, 100, "FECHA LIMITE DE EMISION:  "+DTOC(STOD(aMaestro[13])) ,oFont12 )
	oPrn:Say(nLinInicial + 2750, 100, "CODIGO DE CLIENTE:  " + aMaestro[30] ,oFont12 )

	// Si la factura original fue en Dolares (Moneda 2), mostrar referencia informativa
	If nMoedaFat == 2
		If nTotGralFat > 0
			nTCInf := Round(nTotalBs / nTotGralFat, 2)
		EndIf
		oPrn:Say(nLinInicial + 2800, 100, "TOTAL EN $us: " + FmtoValor(nTotGralFat, 14, 2) + "  (Flete $us: " + FmtoValor(nFreteFat, 10, 2) + " | TC: " + FmtoValor(nTCInf, 6, 2) + ")", oFont11N)
	EndIf

	oPrn:EndPage()
Return Nil

static function FatDet (cDoc,cSerie) // Datos detalle de factura
	Local 	aDupla		:= {}
	Local 	aDatos		:= {}
	Local 	cProducto	:= ""
	Local	cNombre		:= ""
	Local	cLote		:= ""
	Local	nPrecio		:= 0
	Local	nCant		:= 0
	Local	nTotal		:= 0
	Local 	NextArea	:= GetNextAlias()

	Local   cSql		:= "SELECT B1_COD,"

	cSql				:= cSql+ " MIN(D2_ITEM) D2_ITEM,"
	cSql				:= cSql+ "   CONVERT(varchar(500),ISNULL (                                                                                 "
	cSql				:= cSql+ "   CASE                                                                                     "
	cSql				:= cSql+ "      WHEN                                                                                  "
	cSql				:= cSql+ "         MAX(LEN(RTRIM(LTRIM(ISNULL(CONVERT(VARCHAR(2047), CONVERT(VARBINARY(2047), C6_UDESCLA)), ''))))) > 1  "
	cSql				:= cSql+ "      THEN                                                                                  "
	cSql				:= cSql+ "         max(C6_UDESCLA)                                                                          "
	cSql				:= cSql+ "      WHEN                                                                                  "
	cSql				:= cSql+ "         max(LEN(C6_DESCRI)) > 0 																"
	cSql				:= cSql+ "	  THEN                                                                                    "
	cSql				:= cSql+ "         max(C6_DESCRI)                                                                         "
	cSql				:= cSql+ "     ELSE                                                                                  "
	cSql				:= cSql+ "      	 B1_DESC                                                                          "
	cSql				:= cSql+ "   END                                                                                      "
	cSql				:= cSql+ "	, B1_DESC)) B1_DESC,                                                                       "
	cSql				:= cSql+"D2_LOTECTL,D2_DTVALID,SUM(D2_QUANT) D2_QUANT,(ROUND(SUM(D2_TOTAL),2) / SUM(D2_QUANT))  D2_PRUNIT,(ROUND(SUM(D2_TOTAL),2) / SUM(D2_QUANT)) * SUM(D2_QUANT) D2_TOTAL, D2_PEDIDO , D2_DOC ,D2_FILIAL,C6_UPLACA,C6_UCLVL, C6_UNOMCLV "
	// cSql				:= cSql+"D2_LOTECTL,D2_DTVALID,D2_QUANT,CASE WHEN D2_PRUNIT!=0 THEN D2_PRUNIT ELSE D2_PRCVEN END D2_PRUNIT,CASE WHEN D2_PRUNIT!=0 THEN D2_QUANT*D2_PRUNIT ELSE D2_QUANT*D2_PRCVEN END D2_TOTAL, D2_PEDIDO, D2_ITEMPV , D2_DOC ,D2_FILIAL,C6_UPLACA,C6_UCLVL, C6_UNOMCLV "
	cSql				:= cSql+"FROM " + RetSqlName("SD2") +" SD2 JOIN	" + RetSqlName("SB1") +" SB1 ON (D2_DOC='"+cDoc+"' AND D2_SERIE='"+cSerie+"' AND  D2_COD=B1_COD AND D2_ESPECIE='NF' AND SD2.D_E_L_E_T_=' ' AND SB1.D_E_L_E_T_=' ' ) "
	cSql				:= cSql+"LEFT JOIN "+ RetSqlName("SC6") +" SC6 ON (C6_FILIAL = D2_FILIAL AND D2_PEDIDO = C6_NUM AND D2_ITEMPV = C6_ITEM) AND SC6.D_E_L_E_T_=' ' "
	cSql				:= cSql+" WHERE D2_COD = 'SERVIC101000431' "
	cSql				:= cSql+"GROUP BY B1_COD,B1_DESC,D2_PEDIDO , D2_DOC ,D2_FILIAL,C6_UPLACA,C6_UCLVL, C6_UNOMCLV,D2_LOTECTL,D2_DTVALID"

	cSql				:= cSql+ " UNION ALL "
	cSql				:= cSql+ "SELECT B1_COD,"
	cSql				:= cSql+ " D2_ITEM,"
	cSql				:= cSql+ "   CONVERT(varchar(120),ISNULL (                                                                                 "
	cSql				:= cSql+ "   CASE                                                                                     "
	cSql				:= cSql+ "      WHEN                                                                                  "
	cSql				:= cSql+ "         LEN(RTRIM(LTRIM(ISNULL(CONVERT(VARCHAR(2047), CONVERT(VARBINARY(2047), C6_UDESCLA)), '')))) > 1  "
	cSql				:= cSql+ "      THEN                                                                                  "
	cSql				:= cSql+ "         C6_UDESCLA                                                                          "
	cSql				:= cSql+ "      WHEN                                                                                  "
	cSql				:= cSql+ "         LEN(C6_DESCRI) > 0 																"
	cSql				:= cSql+ "	  THEN                                                                                    "
	cSql				:= cSql+ "         C6_DESCRI                                                                         "
	cSql				:= cSql+ "     ELSE                                                                                  "
	cSql				:= cSql+ "      	 B1_DESC                                                                          "
	cSql				:= cSql+ "   END                                                                                      "
	cSql				:= cSql+ "	, B1_DESC)) B1_DESC,                                                                       "
	cSql				:= cSql+"D2_LOTECTL,D2_DTVALID,D2_QUANT,(ROUND(D2_TOTAL,2) / D2_QUANT)  D2_PRUNIT,(ROUND(D2_TOTAL,2) / D2_QUANT) * D2_QUANT D2_TOTAL, D2_PEDIDO , D2_DOC ,D2_FILIAL,C6_UPLACA,C6_UCLVL, C6_UNOMCLV "
	// cSql				:= cSql+"D2_LOTECTL,D2_DTVALID,D2_QUANT,CASE WHEN D2_PRUNIT!=0 THEN D2_PRUNIT ELSE D2_PRCVEN END D2_PRUNIT,CASE WHEN D2_PRUNIT!=0 THEN D2_QUANT*D2_PRUNIT ELSE D2_QUANT*D2_PRCVEN END D2_TOTAL, D2_PEDIDO, D2_ITEMPV , D2_DOC ,D2_FILIAL,C6_UPLACA,C6_UCLVL, C6_UNOMCLV "
	cSql				:= cSql+"FROM " + RetSqlName("SD2") +" SD2 JOIN	" + RetSqlName("SB1") +" SB1 ON (D2_DOC='"+cDoc+"' AND D2_SERIE='"+cSerie+"' AND  D2_COD=B1_COD AND D2_ESPECIE='NF' AND SD2.D_E_L_E_T_=' ' AND SB1.D_E_L_E_T_=' ' ) "
	cSql				:= cSql+"LEFT JOIN "+ RetSqlName("SC6") +" SC6 ON (C6_FILIAL = D2_FILIAL AND D2_PEDIDO = C6_NUM AND D2_ITEMPV = C6_ITEM) AND SC6.D_E_L_E_T_=' ' "
	cSql				:= cSql+"WHERE D2_COD <> 'SERVIC101000431'"
	cSql				:= cSql+"ORDER BY D2_ITEM"
    
	// Aviso("",cSql,{'ok'},,,,,.t.)

	dbUseArea(.T.,"TOPCONN",TcGenQry(,,cSql),NextArea,.T.,.F.)
	dbSelectArea(NextArea)
	dbGoTop()
	
	//Descuentos para 
	//getDescont(cNota,cFilla,cPed)
	cPedc5 := ""
	aDescon := {}
	
	While !Eof()
		if cPedc5 <> D2_PEDIDO   ////TIENE PEDIDO LA LINEA
			aDescon := getDescont(D2_DOC,D2_FILIAL,D2_PEDIDO) ///TRAE DESCUENTO DEL PEDIDO
		endif
		cPedc5 := D2_PEDIDO
		
		cProducto	:=B1_COD
		cNombre		:=B1_DESC
		If Len(AllTrim(D2_DTVALID+D2_DTVALID))>0
			cLote       :="L:"+AllTrim(D2_LOTECTL)+" V:"+ALLTRIM(STRZERO(MONTH(STOD(D2_DTVALID)),2))+ALLTRIM("/")+ALLTRIM(STRZERO(Year(STOD(D2_DTVALID)),4))
		Else
			cLote       := ""
		EndIf
		cPedido		:= D2_PEDIDO
		nCant		:= D2_QUANT
		nPrecio		:= D2_PRUNIT
		nTotal		:= Round(nCant*nPrecio,2)
		nPlaca      := C6_UPLACA
		nUclvl      := C6_UNOMCLV
				
//		aPerc := getDescPerc(nCant,aDescon,nPrecio) //Descuentos		
		
		aDupla:={}
		AADD(aDupla,cProducto)  //1
		AADD(aDupla,cNombre)    //2
		AADD(aDupla,cLote)      //3
		AADD(aDupla,nCant)      //4
		AADD(aDupla,nPrecio)    //5
		AADD(aDupla,nTotal)     //6		
		AADD(aDupla,nPlaca)     //7
		AADD(aDupla,nUclvl)     //8
		AADD(aDupla,aDescon[1]) //9 desc 1 usados de cliente
//		AADD(aDupla,aPerc[2])     //8 desc 2
//		AADD(aDupla,aPerc[3])     //9 desc 3
//		AADD(aDupla,aPerc[4])     //10 desc 4 usados otros
		
		AADD(aDatos,aDupla)
		DbSkip()
	end do
	#IFDEF TOP
	dBCloseArea(NextArea)
	#ENDIF
return  aDatos


//-----------------------------------------------------------------------------
// FlDetFa - Agrega el flete como un renglon mas del detalle de la factura.
//
// EL FLETE NO ES UN ITEM DEL DOCUMENTO. En Protheus se cobra en la cabecera
// -C5_FRETE en el pedido, F2_FRETE en la factura- y de ahi lo toma el estandar
// para el titulo, el libro fiscal, el asiento, la impresion y la cancelacion.
// Lo unico que cambia aca es lo que VE EL CLIENTE: el flete sale como un
// renglon del detalle, con su producto y su importe, ademas de la linea
// "Flete :" del pie, que se sigue imprimiendo de referencia.
//
// Es lo mismo que hace FLJSON.prw con la factura electronica. Este fuente es
// el de la factura que NO se transmite.
//
// Si agrega el renglon marca aMaestro[37], y eso es lo que hace que PieFact
// meta el flete dentro del Subtotal en vez de sumarlo aparte -el Total no
// cambia en ningun caso-. Si NO lo agrega -no hay flete, el parametro
// esta vacio, o el producto no existe- el 37 queda en .F. y la factura se
// imprime exactamente como antes, con el flete en el pie. O sea que lo peor
// que puede pasar es que no cambie nada.
//
//@param aDetalle  el arreglo del detalle. Se le agrega una fila
//@param aMaestro  la cabecera. Se lee el 31 -el flete- y se marca el 37
//@return .T. si agrego el renglon
//-----------------------------------------------------------------------------
Static Function FlDetFa(aDetalle, aMaestro)

	Local axFila  := {}
	Local cxProd  := ""
	Local cxDescr := ""
	Local nxFlete := 0

	If ValType(aDetalle) != "A" .Or. ValType(aMaestro) != "A"
		Return .F.
	EndIf

	If Len(aMaestro) < 36
		Return .F.
	EndIf

	nxFlete := aMaestro[31]

	If ValType(nxFlete) != "N" .Or. nxFlete <= 0
		Return .F.
	EndIf

	// El mismo parametro que usa el resto del desarrollo del flete.
	cxProd := AllTrim(SuperGetMV("MV_XFLEPRD", .F., ""))

	If Empty(cxProd)
		Return .F.
	EndIf

	// LA DESCRIPCION QUE SALE IMPRESA ES LA DEL PRODUCTO. Es lo que el cliente
	// lee en su factura, asi que el producto de MV_XFLEPRD tiene que llamarse
	// como corresponde: hoy SERV037 se llama "AUSPICIO CONFINARTE 2026", y eso
	// se arregla en el PRODUCTO, no aca. Igual que en FLJSON.prw.
	cxDescr := AllTrim(Posicione("SB1", 1, xFilial("SB1") + cxProd, "B1_DESC"))

	// Sin producto no se agrega nada: la factura sale como siempre, con el
	// flete en el pie.
	If Empty(cxDescr)
		Return .F.
	EndIf

	// Las nueve columnas que arma FatDet, en el mismo orden. El precio y el
	// total van en la MONEDA DEL DOCUMENTO, igual que los otros renglones:
	// FatImp los convierte a bolivianos al imprimir.
	AAdd(axFila, cxProd)    //1 codigo
	AAdd(axFila, cxDescr)   //2 descripcion
	AAdd(axFila, "")        //3 lote
	AAdd(axFila, 1)         //4 cantidad
	AAdd(axFila, nxFlete)   //5 precio unitario
	AAdd(axFila, nxFlete)   //6 total
	AAdd(axFila, "")        //7 placa
	AAdd(axFila, "")        //8 clavel
	AAdd(axFila, 0)         //9 descuento

	AAdd(aDetalle, axFila)

	If Len(aMaestro) >= 37
		aMaestro[37] := .T.
	Else
		AAdd(aMaestro, .T.)
	EndIf

Return .T.


//-----------------------------------------------------------------------------
// FlDetDesc - Monta la descripcion impresa del renglon (producto + clvl + placa).
//
// Centraliza el armado para que FlCalcPags y FatImp calculen exactamente la
// misma cantidad de lineas por item al paginar.
//-----------------------------------------------------------------------------
Static Function FlDetDesc(aItem)
	Local cDetdesc := ""

	If ValType(aItem) != "A" .Or. Len(aItem) < 8
		Return ""
	EndIf

	cDetdesc := AllTrim(aItem[2])
	If !Empty(aItem[8])
		cDetdesc += " - " + AllTrim(SubStr(aItem[8], 1, 5))
	EndIf
	If !Empty(aItem[7])
		cDetdesc += " - " + AllTrim(aItem[7])
	EndIf

Return cDetdesc


//-----------------------------------------------------------------------------
// FlCalcPags - Calcula el total de paginas reales de la factura segun la
// coordenada vertical disponible (FL_YINIDET..FL_YMAXDET) y saltos multilinea.
//-----------------------------------------------------------------------------
Static Function FlCalcPags(aDetalle)
	Local nPags    := 1
	Local nCurLin  := FL_YINIDET
	Local nI       := 0
	Local nDim     := 0
	Local cDetdesc := ""
	Local nLinItem := 0

	If ValType(aDetalle) != "A"
		Return 1
	EndIf

	nDim := Len(aDetalle)
	For nI := 1 To nDim
		cDetdesc := FlDetDesc(aDetalle[nI])
		nLinItem := MLCount(cDetdesc, FL_TAMDESC, 4, .T.)
		If nLinItem < 1
			nLinItem := 1
		EndIf

		If nCurLin > FL_YINIDET .And. (nCurLin + (nLinItem * FL_YPASO)) > FL_YMAXDET
			nPags++
			nCurLin := FL_YINIDET
		EndIf

		nCurLin += (nLinItem * FL_YPASO)
	Next nI

Return nPags


Static Function UpCntFat(cNroFat,cSerie,cFilVta,cEspecie)
	Local bSw	:= .F.
	Local cSql	:= ""
	Local nSql	:= 0
	cSql	:=cSql+ "Update " + RetSqlName("SF2") +" Set "
	cSql	:=cSql+ "Where "
	cSql	:=cSql + "F2_DOC		= '"+cNroFat+"'  And "
	cSql	:=cSql + "F2_SERIE	= '"+cSerie+"' 	 And "
	cSql	:=cSql + "F2_FILIAL	= '"+cFilVta+"'	 And "
	cSql	:=cSql + "F2_ESPECIE	= '"+cEspecie+"' And "
	cSql	:=cSql + RetSqlName("SF2") +".D_E_L_E_T_ = ' ' "
	If ( nSql >=0)
		bSw:=.T.
	EndIf
Return bSw

Static Function  VldImpFat ()
	Local bSw 		:= .F.
	Local aDtsUsr	:=  &(GETMV("MV_UIMPFAC"))
	Local cUsrLocal	:= Alltrim(__CUSERID)
	Local nI		:= 0
	Local nDim		:= Len(aDtsUsr)
	For nI := 1 To  nDim
		If (aDtsUsr[nI] == cUsrLocal)
			bSw := .T.
		EndIf
	Next nI
Return bSw

Static Function FechVcto(cFil,cNroDoc,cPrefijo,cCliente,cLoja)
	Local cFechVcto := ""
	Local 	NextArea	:= GetNextAlias()

	Local cSql	:= "SELECT TOP 1 E1_VENCREA "
	cSql		:= cSql+" FROM " + RetSqlName("SE1") +" SE1 "
	cSql		:= cSql+" WHERE E1_FILIAL='"+cFil+"' AND E1_NUM='"+cNroDoc+"' AND E1_PREFIXO='"+cPrefijo+"' AND E1_CLIENTE='"+cCliente+"' AND E1_LOJA='"+cLoja+"' AND E1_SALDO <> 0 AND SE1.D_E_L_E_T_=' ' "
	cSql		:= cSql+" ORDER BY E1_PARCELA"

	dbUseArea(.T.,"TOPCONN",TcGenQry(,,cSql),NextArea,.T.,.F.)
	dbSelectArea(NextArea)
	dbGoTop()
	cFechVcto	:= E1_VENCREA

Return cFechVcto

Static Function TexToArray(cTexto,nTamLine)
	Local aTexto	:= {}
	Local aText2	:= {}
	Local cToken	:= " "
	Local nX
	Local nTam		:= 0
	Local cAux		:= ""

	aTexto := STRTOKARR ( cTexto , cToken )

	For nX := 1 To Len(aTexto)
		nTam := Len(cAux) + Len(aTexto[nX])
		If nTam <= nTamLine
			cAux += aTexto[nX] + IIF((nTam+1) <= nTamLine, cToken,"")
		Else
			AADD(aText2,cAux)
			cAux := aTexto[nX] + cToken
		Endif
	Next nX

	If !Empty(cAux)
		AADD(aText2,cAux)
	Endif

Return(aText2)

Static Function FmtoValor(cVal,nLen,nDec)
	Local cNewVal := ""
	If nDec == 2
		cNewVal := AllTrim(TRANSFORM(cVal,"@E 9,999,999,999.99"))
	Else
		cNewVal := AllTrim(TRANSFORM(cVal,"@E 999,999,999,999"))
	EndIf

	cNewVal := PADL(cNewVal,nLen,CHR(32))

Return cNewVal

static Function getDescont(cNota,cFilla,cPed) //una linea debería ser
	Local aArea	:= GetArea()
	Local cQuery	:= ""
	Local acNped := {}

	//Montando a Consulta... Tentem evitar o SELECT * pois isso pode travar o TOPCONN
	cQuery := " SELECT "
	cQuery += "   C5_DESC1, C5_DESC2, C5_DESC3, C5_DESC4,C5_DESPESA, "
	cQuery += "   (SELECT (SUM(C6_VALDESC) / (SUM(C6_VALOR) + SUM(C6_VALDESC))) * 100.00 C5_DESCONT FROM " + RetSQLName("SC6") + " WHERE C6_NUM = '"+ cPed +"') C5_DESCONT"
	cQuery += " FROM "
	cQuery += "   " + RetSQLName("SC5") + " SC5 "
	cQuery += " WHERE "
	//cQuery += " C5_NOTA = '"+cNota+"' AND SC5.D_E_L_E_T_ = ' ' "  // edson
	cQuery += " SC5.D_E_L_E_T_ = ' ' "  // edson
	cQuery += " and C5_FILIAL = '"+cFilla+"' AND C5_NUM = '"+ cPed +"'"
	
//	Aviso("",cQuery,{'ok'},,,,,.t.)
	
	cQuery := ChangeQuery(cQuery)

	//Executando consulta
	TCQuery cQuery New Alias "qrr_SC5"

	//Percorrendo os registros
	if ! qrr_SC5->(EoF())
		While ! qrr_SC5->(EoF())
			
			AADD(acNped,qrr_SC5->C5_DESC1)

			qrr_SC5->(DbSkip())
		EndDo
	else
		AADD(acNped,0)
	endif


	qrr_SC5->(DbCloseArea())
	RestArea(aArea)

Return acNped
//nQuan cantidad aPerDes - Array de descuentos hay 4 -  nPrunit precio unitario eet
static function getDescPerc(nQuan,aPerDes,nPrunit)
	Local aDesc := {}
	Local nPrUnitari := nPrunit
	Local nTmpDesc := 0 //Descuento al precio unitario 23 - 10% = 2,3
	Local nPrUnAct := 0 //Descuento al precio unitario 23 - 10 = 20,7
	// Nahim Temporal
	
	nDestos := len(aPerDes)
//	alert(nDestos) 
	
	While nDestos > 0
		if aPerDes[nDestos] > 0
//			alert(nPrUnitari) //23
			//alert(aPerDes[i]) //5
			nPrUnAct := nPrUnitari * (aPerDes[nDestos]/100) // 1,15
			//alert(nPrUnAct)
			nTmpDesc := nPrUnitari - nPrUnAct // 21,85
			//alert(nTmpDesc) 
			//actualiz 23 a 20,7
			nPrUnitari := nTmpDesc
			nDescont := nPrUnAct*nQuan // nahim quitando redondeo
			if lDespesUsada
				nDescont += nDespesa
				lDespesUsada := .F.
			endif
//			nDescont := noround(nPrUnAct*nQuan,1) Nahim quitando redondeo
			
			aadd(aDesc,nDescont)
		else
			aadd(aDesc,0)
		endif
		nDestos-- 
	enddo
	
	if(nDestos == 0)// en caso que el cliente no cuente con ningun descuento . edson 21/05/2019
		aadd(aDesc,0)
		aadd(aDesc,0)
		aadd(aDesc,0)
		aadd(aDesc,0)
	end if
	
//	for i:=1 to len(aPerDes)
//		if aPerDes[i] > 0
////			alert(nPrUnitari) //23
//			//alert(aPerDes[i]) //5
//			nPrUnAct := nPrUnitari * (aPerDes[i]/100) // 1,15
//			//alert(nPrUnAct)
//			nTmpDesc := nPrUnitari - nPrUnAct // 21,85
//			//alert(nTmpDesc) 
//			//actualiz 23 a 20,7
//			nPrUnitari := nTmpDesc
//			nDescont := nPrUnAct*nQuan // nahim quitando redondeo
//			if lDespesUsada 
//				nDescont += nDespesa
//				lDespesUsada := .F.
//			endif
////			nDescont := noround(nPrUnAct*nQuan,1) Nahim quitando redondeo
//			
//			aadd(aDesc,nDescont)
//		else
//			aadd(aDesc,0)
//		endif
//	next i

return aDesc

Static Function TextoCompleto(cTexto,nTamLine)
	Local aTexto	:= {}
	Local cToken	:= " "
	Local nX
	Local cTextoNvo := ""

	aTexto := STRTOKARR ( cTexto , cToken )

	For nX := 1 To Len(aTexto)
		If Len(AllTrim(cTextoNvo+cToken+aTexto[nX])) <= nTamLine
			cTextoNvo := AllTrim(cTextoNvo) + cToken + aTexto[nX]
		Else
			nX := Len(aTexto)
		Endif
	Next nX

Return(cTextoNvo)


static Function ObtenerVendedor(cVendedor)

Local aArea := GetArea()
Local cRet := ""
Local cQuery2 := ""

    cQuery2 := "SELECT A3_NOME AS vendedor FROM SA3010 s WHERE s.A3_COD =  '" + cVendedor  +"'  AND D_E_L_E_T_ = '' " 
	
	TcQuery cQuery2 New Alias "QRY2"

	if !empty(QRY2->vendedor)
		cRet := alltrim(QRY2->vendedor) 
	EndIf
	
	QRY2->(dbCloseArea())

restArea(aArea)    

return cRet


// -----------------------------------------------------------------------------
// Descripcion de datos logisticos (OBS-08)
// -----------------------------------------------------------------------------
Static Function fDescLogis(cAlias, cCod)
	Local aArea := GetArea()
	Local cDesc := ""
	cCod := AllTrim(cCod)
	If Empty(cCod)
		RestArea(aArea)
		Return ""
	EndIf

	If ChkFile(cAlias)
		cDesc := AllTrim(Posicione(cAlias, 1, xFilial(cAlias) + cCod, cAlias + "_DESC"))
		If Empty(cDesc) .And. Len(cCod) < 6
			cDesc := AllTrim(Posicione(cAlias, 1, xFilial(cAlias) + PadL(cCod, 6, "0"), cAlias + "_DESC"))
		EndIf
	EndIf

	If Empty(cDesc)
		Do Case
			Case cAlias == "ZAD"
				Do Case
					Case cCod $ "01|000001"; cDesc := "25 TON"
					Case cCod $ "02|000002"; cDesc := "10 TON"
					Case cCod $ "03|000003"; cDesc := "8 TON"
					Case cCod $ "04|000004"; cDesc := "5 TON"
				EndCase
			Case cAlias == "ZAE"
				Do Case
					Case cCod $ "01|000001"; cDesc := "PADRAO"
					Case cCod $ "02|000002"; cDesc := "BENI"
					Case cCod $ "03|000003"; cDesc := "SAN IGNACIO"
					Case cCod $ "04|000004"; cDesc := "PUERTO QUIJARRO"
					Case cCod $ "05|000005"; cDesc := "CAMIRI"
					Case cCod $ "06|000006"; cDesc := "CBB"
				EndCase
			Case cAlias == "ZAF"
				Do Case
					Case cCod $ "01|000001"; cDesc := "0-100 KM"
					Case cCod $ "02|000002"; cDesc := "101-200 KM"
					Case cCod $ "03|000003"; cDesc := "201-300 KM"
					Case cCod $ "04|000004"; cDesc := "301-400 KM"
					Case cCod $ "05|000005"; cDesc := "401-500 KM"
					Case cCod $ "06|000006"; cDesc := "501-600 KM"
					Case cCod $ "07|000007"; cDesc := "+600 KM"
				EndCase
		EndCase
	EndIf
	RestArea(aArea)
Return cDesc
