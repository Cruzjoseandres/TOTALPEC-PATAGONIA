#INCLUDE "TOTVS.CH"
#INCLUDE "TOPCONN.CH"

/*
ÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜÜ
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ»±±
±±ºPrograma  M486SJSON  ºAutor  ³Omar Delgadillo ºFecha ³  14/01/2022     º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºDesc.     ³Punto de Entrada para personalizar datos de la factura de   º±±
±±º          ³venta en la facturación en línea.                           º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ Mercantil Leon                                             º±±
±±ÈÍÍÍÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¼±±
±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/

User Function M486SJSON()
    Local cJson     := PARAMIXB[1]  
    Local oJson     := JsonObject():new()
    Local ret       := oJson:fromJson(cJson)
    LOCAL nPos      := 0
    LOCAL cVendedor := ""
    Local cCajero   := ""
    Local cAlmEnt   := ""
    Local cTipo     := ""
    Local cUsuario  := UPPER(UsrRetName(RETCODUSR()))

    // ------------------------------------------------------------------
    // DIAGNOSTICO TEMPORAL (12/11/2026). Una linea por factura en
    // \system\PRFL_LOG.txt que dice DOS cosas de una sola vez:
    //
    // Dice que esta corriendo ESTE fuente, el de TOTALPEC PASAR. Hay otras
    // dos copias que declaran el mismo U_M486SJSON y que NO tienen nada de
    // esto: la de TOTALPEC RESULTAR y el respaldo _antes_flete. Si esta
    // linea no aparece en el log, el RPO tiene una de esas dos.
    //
    // SACAR cuando el renglon de flete ya salga bien.
    // ------------------------------------------------------------------
    FlJAvi("M486SJSON de PASAR ACTIVO. Factura " + AllTrim(SF2->F2_DOC) + ;
           "/" + AllTrim(SF2->F2_SERIE) + ".")

    If ValType(ret) == "U"
        Conout("JsonObject creado con éxito.")
    Else
        Conout("Falla al crear el JsonObject. Error " + ret)
    Endif

   	If FwIsAdmin() // si está en el grupo de administradores
		aviso("JSON STD",cJson,{'Ok'},,,,,.t.)
	endif 
 
    // *********************************
    //  Modificar Contenido de la Factura
    // *********************************

    IF (TRIM(SF2->F2_XTIPDOC)   <> '', oJson['documentTypeCode']    := TRIM(SF2->F2_XTIPDOC),)
    IF (TRIM(SF2->F2_UNITCLI)   <> '', oJson['documentNumber']      := TRIM(SF2->F2_UNITCLI),)
    IF (TRIM(SF2->F2_XCLDOCI)   <> '', oJson['documentComplement']  := TRIM(SF2->F2_XCLDOCI),)
    IF (TRIM(SF2->F2_UNOME)     <> '', oJson['name']                := EncodeUtf8(ALLTRIM(SF2->F2_UNOME)),)
    IF (TRIM(SF2->F2_XEMAIL)    <> '', oJson['emailNotification']   := EncodeUtf8(ALLTRIM(SF2->F2_XEMAIL)),)//TRIM(SF2->F2_XEMAIL),)
    IF (TRIM(SFP->FP_UACTIVI)    <> '', oJson['branchId']   := TRIM(SFP->FP_UACTIVI),)
    //Obtener detalle de los items de la factura
    oDetalle := oJson['details']
    
    // recorrer oDetalle
    /*if oDetalle <> NIL
        FOR nPos := 1 TO LEN(oDetalle)
            cNewDesc := TRIM(POSICIONE("SB1", 1, xFilial("SB1") + oDetalle[nPos, 'productCode'], "B1_ESPECIF"))
            cNewDesc += ' '
            cNewDesc += TRIM(POSICIONE("SB1", 1, xFilial("SB1") + oDetalle[nPos, 'productCode'], "B1_UESPEC2"))
            oDetalle[nPos, 'concept'] := cNewDesc
        NEXT 
    endif*/
    
    /*
    Marco Melgar 30/07/25: Agregar datos extras a la factura
    Tipo de venta : Contado o crédito
    Vendedor
    Almacén de entrega
    Cajero
    */

    IF !EMPTY(SF2->F2_VEND1)
        cVendedor := ObtenerVendedor(alltrim(SF2->F2_VEND1))
    Endif

    IF !EMPTY(SF2->F2_COND)
        cTipo := alltrim(SF2->F2_COND)
        IF cTipo == "000"
            cTipo := "Contado"
         else
            cTipo := "Credito"
        endif
    Endif
    
    IF !EMPTY(cUsuario)
        cCajero := alltrim(cUsuario)
    Endif
    
    cPedCorre := GetAdvFVal("SD2", "D2_PEDIDO", xFilial("SD2") + SF2->F2_DOC + SF2->F2_SERIE + SF2->F2_CLIENTE + SF2->F2_LOJA ,3, "")
     
    IF !empty(cPedCorre)
        cAlmEnt :=  ObtenerAlmacen(alltrim(cPedCorre))
    EndIf
  
    cNota   := "Tipo de Venta: " +  cTipo +  " | " + "Vendedor: " +  cVendedor + " | " + "Alm Entrega: " + cAlmEnt + " | " + "Cajero: " + cCajero
   
    oJson['extraMesssage'] := EncodeUtf8(cNota)
    
    // EL FLETE POR PESO COMO UN RENGLON MAS DEL DETALLE (11/11/2026).
    // El flete se cobra en la cabecera -F2_FRETE- y ahi se queda: no se
    // agrega ningun item al documento de Protheus. Lo unico que falta es
    // que la factura electronica lo muestre como un renglon, y eso es
    // justo lo que hace este punto de entrada.
    //
    // Toda la logica esta en FLJSON.prw. Aca va SOLO la llamada: este
    // punto de entrada lo comparten otras personalizaciones y conviene
    // que no sea de nadie en particular.
    // El flete por peso, como un renglon mas del detalle. La logica esta
    // mas abajo, en este mismo fuente: desde el 12/11/2026 no hay un
    // FLJSON.prw aparte. Un solo archivo, un solo compilado.
    FlJson(oJson)

    cJson := oJson:toJson()

    If FwIsAdmin() // si está en el grupo de administradores
		aviso("JSON OUT",cJson,{'Ok'},,,,,.t.)
	endif
Return cJson

static function ObtenerAlmacen(cxDoc)
Local aArea := GetArea()
Local cRet := ""
Local cQuery := ""

    cQuery := "SELECT C5_XDEPDES AS deposito FROM SC5010 WHERE C5_NUM = '"+ cxDoc +"'   AND D_E_L_E_T_ = '' " 

	TcQuery cQuery New Alias "QRY1"

	if !empty(QRY1->deposito)
		cRet := alltrim(QRY1->deposito) 
	EndIf
	
	QRY1->(dbCloseArea())

restArea(aArea)    

return cRet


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

//-----------------------------------------------------------------------------
// FlJAvi - Escribe una linea en \system\PRFL_LOG.txt.
//
// Es una copia chica del FlJLog de FLJSON.prw, y esta duplicada A PROPOSITO:
// tiene que poder escribir AUNQUE FLJSON NO ESTE COMPILADO, que es justamente
// lo que se quiere averiguar. Si llamara al de FLJSON no escribiria nada en el
// unico caso que importa.
//
// TEMPORAL: sale junto con el diagnostico de U_M486SJSON.
//-----------------------------------------------------------------------------
Static Function FlJAvi(cxTexto)

	Local cxArq := "\system\PRFL_LOG.txt"
	Local cxLin := ""
	Local nxHdl := 0

	cxLin := DToC(Date()) + " " + Time() + "  FLETE-JSON  " + ;
	         AllTrim(cUserName) + "  " + cxTexto + Chr(13) + Chr(10)

	If File(cxArq)
		nxHdl := FOpen(cxArq, 2)
		If nxHdl >= 0
			FSeek(nxHdl, 0, 2)
		EndIf
	Else
		nxHdl := FCreate(cxArq)
	EndIf

	If nxHdl >= 0
		FWrite(nxHdl, cxLin)
		FClose(nxHdl)
	Else
		ConOut(cxLin)
	EndIf

Return NIL

//=============================================================================
// EL FLETE POR PESO COMO UN RENGLON MAS DEL DETALLE DE LA FACTURA ELECTRONICA
//
// POR QUE ACA
//
//    El flete se cobra en la CABECERA: C5_FRETE en el pedido, que el estandar
//    pasa a F2_FRETE en la factura. De ahi en adelante todo lo hace Protheus:
//    el titulo, el libro fiscal, el asiento, la impresion, la cancelacion y la
//    venta futura. NO SE AGREGA NINGUN ITEM AL DOCUMENTO.
//
//    Lo unico que falta es que la factura ELECTRONICA lo muestre como un
//    renglon y no solo metido en el total. Eso no es un problema del documento
//    sino de como se arma el JSON, y para eso esta justamente este punto de
//    entrada.
//
//    Esto vivia en FLJSON.prw, como fuente aparte. Se trajo aca el 12/11/2026:
//    dos archivos significaban dos compilados, y si faltaba uno de los dos el
//    renglon no salia y no se quejaba nadie. Un solo archivo, un solo
//    compilado, un solo lugar donde mirar.
//
// COMO SE ARMA EL RENGLON
//
//    CLONANDO UN RENGLON QUE YA ESTA. Los campos del detalle cambian de
//    version en version y no estan documentados en ningun lado al que podamos
//    entrar. Clonando el ultimo detalle, todos esos campos vienen bien por
//    definicion, y solo se pisa lo propio del flete.
//
//    El nombre de cada campo se busca en una LISTA DE CANDIDATOS -las Local
//    axNom* de FlJson- y se usa el que exista de verdad en el JSON. Cada
//    corrida deja en \system\PRFL_LOG.txt que nombre uso para cada cosa, cual
//    no encontro, y la lista completa de campos del renglon.
//=============================================================================

Static Function FlJson(oxJson)

	Local axDet   := Nil
	Local oxLinea := Nil
	Local axSB1   := Nil
	Local cxProd  := ""
	Local cxDescr := ""
	Local cxUsado := ""
	Local cxLog   := ""
	Local nxFlete := 0
	Local nxSeq   := 0
	Local nxI     := 0
	Local lxHayPrd := .F.

	// Nombres posibles de cada campo del detalle. Se usa el PRIMERO que
	// exista en el JSON de verdad. Para agregar uno nuevo, agregarlo aca y
	// recompilar: no hay nada mas que cambiar.
	Local axNomPrd := {"productCode", "codigoProducto", "code"}
	Local axNomDsc := {"concept", "description", "descripcion"}
	Local axNomCan := {"quantity", "cantidad", "qty"}
	Local axNomPre := {"unitPrice", "unitaryPrice", "price", "precioUnitario"}
	Local axNomTot := {"subTotal", "subtotal", "lineTotal", "total", "amount"}
	Local axNomDsq := {"discount", "discountAmount", "descuento"}
	Local axNomUni := {"unitMeasureCode", "unitMeasure", "unitOfMeasure", ;
	                   "measureUnit", "unidadMedida"}
	Local axNomSeq := {"sequence", "secuencia", "lineNumber", "nroItem", "item"}

	Default oxJson := Nil

	If !FlJEsObj(oxJson)
		FlJAvi("FlJson: no me llego el JSON como objeto (ValType " + ;
		       ValType(oxJson) + "). La factura " + FlJDoc() + ;
		       " va SIN el renglon de flete.")
		Return .F.
	EndIf

	// ---------------------------------------------------------------------
	// El importe. Si no hay flete, aca termina todo.
	// ---------------------------------------------------------------------
	nxFlete := FlJImp()

	// TEMPORAL (12/11/2026): el importe queda escrito SIEMPRE, aunque sea
	// cero. Era el unico camino que salia sin dejar rastro, y por eso
	// costo tres vueltas saber donde se estaba cortando. Sacar cuando el
	// renglon ya salga bien: si no, deja una linea por cada factura.
	FlJAvi("FlJson: factura " + FlJDoc() + ", flete leido = " + ;
	       cValToChar(nxFlete) + ".")

	If nxFlete <= 0
		Return .F.
	EndIf

	// ---------------------------------------------------------------------
	// El producto, del mismo parametro que usa el resto del desarrollo.
	// ---------------------------------------------------------------------
	cxProd := AllTrim(SuperGetMV("MV_XFLEPRD", .F., ""))

	If Empty(cxProd)
		FlJAvi("MV_XFLEPRD esta vacio. La factura " + FlJDoc() + " va SIN el " + ;
		       "renglon de flete de " + cValToChar(nxFlete) + ".")
		Return .F.
	EndIf

	If Select("SB1") > 0
		axSB1 := SB1->(GetArea())
		SB1->(dbSetOrder(1))
		lxHayPrd := SB1->(dbSeek(xFilial("SB1") + PadR(cxProd, Len(SB1->B1_COD))))
		If lxHayPrd
			cxDescr := AllTrim(SB1->B1_DESC)
		EndIf
		SB1->(RestArea(axSB1))
	EndIf

	If !lxHayPrd
		FlJAvi("el producto " + cxProd + " de MV_XFLEPRD no esta en la SB1. La " + ;
		       "factura " + FlJDoc() + " va SIN el renglon de flete.")
		Return .F.
	EndIf

	// LA DESCRIPCION DEL RENGLON ES LA DEL PRODUCTO.
	//
	// Es lo que el cliente va a leer en su factura, asi que el producto de
	// MV_XFLEPRD tiene que llamarse como corresponde. Hoy SERV037 se llama
	// "AUSPICIO CONFINARTE 2026": eso se arregla en el PRODUCTO, no aca.
	If Empty(cxDescr)
		FlJAvi("el producto " + cxProd + " no tiene descripcion. La factura " + ;
		       FlJDoc() + " va SIN el renglon de flete.")
		Return .F.
	EndIf

	// ---------------------------------------------------------------------
	// El detalle del JSON.
	// ---------------------------------------------------------------------
	axDet := oxJson["details"]

	If ValType(axDet) != "A" .Or. Len(axDet) == 0
		FlJAvi("el JSON de la factura " + FlJDoc() + " no trae un 'details' " + ;
		       "con renglones: ValType = " + ValType(axDet) + ", Len = " + ;
		       cValToChar(IIf(ValType(axDet) == "A", Len(axDet), 0)) + ;
		       ". Va SIN el renglon de flete.")
		Return .F.
	EndIf

	// YA ESTA? El punto de entrada puede dispararse mas de una vez para el
	// mismo documento, y dos renglones de flete son dos veces el cobro.
	For nxI := 1 To Len(axDet)
		If FlJEsObj(axDet[nxI])
			If AllTrim(cValToChar(FlJGet(axDet[nxI], axNomPrd))) == cxProd
				FlJAvi("la factura " + FlJDoc() + " ya tiene el renglon de flete. " + ;
				       "No se agrega otro.")
				Return .F.
			EndIf
		EndIf
	Next nxI

	// El molde: el ultimo renglon que sea un objeto.
	For nxI := Len(axDet) To 1 Step -1
		If FlJEsObj(axDet[nxI])
			oxLinea := FlJCpy(axDet[nxI])
			Exit
		EndIf
	Next nxI

	If !FlJEsObj(oxLinea)
		FlJAvi("no pude clonar ningun renglon del JSON de la factura " + ;
		       FlJDoc() + ". Va SIN el renglon de flete.")
		Return .F.
	EndIf

	// ---------------------------------------------------------------------
	// Lo propio del flete. FlJSet devuelve el nombre de campo que uso, o ""
	// si no encontro ninguno de los candidatos: eso va al log.
	// ---------------------------------------------------------------------

	// La descripcion va SIN EncodeUtf8, que es lo que hacia el codigo del
	// propio punto de entrada cuando tocaba el 'concept' de un renglon. Si
	// los acentos salen mal en la prueba, es agregarle el EncodeUtf8 aca.
	// EL NUMERO DE RENGLON PRIMERO. Si no se pisa, la linea nueva sale con el
	// mismo numero que la que se clono y el documento va con dos renglones
	// numerados igual, que es motivo de rechazo.
	nxSeq   := FlJSeq(axDet, axNomSeq)
	cxUsado := FlJSet(oxLinea, axNomSeq, nxSeq)
	cxLog   += "secuencia=" + FlJNom(cxUsado) + "(" + cValToChar(nxSeq) + ") "

	cxUsado := FlJSet(oxLinea, axNomPrd, cxProd)
	cxLog   += "producto=" + FlJNom(cxUsado) + " "

	cxUsado := FlJSet(oxLinea, axNomDsc, cxDescr)
	cxLog   += "descripcion=" + FlJNom(cxUsado) + " "

	cxUsado := FlJSet(oxLinea, axNomCan, 1)
	cxLog   += "cantidad=" + FlJNom(cxUsado) + " "

	cxUsado := FlJSet(oxLinea, axNomPre, nxFlete)
	cxLog   += "precio=" + FlJNom(cxUsado) + " "

	cxUsado := FlJSet(oxLinea, axNomTot, nxFlete)
	cxLog   += "importe=" + FlJNom(cxUsado) + " "

	cxUsado := FlJSetAll(oxLinea, axNomDsq, 0)
	cxLog   += "descuento=" + FlJNom(cxUsado) + " "

	// ---------------------------------------------------------------------
	// Se agrega. El arreglo se vuelve a asignar a proposito: oJson["details"]
	// puede devolver una COPIA y no una referencia, y en ese caso el aAdd no
	// llegaria al JSON que se manda.
	// ---------------------------------------------------------------------
	aAdd(axDet, oxLinea)
	oxJson["details"] := axDet

	// ---------------------------------------------------------------------
	// El log. Es lo que cierra la lista de nombres con una sola prueba.
	// ---------------------------------------------------------------------
	FlJAvi("factura " + FlJDoc() + ": renglon de flete AGREGADO, producto " + ;
	       cxProd + " por " + cValToChar(nxFlete) + ". Campos usados: " + ;
	       AllTrim(cxLog))

	FlJAvi("factura " + FlJDoc() + ": campos del renglon -> " + ;
	       FlJNoms(oxLinea))

	FlJAvi("factura " + FlJDoc() + ": unidad de medida del renglon = [" + ;
	       cValToChar(FlJGet(oxLinea, axNomUni)) + "] (quedo la del molde, " + ;
	       "ver si hay que cambiarla).")

	If Select("SF2") > 0 .And. SF2->(FieldPos("F2_MOEDA")) > 0
		If SF2->F2_MOEDA != 1
			FlJAvi("OJO, la factura " + FlJDoc() + " esta en moneda " + ;
			       cValToChar(SF2->F2_MOEDA) + " y el flete se mando sin " + ;
			       "convertir.")
		EndIf
	EndIf

Return .T.


//-----------------------------------------------------------------------------
// FlJImp - El importe del flete de la factura posicionada.
//
// Primero la factura y despues el pedido, porque hay casos en que el estandar
// no lleva el flete a la cabecera de la factura -segun la TES y el tipo de
// flete- y el pedido si lo tiene.
//
//@return el importe, o 0 si no hay
//-----------------------------------------------------------------------------
Static Function FlJImp()

	Local nxRet := 0
	Local cxPed := ""

	If Select("SF2") == 0
		Return 0
	EndIf

	If SF2->(FieldPos("F2_FRETE")) > 0
		nxRet := SF2->F2_FRETE
	EndIf

	If nxRet > 0
		Return nxRet
	EndIf

	// El pedido que origino la factura. Es la misma lectura que ya hacia el
	// punto de entrada para sacar el almacen de entrega.
	cxPed := GetAdvFVal("SD2", "D2_PEDIDO", xFilial("SD2") + SF2->F2_DOC + ;
	                    SF2->F2_SERIE + SF2->F2_CLIENTE + SF2->F2_LOJA, 3, "")

	If !Empty(AllTrim(cxPed))
		nxRet := GetAdvFVal("SC5", "C5_FRETE", xFilial("SC5") + ;
		                    PadR(AllTrim(cxPed), TamSX3("C5_NUM")[1]), 1, 0)
	EndIf

	If ValType(nxRet) != "N"
		nxRet := 0
	EndIf

Return nxRet


//-----------------------------------------------------------------------------
// FlJCpy - Copia profunda de un objeto del JSON, serializando y volviendo a
//          parsear. Es la forma segura: no hay que saber que campos tiene.
//-----------------------------------------------------------------------------
Static Function FlJCpy(oxOrig)

	Local oxNew := Nil
	Local xxRet := Nil

	If !FlJEsObj(oxOrig)
		Return Nil
	EndIf

	oxNew := JsonObject():New()
	xxRet := oxNew:fromJson(oxOrig:toJson())

	// fromJson devuelve Nil cuando salio bien y el texto del error cuando no.
	If ValType(xxRet) != "U"
		FlJAvi("no pude clonar un renglon del JSON: " + cValToChar(xxRet))
		Return Nil
	EndIf

Return oxNew


//-----------------------------------------------------------------------------
// FlJSet - Escribe xxVal en el PRIMER campo de axNom que exista en oxObj.
//          La comparacion no distingue mayusculas, pero se escribe con el
//          nombre tal como vino en el JSON.
//
//@return el nombre de campo que uso, o "" si no encontro ninguno
//-----------------------------------------------------------------------------
Static Function FlJSet(oxObj, axNom, xxVal)

	Local axKeys := Nil
	Local nxI    := 0
	Local nxJ    := 0

	If !FlJEsObj(oxObj) .Or. ValType(axNom) != "A"
		Return ""
	EndIf

	axKeys := oxObj:GetNames()

	If ValType(axKeys) != "A"
		Return ""
	EndIf

	For nxI := 1 To Len(axNom)
		For nxJ := 1 To Len(axKeys)
			If Lower(AllTrim(cValToChar(axKeys[nxJ]))) == Lower(AllTrim(axNom[nxI]))
				oxObj[axKeys[nxJ]] := xxVal
				Return axKeys[nxJ]
			EndIf
		Next nxJ
	Next nxI

Return ""


//-----------------------------------------------------------------------------
// FlJSetAll - Como FlJSet, pero pisa TODOS los campos de axNom que existan en
//             oxObj (sin cortar en el primero). Necesario para descuentos, ya
//             que un item clonado puede traer 'discount' y 'discountAmount' a
//             la vez y dejar cualquiera distinto de cero provoca rechazo SIAT.
//-----------------------------------------------------------------------------
Static Function FlJSetAll(oxObj, axNom, xxVal)

	Local axKeys := Nil
	Local nxI    := 0
	Local nxJ    := 0
	Local cxRet  := ""

	If !FlJEsObj(oxObj) .Or. ValType(axNom) != "A"
		Return ""
	EndIf

	axKeys := oxObj:GetNames()

	If ValType(axKeys) != "A"
		Return ""
	EndIf

	For nxI := 1 To Len(axNom)
		For nxJ := 1 To Len(axKeys)
			If Lower(AllTrim(cValToChar(axKeys[nxJ]))) == Lower(AllTrim(axNom[nxI]))
				oxObj[axKeys[nxJ]] := xxVal
				If !Empty(cxRet)
					cxRet += ","
				EndIf
				cxRet += axKeys[nxJ]
			EndIf
		Next nxJ
	Next nxI

Return cxRet


//-----------------------------------------------------------------------------
// FlJGet - Lo mismo que FlJSet pero para leer.
//-----------------------------------------------------------------------------
Static Function FlJGet(oxObj, axNom)

	Local axKeys := Nil
	Local nxI    := 0
	Local nxJ    := 0

	If !FlJEsObj(oxObj) .Or. ValType(axNom) != "A"
		Return ""
	EndIf

	axKeys := oxObj:GetNames()

	If ValType(axKeys) != "A"
		Return ""
	EndIf

	For nxI := 1 To Len(axNom)
		For nxJ := 1 To Len(axKeys)
			If Lower(AllTrim(cValToChar(axKeys[nxJ]))) == Lower(AllTrim(axNom[nxI]))
				Return oxObj[axKeys[nxJ]]
			EndIf
		Next nxJ
	Next nxI

Return ""


//-----------------------------------------------------------------------------
// FlJSeq - El numero de renglon que le toca a la linea nueva: el mayor de los
//          que ya estan, mas uno. Si ninguno trae numero, la cantidad de
//          renglones mas uno.
//-----------------------------------------------------------------------------
Static Function FlJSeq(axDet, axNom)

	Local nxMax := 0
	Local nxI   := 0
	Local xxVal := Nil

	If ValType(axDet) != "A"
		Return 1
	EndIf

	For nxI := 1 To Len(axDet)
		If FlJEsObj(axDet[nxI])
			xxVal := FlJGet(axDet[nxI], axNom)
			If ValType(xxVal) == "N" .And. xxVal > nxMax
				nxMax := xxVal
			EndIf
		EndIf
	Next nxI

	If nxMax == 0
		nxMax := Len(axDet)
	EndIf

Return nxMax + 1


//-----------------------------------------------------------------------------
// FlJNoms - La lista de campos de un objeto del JSON, para el log. Es el dato
//           que cierra las listas de candidatos de FlJson.
//-----------------------------------------------------------------------------
Static Function FlJNoms(oxObj)

	Local axKeys := Nil
	Local cxRet  := ""
	Local nxI    := 0

	If !FlJEsObj(oxObj)
		Return "(no es objeto)"
	EndIf

	axKeys := oxObj:GetNames()

	If ValType(axKeys) != "A"
		Return "(sin campos)"
	EndIf

	For nxI := 1 To Len(axKeys)
		cxRet += AllTrim(cValToChar(axKeys[nxI]))
		If nxI < Len(axKeys)
			cxRet += ", "
		EndIf
	Next nxI

Return cxRet


//-----------------------------------------------------------------------------
// FlJNom - Para el log: el nombre que se uso, o un aviso si no se encontro.
//-----------------------------------------------------------------------------
Static Function FlJNom(cxUsado)
Return IIf(Empty(AllTrim(cValToChar(cxUsado))), "NO-ENCONTRADO", AllTrim(cxUsado))


//-----------------------------------------------------------------------------
// FlJDoc - La factura, para los mensajes del log.
//-----------------------------------------------------------------------------
Static Function FlJDoc()

	If Select("SF2") == 0
		Return "(sin SF2)"
	EndIf

Return AllTrim(SF2->F2_DOC) + "/" + AllTrim(SF2->F2_SERIE)

//-----------------------------------------------------------------------------
// FlJEsObj - .T. si el valor es un objeto del JSON.
//
// ValType() de un JsonObject devuelve "J", NO "O". Es la razon por la que
// esto no funcionaba: el guard de entrada lo rechazaba, y el recorrido de los
// detalles no reconocia ningun renglon para clonar.
//
// Se acepta tambien "O" por si en otra version del Protheus vuelve a ser un
// objeto comun. Preguntar por los dos no cuesta nada y no se rompe de nuevo.
//-----------------------------------------------------------------------------
Static Function FlJEsObj(xxVal)
Return ValType(xxVal) == "J" .Or. ValType(xxVal) == "O"
