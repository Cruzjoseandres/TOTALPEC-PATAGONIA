#Include 'Protheus.ch'
#Include 'ParmType.ch'

/*
=============================================================================
=== Programa = OM010PRC = Autor = ERICK ETCHEVERRY = Fecha = 19/09/2026   ===
=============================================================================
=== Desc.    = Composicion del Precio de Venta. Bloque 3 de la MIT044 de  ===
===          = TOTALPEC (Composicion de Precio y Flete).                  ===
===          =                                                            ===
===          = El precio de la lista se afecta por cuatro factores        ===
===          = comerciales, todos de CABECERA:                            ===
===          =                                                            ===
===          =   canal        A3_XCANAL del vendedor -> ZAA               ===
===          =   jerarquia    A1_XJERARQ del cliente -> ZAB               ===
===          =   categoria    A1_XCATCR  del cliente -> ZAC               ===
===          =   cond. pago   C5_CONDPAG             -> E4_XPERC/E4_XTIPO ===
===          =                                                            ===
===          = Cada uno trae un porcentaje y un tipo: 1 = Aumento,        ===
===          = 2 = Descuento. Un maestro sin registro, o con el           ===
===          = porcentaje en cero, se ignora y el precio pasa de largo.   ===
===          = El pedido NUNCA se bloquea por falta de alguno de los      ===
===          = cuatro datos.                                              ===
=============================================================================
=== Funciones                                                             ===
===          = U_OM010PRC() Punto de entrada de MaTabPrVen. Devuelve el   ===
===          =              precio compuesto.                             ===
===          = U_PrCompo()  La cuenta, aparte del punto, para poder       ===
===          =              reusarla en la trazabilidad y en el tope.     ===
===          = U_PrTrzGr()  Llena la trazabilidad de la cabecera. Se      ===
===          =              llama desde MTA410, al confirmar el pedido.   ===
===          = U_PrMaxDs()  X3_VALID de C6_DESCONT: tope al descuento     ===
===          =              que el vendedor tipea.                        ===
===          = U_PrRegla()  Control de la Regla de Descuento estandar.    ===
===          =              Se llama desde M410LIOK.                      ===
===          = U_PrRecal()  Recalculo de los items ya cargados. OPCIONAL, ===
===          =              ver el comentario de la funcion.              ===
===          = U_PrecPV()   Diagnostico de la instalacion.                ===
=============================================================================
=== Alcance  = SOLO Pedido de Venta (MATA410), solo venta normal          ===
===          = (C5_TIPO = "N") y solo cuando MaTabPrVen pide un PRECIO,   ===
===          = no un factor de lote. Ver PrAplica().                      ===
=============================================================================
=== Apagar   = MV_XPRCCOM = N. El pedido vuelve al precio de lista puro,  ===
===          = sin recompilar y sin perder nada de lo cargado en los      ===
===          = maestros. Se lee con N por defecto: si el parametro no     ===
===          = existe, este punto no cambia ningun precio.                ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=============================================================================
*/

//---------------------------------------------------------------------------
// COMO SE ENCADENA CON EL ESTANDAR
//
// Al digitar el producto, A410Produto pide el precio a A410Tabela, que llama a
// MaTabPrVen (omsa010.prx). Si este punto existe, el estandar SALTEA todo su
// cuerpo y devuelve lo que aca se retorne (omsa010.prx:4332).
//
// El precio base se recupera volviendo a llamar a MaTabPrVen con el 9no
// parametro (lExec) en .F., que es justamente la condicion que el estandar
// exige para ejecutar el punto: asi corre el cuerpo original sin recursion.
//
// LA MONEDA YA VIENE RESUELTA. El estandar hace, antes de devolver:
//
//     nResult := A410Arred(xMoeda(nPrcVen, nMoedaTab, nMoeda, , 8), "D2_PRCVEN")
//     (omsa010.prx:4909)
//
// o sea convierte de la moneda de la LISTA (DA1_MOEDA) a la moneda del PEDIDO
// y redondea. Por eso este punto NO convierte nada: hacerlo otra vez aplicaria
// la cotizacion dos veces. La MIT044 pide la conversion como requisito
// funcional; el requisito se cumple, lo cumple el estandar.
//
// Lo que se devuelve termina en C6_PRUNIT. Recien DESPUES el estandar corre
// FtRegraDesc, que calcula el % de la Regla de Descuento tomando C6_PRUNIT
// como base. Por eso los cuatro factores quedan siempre ANTES del descuento
// por producto, sin tocar MATA410 ni las reglas estandar.
//
//   DA1_PRCVEN -> moneda del pedido -> x canal x jerarquia x categoria
//              -> x condicion de pago -> redondeo -> C6_PRUNIT -> - C6_DESCONT
//
// EL REDONDEO FINAL lo hace U_PrCompo con A410Arred(nxPrec, "D2_PRCVEN"), la
// misma llamada del estandar. Sin el, C6_PRUNIT quedaba con todos los decimales
// de la multiplicacion y no coincidia con C6_PRCVEN.
//---------------------------------------------------------------------------

// Cache de los cuatro factores. Son datos de CABECERA: cargar veinte items no
// tiene por que disparar veinte lecturas de los mismos cuatro maestros. La
// clave incluye todo lo que puede cambiarlos, asi que si el vendedor cambia el
// cliente o la condicion de pago la cache se rehace sola.
Static cxPrClav := ""
Static axPrFact := {}

//---------------------------------------------------------------------------
// U_OM010PRC - El punto de entrada.
//
// Corto a proposito: valida, pide el precio base, y si corresponde delega la
// cuenta en U_PrCompo. Todo lo que decide cuanto vale el precio vive en un
// solo lugar, para que la trazabilidad y el tope no puedan calcular distinto
// que el precio que se cobro.
//---------------------------------------------------------------------------
User Function OM010PRC()

	Local axArea  := GetArea()
	Local cxTab   := ""
	Local cxProd  := ""
	Local nxQtd   := 0
	Local cxCli   := ""
	Local cxLoja  := ""
	Local nxMoeda := 1
	Local dxData  := dDataBase
	Local nxTipo  := 1
	Local nxBase  := 0
	Local axDet   := {}

	//---------------------------------------------------------------------
	// QUE ES PARAMIXB
	//
	// Es el arreglo con el que el ESTANDAR le pasa datos a un punto de
	// entrada. No se declara: el framework lo deja como Private antes de
	// ejecutar el punto. Para saber que trae hay que mirar la linea del
	// estandar que lo invoca, omsa010.prx:4333:
	//
	//   ExecBlock("OM010PRC",.F.,.F.,{cTabPreco,cProduto,nQtde,cCliente,
	//                                 cLoja,nMoeda,dDataVld,nTipo})
	//
	//   [1] cTabPreco  Tabla de precios ......... C5_TABELA
	//   [2] cProduto   Producto ................ C6_PRODUTO
	//   [3] nQtde      Cantidad del item ....... C6_QTDVEN
	//   [4] cCliente   Cliente ................. C5_CLIENTE
	//   [5] cLoja      Tienda .................. C5_LOJACLI
	//   [6] nMoeda     Moneda .................. C5_MOEDA
	//   [7] dDataVld   Fecha de vigencia ....... C5_EMISSAO
	//   [8] nTipo      1 = precio  /  2 = factor del precio de lote (SB8)
	//
	// Se copian a variables con nombre en vez de usar PARAMIXB[n] suelto por
	// todo el fuente: un indice mal escrito no da error de compilacion y
	// termina en un precio equivocado, que es lo peor que puede pasar aca.
	//---------------------------------------------------------------------
	If Type("PARAMIXB") != "A" .Or. Len(PARAMIXB) < 8
		RestArea(axArea)
		Return 0
	EndIf

	cxTab   := PARAMIXB[1]
	cxProd  := PARAMIXB[2]
	nxQtd   := PARAMIXB[3]
	cxCli   := PARAMIXB[4]
	cxLoja  := PARAMIXB[5]
	nxMoeda := PARAMIXB[6]
	dxData  := PARAMIXB[7]
	nxTipo  := PARAMIXB[8]

	// Precio estandar, ya convertido a la moneda del pedido y redondeado.
	// lExec = .F. evita volver a entrar a este mismo punto.
	nxBase := MaTabPrVen(cxTab, cxProd, nxQtd, cxCli, cxLoja, nxMoeda, dxData, nxTipo, .F.)

	If !PrAplica(nxTipo)
		RestArea(axArea)
		Return nxBase
	EndIf

	axDet := U_PrCompo(nxBase)

	RestArea(axArea)

Return axDet[1]

//-----------------------------------------------------------------------------
// U_PrDicc - Deja el diccionario del precio como tiene que estar.
//
// El equivalente de U_FlDicc() para este bloque, y por el mismo motivo esta
// aparte del instalador: escribe validaciones que llaman a U_PrMaxDs() y a
// U_PrRecal(), asi que tiene que correr DESPUES de compilar este fuente. Si las
// escribiera el instalador, entre una cosa y la otra el pedido daria "function
// not found" al tipear un descuento.
//
// Es mucho mas corto que el del flete porque el precio casi no necesita
// diccionario: dos validaciones y un parametro opcional. Todo lo demas -los
// campos de trazabilidad, el memo, los tres parametros de calculo- ya lo crea
// U_InsPrFl().
//
// Idempotente: lo que ya este se saltea y se informa. Deja el valor anterior de
// cada cosa en \system\PRFL_LOG.txt.
//-----------------------------------------------------------------------------
User Function PrDicc()

	Local cxEnter := Chr(13) + Chr(10)
	Local axVal   := {}
	Local nxVal   := 0
	Local nxTab   := 0
	Local nxBaj   := 0
	Local nxIni   := 0
	Local nxObr   := 0
	Local nxPar   := 0
	Local nxI     := 0

	If !MsgYesNo("Se va a dejar el diccionario del precio como corresponde:" + cxEnter + cxEnter + ;
	             "   - C6_DESCONT  X3_VLDUSER  U_PrMaxDs()" + cxEnter + ;
	             "   - C5_CONDPAG  X3_VLDUSER  U_PrRecal()" + cxEnter + ;
	             "   - disparador C5_LOJACLI -> C5_TABELA desde A1_TABELA" + cxEnter + ;
	             "   - BAJA del disparador A1_XCATCR -> A1_TABELA" + cxEnter + ;
	             "   - A1_TABELA nace en 001" + cxEnter + ;
	             "   - C5_TXMOEDA nace con la cotizacion del dia (CTP)" + cxEnter + ;
	             "   - los tres % de los maestros dejan de ser obligatorios" + cxEnter + ;
	             "   - parametro MV_XPRCLOG, en N si no existe" + cxEnter + cxEnter + ;
	             "ESTE FUENTE TIENE QUE ESTAR COMPILADO: las validaciones" + cxEnter + ;
	             "llaman a U_PrMaxDs y U_PrRecal." + cxEnter + cxEnter + ;
	             "El valor anterior queda en \system\PRFL_LOG.txt." + cxEnter + cxEnter + ;
	             "Confirma?", "Diccionario del Precio")
		Return .T.
	EndIf

	PrLog("--- U_PrDicc: arranca ---")

	//          campo         atributo      expresion        funcion a buscar
	AAdd(axVal, {"C6_DESCONT", "X3_VLDUSER", "U_PrMaxDs()", "U_PrMaxDs"})
	AAdd(axVal, {"C5_CONDPAG", "X3_VLDUSER", "U_PrRecal()", "U_PrRecal"})

	For nxI := 1 To Len(axVal)
		nxVal += PrDicCpo(axVal[nxI][1], axVal[nxI][2], axVal[nxI][3], axVal[nxI][4])
	Next nxI

	nxTab := PrDicTab()
	nxBaj := PrDicBaj()
	nxIni := PrDicIni()
	nxObr := PrDicObr()
	nxPar := PrDicPar()

	PrLog("--- U_PrDicc: validaciones " + cValToChar(nxVal) + ;
	      "  lista " + cValToChar(nxTab) + ;
	      "  bajas " + cValToChar(nxBaj) + ;
	      "  inicializador " + cValToChar(nxIni) + ;
	      "  obligatorios " + cValToChar(nxObr) + ;
	      "  parametro " + cValToChar(nxPar) + " ---")

	If !IsBlind()
		Aviso("Diccionario del Precio", ;
		      "Validaciones : " + cValToChar(nxVal) + cxEnter + ;
		      "Lista precios: " + cValToChar(nxTab) + cxEnter + ;
		      "Disp. de baja: " + cValToChar(nxBaj) + cxEnter + ;
		      "Inicializador: " + cValToChar(nxIni) + cxEnter + ;
		      "Obligatorios : " + cValToChar(nxObr) + cxEnter + ;
		      "Parametro    : " + cValToChar(nxPar) + cxEnter + cxEnter + ;
		      "Un cero quiere decir que ya estaba, no que fallo." + cxEnter + cxEnter + ;
		      "HAY QUE SALIR DEL SISTEMA Y VOLVER A ENTRAR." + cxEnter + cxEnter + ;
		      "El detalle esta en \system\PRFL_LOG.txt", {"Ok"}, 3)
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// PrDicCpo - Escribe un atributo del SX3, si hace falta.
//
// cxBusca es el texto que, si ya esta en el valor actual, hace que se saltee:
// asi volver a correr la rutina no duplica nada.
//
// Se usa X3_VLDUSER y no X3_VALID a proposito: son campos que ya existian y
// pueden tener validacion propia, y X3_VLDUSER corre ADEMAS de la del estandar
// en vez de reemplazarla.
//-----------------------------------------------------------------------------
Static Function PrDicCpo(cxCampo, cxAtrib, cxValor, cxBusca)

	Local axArea := GetArea()
	Local cxAnt  := ""
	Local nxRet  := 0

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If !SX3->(dbSeek(PadR(cxCampo, Len(SX3->X3_CAMPO))))
		PrLog("PrDicc: no existe el campo " + cxCampo + ". Salteado.")
		RestArea(axArea)
		Return 0
	EndIf

	If SX3->(FieldPos(cxAtrib)) <= 0
		PrLog("PrDicc: este diccionario no tiene " + cxAtrib + ". Salteado.")
		RestArea(axArea)
		Return 0
	EndIf

	cxAnt := AllTrim(SX3->(FieldGet(SX3->(FieldPos(cxAtrib)))))

	// cxBusca es el texto que, si YA ESTA en el valor actual, hace que se
	// saltee: sirve para no volver a extender una validacion ya extendida.
	//
	// Con NIL se compara el VALOR COMPLETO, que es lo que hace falta cuando se
	// escribe un dato y no una expresion -un inicializador, un obligatorio-.
	//
	// Los dos casos tienen que estar. Un `NIL $ cxAnt` revienta por tipo, y un
	// `"" $ cxAnt` da SIEMPRE .T. en AdvPL -la cadena vacia esta contenida en
	// cualquier cosa- asi que nunca escribiria nada. Las dos fallas son
	// silenciosas de maneras distintas.
	If cxBusca == NIL
		If cxAnt == AllTrim(cxValor)
			RestArea(axArea)
			Return 0
		EndIf
	Else
		If cxBusca $ cxAnt
			RestArea(axArea)
			Return 0
		EndIf
	EndIf

	RecLock("SX3", .F.)
	If SX3->(FieldPos(cxAtrib)) > 0
		SX3->(FieldPut(SX3->(FieldPos(cxAtrib)), cxValor))
	EndIf
	SX3->(MsUnlock())

	PrLog(cxCampo + " " + cxAtrib + ": [" + cxAnt + "] -> [" + AllTrim(cxValor) + "]")
	nxRet := 1

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// PrDicTab - El disparador que trae la lista de precios del cliente.
//
// POR QUE HACE FALTA
//
// La etapa de estandarizacion dio de baja los disparadores 503 y 505 de
// C5_CONDPAG, que eran los que elegian la lista segun la condicion de pago: ese
// mecanismo es justamente el que reemplaza este desarrollo con E4_XPERC.
//
// Pero quedaron los de C5_CLIENTE (509) y C5_LOJACLI (002), que VACIAN
// C5_TABELA. Resultado: nada la vuelve a llenar. Y un pedido sin lista no da
// error: MaTabPrVen cae al precio base del producto -B1_PRV1- y la composicion
// se aplicaria sobre ese precio, que no es la lista base de nadie.
//
// Este disparador cierra ese hueco. Va sobre C5_LOJACLI, que es el ultimo campo
// del par, y con una secuencia MAYOR que la 002 para correr despues de la que
// vacia el campo.
//
// La regla es AdvPL estandar, sin funcion propia: la lista tiene que salir del
// cliente aunque la composicion del precio este apagada. Y sale del cliente de
// FACTURACION, no del de entrega: la lista es comercial, no logistica.
//
// NO SE CREA SI YA HAY ALGO QUE LLENE C5_TABELA desde A1_TABELA. En un ambiente
// donde el estandar o una personalizacion ya lo resuelvan, agregar otro seria
// pisar un valor con el mismo valor, o con uno distinto segun el orden.
//-----------------------------------------------------------------------------
Static Function PrDicTab()

	Local axArea := GetArea()
	Local nxRet  := 0

	dbSelectArea("SX7")
	SX7->(dbSetOrder(1))
	SX7->(dbGoTop())

	While !SX7->(Eof())

		If AllTrim(SX7->X7_CDOMIN) == "C5_TABELA" .And. "A1_TABELA" $ Upper(SX7->X7_REGRA)
			PrLog("PrDicc: ya hay un disparador que llena C5_TABELA (" + ;
			      AllTrim(SX7->X7_CAMPO) + "/" + AllTrim(SX7->X7_SEQUENC) + ;
			      "). No se crea otro.")
			RestArea(axArea)
			Return 0
		EndIf

		SX7->(dbSkip())

	End

	If SX7->(dbSeek(PadR("C5_LOJACLI", Len(SX7->X7_CAMPO)) + PadR("610", Len(SX7->X7_SEQUENC))))
		PrLog("PrDicc: la secuencia C5_LOJACLI/610 ya existe y apunta a [" + ;
		      AllTrim(SX7->X7_CDOMIN) + "]. No se toca.")
		RestArea(axArea)
		Return 0
	EndIf

	RecLock("SX7", .T.)
	PrPutX7("X7_CAMPO"  , "C5_LOJACLI")
	PrPutX7("X7_SEQUENC", "610")
	PrPutX7("X7_REGRA"  , 'Posicione("SA1",1,xFilial("SA1")+M->C5_CLIENTE+M->C5_LOJACLI,"A1_TABELA")')
	PrPutX7("X7_CDOMIN" , "C5_TABELA")
	PrPutX7("X7_TIPO"   , "P")
	PrPutX7("X7_SEEK"   , "N")
	PrPutX7("X7_ALIAS"  , "")
	PrPutX7("X7_ORDEM"  , 0)
	PrPutX7("X7_CHAVE"  , "")
	PrPutX7("X7_CONDIC" , "")
	PrPutX7("X7_PROPRI" , "U")
	SX7->(MsUnlock())

	PrLog("Alta disparador C5_LOJACLI/610 -> C5_TABELA desde A1_TABELA.")

	PrDicCpo("C5_LOJACLI", "X3_TRIGGER", "S", "S")

	nxRet := 1

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// PrPutX7 - Graba un campo del SX7 solo si existe en este diccionario.
//-----------------------------------------------------------------------------
Static Function PrPutX7(cxCampo, xxValor)

	Local nxPos := SX7->(FieldPos(cxCampo))

	If nxPos > 0
		SX7->(FieldPut(nxPos, xxValor))
	EndIf

Return NIL

//-----------------------------------------------------------------------------
// PrDicBaj - Baja del disparador A1_XCATCR -> A1_TABELA.
//
// Es el modelo VIEJO de precios: la lista del cliente salia de cruzar su grupo
// de venta con su categoria de credito contra la DA0.
//
//   A1_XCATCR / 501 -> A1_TABELA
//   GETADVFVAL("DA0","DA0_CODTAB", M->A1_GRPVEN + M->A1_XCATCR ...)
//
// Eso es justo lo que REEMPLAZA este desarrollo: ahora la categoria de credito
// entra como un PORCENTAJE (ZAC) sobre una lista unica, no eligiendo una lista
// distinta por cliente. Si el disparador queda, al tocar la categoria de un
// cliente le cambia la lista de precios por debajo y el precio compuesto se
// calcula sobre otra base, sin que nadie lo pida.
//
// Ya venia neutralizado con X7_CONDIC = "1>2" -una condicion que nunca se
// cumple-, que es como alguien lo apago sin borrarlo. Se da de baja: un
// disparador apagado con un truco es una trampa para el proximo que lo lea.
//
// Solo borra el NUESTRO: exige que el destino sea A1_TABELA. Un disparador
// ajeno que use la misma secuencia no se toca.
//-----------------------------------------------------------------------------
Static Function PrDicBaj()

	Local axArea := GetArea()
	Local nxRet  := 0

	dbSelectArea("SX7")
	SX7->(dbSetOrder(1))

	If !SX7->(dbSeek(PadR("A1_XCATCR", Len(SX7->X7_CAMPO)) + ;
	                 PadR("501", Len(SX7->X7_SEQUENC))))
		RestArea(axArea)
		Return 0
	EndIf

	If AllTrim(SX7->X7_CDOMIN) != "A1_TABELA"
		PrLog("PrDicc: A1_XCATCR/501 apunta a [" + AllTrim(SX7->X7_CDOMIN) + ;
		      "] y no es el nuestro. NO se borra.")
		RestArea(axArea)
		Return 0
	EndIf

	PrLog("Baja disparador A1_XCATCR/501 -> A1_TABELA" + ;
	      "  regla [" + AllTrim(SX7->X7_REGRA) + "]" + ;
	      "  condicion [" + AllTrim(SX7->X7_CONDIC) + "]")

	RecLock("SX7", .F.)
	SX7->(dbDelete())
	SX7->(MsUnlock())

	nxRet := 1

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// PrDicIni - Con que nacen los campos. Dos inicializadores y un folder.
//
// 1) A1_TABELA NACE EN "001".
//
// Con el disparador de la categoria dado de baja, nada le pone lista a un
// cliente nuevo: quedaria en blanco, el pedido tomaria C5_TABELA vacio,
// MaTabPrVen caeria a B1_PRV1 y la composicion se aplicaria sobre un precio que
// no es el de la lista base. Sin dar error.
//
// "001" es la lista unica del modelo nuevo. Las comillas van DENTRO del valor:
// X3_RELACAO es una expresion AdvPL, y sin ellas buscaria una variable llamada
// 001.
//
// 2) C5_TXMOEDA NACE CON LA COTIZACION DEL DIA. (hallazgo del 21/10/2026)
//
// Un pedido en moneda 2 que nace con tasa 1 se factura SIN CONVERTIR: los
// dolares quedan escritos como bolivianos. Y no falla la factura, falla el
// pedido, porque el estandar convierte cada item con la tasa QUE TRAE EL
// PEDIDO:
//
//     mata468n.prx:3352   nTxMoeda := IIF(lPedidos, SC5->C5_TXMOEDA, ...)
//     mata468n.prx:4463   nPrcVen  := xmoeda(nPrcVen, SC5->C5_MOEDA,
//                                            nMoedSel, ddatabase, ..., nTaxamoeda)
//     mata468n.prx:3641   REPLACE F2_REFTAXA WITH SC5->C5_TXMOEDA
//
// El "Ref.Tasa" que se ve en la factura ES C5_TXMOEDA del pedido.
//
// LA COTIZACION SALE DE LA *CTP*, NO DE LA SM2. Son dos tablas distintas: la
// CTP es la de CONTABILIDAD -clave filial + moneda + fecha, con CTP_BLOQ para
// congelar una tasa- y la SM2 es la que leen RecMoeda() y xMoeda(). El precio
// de lista se convierte por la SM2; la tasa del pedido sale de la CTP. Nada
// obliga a que coincidan, asi que conviene controlarlas (consulta C de
// PRFL_MONEDA_AMBIENTES.sql).
//
// POR QUE UN INICIALIZADOR Y NO EL DISPARADOR. Existe un SX7 C5_MOEDA/001 que
// llama a RecMoeda, pero solo corre si el vendedor EDITA el campo Moneda, y
// Moneda ya viene precargada. Nadie la toca, el disparador no dispara, y la
// tasa se queda como nacio.
//
// Y OJO CON DEJARLO EN 1 EN VEZ DE VACIO: es PEOR. El estandar tiene una red de
// seguridad -mata468n.prx:1349, "If nTaxa == 0 -> Recmoeda(...)"- que con cero
// busca la tasa por su cuenta. Con 1 esa condicion no se cumple y multiplica
// por uno sin avisar.
//
// 3) C5_TXMOEDA VA A LA SOLAPA 1.
//
// Sin X3_FOLDER el campo no esta en ninguna pantalla del pedido: no se ve y no
// se puede corregir a mano cuando la cotizacion falta.
//-----------------------------------------------------------------------------
Static Function PrDicIni()

	Local axIni := {}
	Local nxRet := 0
	Local nxI   := 0

	// La comilla simple se arma con Chr(39) y no se escribe directo: el texto
	// va entre comillas simples -porque adentro lleva comillas dobles- asi que
	// una simple literal cerraria la cadena antes de tiempo.
	//
	// Se respeta el formato EXACTO del ambiente que funciona, comillas
	// incluidas. En AdvPL '02' y "02" son lo mismo, pero si un dia se comparan
	// los dos ambientes campo por campo, una diferencia de comillas aparece
	// como diferencia real y hace perder el tiempo.
	Local cxCom := Chr(39)
	Local cxTxM := 'IIF(INCLUI,GETADVFVAL("CTP","CTP_TAXA",XFILIAL("CTP")+DTOS(DDATABASE)+' + ;
	               cxCom + '02' + cxCom + ',1,0),0)'

	//          campo         atributo       valor
	AAdd(axIni, {"A1_TABELA" , "X3_RELACAO", '"001"'})
	AAdd(axIni, {"C5_TXMOEDA", "X3_RELACAO", cxTxM})
	AAdd(axIni, {"C5_TXMOEDA", "X3_FOLDER" , "1"})

	For nxI := 1 To Len(axIni)
		nxRet += PrDicCpo(axIni[nxI][1], axIni[nxI][2], axIni[nxI][3], NIL)
	Next nxI

Return nxRet

//-----------------------------------------------------------------------------
// PrDicObr - Los tres porcentajes dejan de ser obligatorios.
//
// En Protheus el obligatorio se controla contra VACIO, y para un campo numerico
// el CERO ES VACIO: con X3_OBRIGAT puesto, la pantalla no deja grabar un
// porcentaje en 0.
//
// Pero 0 es un valor VALIDO aca: significa "este maestro no mueve el precio".
// Es lo que hay que cargar en los que todavia no se quieren usar, y es justo lo
// que pedian los casos de prueba.
//
// El rango lo sigue cuidando el X3_VALID de cada campo, que exige 0 a 100. Lo
// que se saca es la obligatoriedad, no la validacion.
//
// OJO: en este ambiente el obligatorio se marca con el campo NO VACIO -una "x"-
// y no con una letra. Grabar "N" NO lo desmarca: al no estar vacio, la pantalla
// lo sigue pidiendo y sale con el asterisco rojo. Por eso se graba "".
//-----------------------------------------------------------------------------
Static Function PrDicObr()

	Local axCpos := {"ZAA_PERC", "ZAB_PERC", "ZAC_PERC"}
	Local nxRet  := 0
	Local nxI    := 0

	For nxI := 1 To Len(axCpos)
		nxRet += PrDicCpo(axCpos[nxI], "X3_OBRIGAT", "", NIL)
	Next nxI

Return nxRet

//-----------------------------------------------------------------------------
// PrDicPar - MV_XPRCLOG, el parametro opcional de traza.
//
// Es opcional de verdad: el codigo lo lee en "N" si no existe. Se crea igual
// para que este a mano durante las pruebas, que es cuando sirve. Los eventos
// excepcionales -tope aplicado, precio en cero, tipo invalido- se registran
// siempre, con el parametro o sin el.
//-----------------------------------------------------------------------------
Static Function PrDicPar()

	Local axArea := GetArea()
	Local nxRet  := 0

	dbSelectArea("SX6")
	SX6->(dbSetOrder(1))

	If !SX6->(dbSeek(PadR("", Len(SX6->X6_FIL)) + PadR("MV_XPRCLOG", Len(SX6->X6_VAR))))

		RecLock("SX6", .T.)
		PrPut("X6_FIL"    , "")
		PrPut("X6_VAR"    , "MV_XPRCLOG")
		PrPut("X6_TIPO"   , "C")
		PrPut("X6_DESCRIC", "Deja en el log el detalle de cada precio compuesto (S/N)")
		PrPut("X6_DSCSPA" , "Deja en el log el detalle de cada precio compuesto (S/N)")
		PrPut("X6_DSCENG" , "Logs the detail of each composed price (S/N)")
		PrPut("X6_CONTEUD", "N")
		PrPut("X6_CONTSPA", "N")
		PrPut("X6_CONTENG", "N")
		PrPut("X6_PROPRI" , "U")
		SX6->(MsUnlock())

		PrLog("MV_XPRCLOG creado en N.")
		nxRet := 1

	EndIf

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// PrPut - Graba un campo del SX6 solo si existe en este diccionario.
//-----------------------------------------------------------------------------
Static Function PrPut(cxCampo, xxValor)

	Local nxPos := SX6->(FieldPos(cxCampo))

	If nxPos > 0
		SX6->(FieldPut(nxPos, xxValor))
	EndIf

Return NIL

//---------------------------------------------------------------------------
// U_PrCompo - La cuenta. Recibe el precio base y devuelve todo lo que hace
// falta para explicar el resultado:
//
//   [1] precio compuesto
//   [2] arreglo de los cuatro factores, cada uno {codigo, %, tipo, nombre}
//   [3] nombre del factor que hizo cruzar el tope, o "" si no se aplico
//   [4] descuento efectivo acumulado, en porcentaje (negativo = recargo)
//
// ESTA FUNCION ES LA UNICA QUE SABE LA FORMULA. El punto de entrada, la
// trazabilidad, el tope del descuento manual y el control de la Regla de
// Descuento la llaman a ella. Si cada uno calculara por su cuenta, tarde o
// temprano el tope se evaluaria sobre un precio distinto del que se cobro.
//
// RECALCULA EN VEZ DE RECORDAR. El punto de entrada corre dentro de
// MaTabPrVen y solo puede devolver un numero; guardar los porcentajes en
// variables que sobrevivan entre llamadas seria fragil, porque MaTabPrVen se
// ejecuta una vez por item y otra por cada recalculo. Las lecturas son
// deterministas sobre los mismos datos, asi que recalcular da exactamente lo
// que se aplico.
//---------------------------------------------------------------------------
User Function PrCompo(nxBase)

	Local axFact := PrFacts()
	Local nxPrec := 0
	Local nxSuma := 0
	Local nxSig  := 1
	Local nxPerc := 0
	Local nxAcum := 0
	Local nxDesc := 0
	Local cxCruz := ""
	Local cxModo := AllTrim(SuperGetMV("MV_XCALPRC", .F., "1"))
	Local nxTope := SuperGetMV("MV_XMAXDES", .F., 99.99)
	Local nxI    := 0

	Default nxBase := 0

	nxPrec := nxBase

	// Sin base no hay nada que componer, y ademas la division del control del
	// tope quedaria contra cero.
	If nxBase <= 0
		Return {nxBase, axFact, "", 0}
	EndIf

	If nxTope <= 0 .Or. nxTope > 100
		nxTope := 99.99
	EndIf

	//---------------------------------------------------------------------
	// Los cuatro factores, en el orden fijado: canal, jerarquia, categoria,
	// condicion de pago.
	//
	// EL ORDEN NO ALTERA EL PRECIO. La multiplicacion es conmutativa y el
	// redondeo se hace una sola vez al final, del lado del estandar. El orden
	// esta fijado UNICAMENTE para el texto de trazabilidad: saber en que paso
	// de la secuencia el descuento acumulado cruzo el tope.
	//---------------------------------------------------------------------
	For nxI := 1 To Len(axFact)

		nxPerc := axFact[nxI][2]

		If nxPerc == 0
			Loop
		EndIf

		// El tipo define el signo. Asi un mismo maestro encarece o abarata
		// segun el registro, sin cargar porcentajes en negativo.
		nxSig := IIf(axFact[nxI][3] == "2", -1, 1)

		If cxModo == "2"
			// Aditivo: todos los porcentajes sobre el precio base.
			nxSuma += nxSig * nxPerc
			nxAcum := -nxSuma
		Else
			// Multiplicativo (en cascada): cada factor sobre el resultado del
			// anterior, igual que hace el estandar con los descuentos de
			// cabecera. Es el modelo definido con el cliente.
			nxPrec := nxPrec * (1 + nxSig * nxPerc / 100)
			nxAcum := (1 - nxPrec / nxBase) * 100
		EndIf

		// Primer paso en el que el descuento acumulado cruza el tope. Se
		// guarda el nombre y se sigue: el tope se aplica sobre el resultado
		// FINAL, no factor por factor, porque el riesgo esta en la
		// combinacion y no en un porcentaje suelto.
		If Empty(cxCruz) .And. nxAcum > nxTope
			cxCruz := axFact[nxI][4]
		EndIf

	Next nxI

	If cxModo == "2"
		nxPrec := nxBase * (1 + nxSuma / 100)
	EndIf

	// Tope sobre el precio ya compuesto.
	nxDesc := (1 - nxPrec / nxBase) * 100

	If nxDesc > nxTope
		nxPrec := nxBase * (1 - nxTope / 100)
		nxDesc := nxTope
		If Empty(cxCruz)
			cxCruz := "Combinacion"
		EndIf
		PrLog("Tope aplicado: descuento acumulado supero " + ;
		      AllTrim(Transform(nxTope, "@E 999.99")) + "%. Cruzo en " + cxCruz)
	Else
		cxCruz := ""
	EndIf

	//---------------------------------------------------------------------
	// SE REDONDEA ACA, UNA SOLA VEZ, Y CON EL MISMO CRITERIO DEL ESTANDAR.
	//
	// El precio base que entra YA viene redondeado: MaTabPrVen termina con
	// A410Arred(xMoeda(...), "D2_PRCVEN") en omsa010.prx:4909. Pero al
	// multiplicarlo por los porcentajes el resultado vuelve a tener todos los
	// decimales, y si se devuelve asi queda en C6_PRUNIT tal cual -con seis
	// decimales en pantalla- mientras C6_PRCVEN si se redondea. Los dos
	// campos muestran precios distintos para el mismo item.
	//
	// Se usa A410Arred con "D2_PRCVEN", que es LA MISMA llamada del estandar:
	// asi el precio compuesto tiene exactamente la misma cantidad de
	// decimales que tendria el precio de lista si no hubiera composicion, y
	// no hay que mantener un criterio propio en paralelo.
	//
	// Va DESPUES del tope a proposito. El tope se evalua sobre el porcentaje
	// exacto; redondear antes podria dejar pasar o frenar un caso por una
	// diferencia de centesimas de punto. nxDesc queda como se calculo, sobre
	// el precio sin redondear: es el descuento que se APLICO, y la diferencia
	// contra el redondeado es menor a un centavo.
	//---------------------------------------------------------------------
	nxPrec := A410Arred(nxPrec, "D2_PRCVEN")

	//---------------------------------------------------------------------
	// FALLA SEGURA. Con el tope en 99,99 el precio no deberia llegar nunca a
	// cero, pero si por cualquier motivo quedara en cero o negativo se
	// devuelve el precio base sin modificar.
	//
	// Vender al precio de lista por un error de configuracion es recuperable;
	// vender en cero no lo es.
	//---------------------------------------------------------------------
	If nxPrec <= 0
		PrLog("Precio compuesto <= 0. Se devuelve el precio de lista " + ;
		      cValToChar(nxBase) + " sin modificar.")
		Return {nxBase, axFact, "Falla segura", 0}
	EndIf

	If AllTrim(SuperGetMV("MV_XPRCLOG", .F., "N")) == "S"
		PrLog("base " + cValToChar(nxBase) + " -> " + cValToChar(nxPrec) + ;
		      "  (" + PrTexto(axFact) + ")")
	EndIf

Return {nxPrec, axFact, cxCruz, nxDesc}

//---------------------------------------------------------------------------
// PrAplica - Condiciones para que el desarrollo actue.
//
// MaTabPrVen la llaman decenas de rutinas -presupuesto, TMK, punto de venta,
// contratos, integraciones-. Sin el filtro por rutina, los cuatro factores se
// aplicarian en todas ellas. El alcance definido es el Pedido de Venta.
//---------------------------------------------------------------------------
Static Function PrAplica(nxTipo)

	Local uxTipo := Nil
	Local cxTipo := ""

	Default nxTipo := 1

	If AllTrim(SuperGetMV("MV_XPRCCOM", .F., "N")) != "S"
		Return .F.
	EndIf

	// nTipo = 2 no pide un precio: pide el FACTOR del precio de lote de la
	// SB8. Aplicarle porcentajes comerciales a un factor da un numero sin
	// sentido, y ademas no es un precio que nadie cobre.
	If nxTipo != 1
		Return .F.
	EndIf

	If !IsInCallStack("MATA410")
		Return .F.
	EndIf

	// El segundo pedido de la venta futura ya trae los importes del primero:
	// recomponerle el precio lo haria distinto al de la venta que lo origino.
	// Mismo resguardo que usa el flete.
	If FWIsInCallStack("A468RemFut")
		Return .F.
	EndIf

	// Solo venta normal: devolucion y bonificacion quedan como estan hoy.
	//
	// SE EXCLUYEN LOS TIPOS CONOCIDOS EN VEZ DE EXIGIR "N". Parece lo mismo y no
	// lo es. Exigir "N" obliga a que C5_TIPO exista, sea caracter y valga
	// exactamente eso; si en ese instante no es asi -la variable todavia no
	// existe, o GetMemVar no devuelve un caracter- la condicion da verdadera y el
	// precio deja de componerse EN UNA VENTA NORMAL, sin que nada lo avise.
	// Paso el 23/09/2026 en pruebas.
	//
	// Excluyendo, el caso raro cae del lado seguro: si no se puede saber el tipo,
	// se compone igual, que es lo que el usuario espera en el 99% de los pedidos.
	// "B" y "D" son los que el propio estandar trata como no-venta
	// (omsa010.prx:4329, lFornec := GetMemVar('C5_TIPO') $ 'B|D').
	uxTipo := GetMemVar("C5_TIPO")
	cxTipo := IIf(ValType(uxTipo) == "C", AllTrim(uxTipo), "")

	If cxTipo == "D" .Or. cxTipo == "B" .Or. cxTipo == "C"
		Return .F.
	EndIf

Return .T.

//---------------------------------------------------------------------------
// PrFacts - Los cuatro factores del pedido en pantalla.
//
// Devuelve un arreglo de cuatro elementos, siempre los cuatro y siempre en el
// mismo orden, cada uno {codigo, porcentaje, tipo, nombre}. Un factor que no
// aplica viene con codigo vacio y porcentaje cero: asi el que recorre no tiene
// que preguntar si existe.
//---------------------------------------------------------------------------
Static Function PrFacts()

	Local cxCli   := PrGetMem("C5_CLIENTE")
	Local cxLoja  := PrGetMem("C5_LOJACLI")
	Local cxVend  := PrGetMem("C5_VEND1")
	Local cxCond  := PrGetMem("C5_CONDPAG")
	Local cxClave := ""

	cxClave := AllTrim(cxCli) + "|" + AllTrim(cxLoja) + "|" + ;
	           AllTrim(cxVend) + "|" + AllTrim(cxCond)

	If cxClave == cxPrClav .And. Len(axPrFact) == 4
		Return axPrFact
	EndIf

	axPrFact := {}

	AAdd(axPrFact, PrMaest("ZAA", PrCanal(cxVend)      , "Canal"))
	AAdd(axPrFact, PrMaest("ZAB", PrCliCpo(cxCli, cxLoja, "A1_XJERARQ"), "Jerarquia"))
	AAdd(axPrFact, PrMaest("ZAC", PrCliCpo(cxCli, cxLoja, "A1_XCATCR") , "Categoria"))
	AAdd(axPrFact, PrCondP(cxCond))

	cxPrClav := cxClave

Return axPrFact

//---------------------------------------------------------------------------
// PrMaest - Lee porcentaje y tipo de uno de los tres maestros nuevos.
//
// Los tres tienen la misma estructura -CODIGO, DESC, PERC, TIPO- asi que una
// sola funcion los cubre armando el nombre del campo con el prefijo del alias.
//---------------------------------------------------------------------------
Static Function PrMaest(cxAlias, cxCod, cxNombre)

	Local axArea := Nil
	Local nxPerc := 0
	Local cxTipo := ""
	Local nxPos  := 0

	Default cxCod    := ""
	Default cxNombre := ""

	If Empty(cxCod)
		Return {"", 0, "", cxNombre}
	EndIf

	If Select(cxAlias) == 0 .And. !ChkFile(cxAlias)
		PrLog("La tabla " + cxAlias + " no se pudo abrir. El factor " + ;
		      cxNombre + " se ignora.")
		Return {"", 0, "", cxNombre}
	EndIf

	axArea := (cxAlias)->(GetArea())

	(cxAlias)->(dbSetOrder(1))

	If (cxAlias)->(MsSeek(xFilial(cxAlias) + PadR(cxCod, PrTamCpo(cxAlias + "_CODIGO", 6))))

		nxPos := (cxAlias)->(FieldPos(cxAlias + "_PERC"))
		If nxPos > 0
			nxPerc := (cxAlias)->(FieldGet(nxPos))
		EndIf

		nxPos := (cxAlias)->(FieldPos(cxAlias + "_TIPO"))
		If nxPos > 0
			cxTipo := AllTrim((cxAlias)->(FieldGet(nxPos)))
		EndIf

	EndIf

	(cxAlias)->(RestArea(axArea))

	// Porcentaje cargado pero tipo que no dice ni 1 ni 2: NO se toca el
	// precio. Sin saber si hay que sumar o restar, la unica respuesta segura
	// es no cobrar distinto.
	If nxPerc != 0 .And. cxTipo != "1" .And. cxTipo != "2"
		PrLog("El " + cxNombre + " " + AllTrim(cxCod) + " tiene porcentaje " + ;
		      cValToChar(nxPerc) + " y el tipo en [" + cxTipo + "]. Se ignora.")
		nxPerc := 0
	EndIf

	// El signo lo da el tipo: el porcentaje nunca se carga en negativo.
	nxPerc := Abs(nxPerc)

Return {cxCod, nxPerc, cxTipo, cxNombre}

//---------------------------------------------------------------------------
// PrCondP - La condicion de pago no tiene maestro propio: los dos campos
// viven en la SE4, que ya es un maestro estandar.
//---------------------------------------------------------------------------
Static Function PrCondP(cxCond)

	Local axArea := Nil
	Local nxPerc := 0
	Local cxTipo := ""

	Default cxCond := ""

	If Empty(cxCond)
		Return {"", 0, "", "Condicion de pago"}
	EndIf

	If Select("SE4") == 0 .And. !ChkFile("SE4")
		Return {"", 0, "", "Condicion de pago"}
	EndIf

	axArea := SE4->(GetArea())

	If SE4->(FieldPos("E4_XPERC")) > 0 .And. SE4->(FieldPos("E4_XTIPO")) > 0
		SE4->(dbSetOrder(1))
		If SE4->(MsSeek(xFilial("SE4") + cxCond))
			nxPerc := Abs(SE4->E4_XPERC)
			cxTipo := AllTrim(SE4->E4_XTIPO)
		EndIf
	EndIf

	SE4->(RestArea(axArea))

	If nxPerc != 0 .And. cxTipo != "1" .And. cxTipo != "2"
		PrLog("La condicion de pago " + AllTrim(cxCond) + " tiene porcentaje " + ;
		      cValToChar(nxPerc) + " y el tipo en [" + cxTipo + "]. Se ignora.")
		nxPerc := 0
	EndIf

Return {cxCond, nxPerc, cxTipo, "Condicion de pago"}

//---------------------------------------------------------------------------
// PrCanal - Canal del pedido = canal del VENDEDOR del pedido.
//
// No sale del cliente. Fue una correccion expresa: A1_GRPVEN es otra cosa y no
// participa de este calculo.
//---------------------------------------------------------------------------
Static Function PrCanal(cxVend)

	Local axArea := Nil
	Local cxRet  := ""

	Default cxVend := ""

	If Empty(cxVend)
		Return ""
	EndIf

	If Select("SA3") == 0 .And. !ChkFile("SA3")
		Return ""
	EndIf

	axArea := SA3->(GetArea())

	If SA3->(FieldPos("A3_XCANAL")) > 0
		SA3->(dbSetOrder(1))
		If SA3->(MsSeek(xFilial("SA3") + cxVend))
			cxRet := SA3->A3_XCANAL
		EndIf
	EndIf

	SA3->(RestArea(axArea))

Return cxRet

//---------------------------------------------------------------------------
// PrCliCpo - Lee un campo del cliente del pedido.
//---------------------------------------------------------------------------
Static Function PrCliCpo(cxCli, cxLoja, cxCampo)

	Local axArea := Nil
	Local cxRet  := ""
	Local nxPos  := 0

	If Empty(cxCli)
		Return ""
	EndIf

	If Select("SA1") == 0 .And. !ChkFile("SA1")
		Return ""
	EndIf

	axArea := SA1->(GetArea())

	nxPos := SA1->(FieldPos(cxCampo))

	If nxPos > 0
		SA1->(dbSetOrder(1))
		If SA1->(MsSeek(xFilial("SA1") + cxCli + cxLoja))
			cxRet := SA1->(FieldGet(nxPos))
		EndIf
	EndIf

	SA1->(RestArea(axArea))

Return cxRet

//---------------------------------------------------------------------------
// U_PrTrzGr - Llena la trazabilidad de la cabecera.
//
// Se llama desde MTA410 -la validacion total del pedido- porque ese es el
// momento correcto: corre UNA sola vez, con el cliente, el vendedor, la lista
// y la condicion de pago ya definitivos, y antes de grabar.
//
// Los cuatro campos de 60 llevan el resumen legible, uno por factor. El memo
// C5_XDETPRC lleva el detalle completo, que en 60 posiciones no entra.
//
// EL DETALLE SE GRABA CON EL VALOR QUE TENIAN LOS MAESTROS EN ESE MOMENTO. Si
// manana cambia el porcentaje de una jerarquia, los pedidos ya cerrados siguen
// mostrando el porcentaje con el que efectivamente se calcularon.
//
// Devuelve siempre .T.: es trazabilidad, no valida nada y no puede impedir que
// se grabe el pedido.
//---------------------------------------------------------------------------
User Function PrTrzGr()

	Local axFact := {}
	Local axDet  := {}
	Local cxMemo := ""
	Local nxI    := 0
	Local axCpo  := {"C5_XCANAL", "C5_XJERARQ", "C5_XCATCR", "C5_XCONDPG"}

	If !PrAplica(1)
		Return .T.
	EndIf

	// Se limpia la cache para leer los maestros ahora, con la cabecera ya
	// definitiva, y no lo que se hubiera leido al cargar el primer item.
	cxPrClav := ""

	axFact := PrFacts()

	For nxI := 1 To Len(axCpo)
		If Type("M->" + axCpo[nxI]) != "U"
			M->&(axCpo[nxI]) := PadR(PrLinea(axFact[nxI]), PrTamCpo(axCpo[nxI], 60))
		EndIf
	Next nxI

	If Type("M->C5_XDETPRC") != "U"

		cxMemo := "COMPOSICION DEL PRECIO - " + DToC(Date()) + " " + Time() + CRLF
		cxMemo += "Modelo: " + IIf(AllTrim(SuperGetMV("MV_XCALPRC", .F., "1")) == "2", ;
		                          "aditivo", "multiplicativo (cascada)") + CRLF
		cxMemo += "Tope de descuento acumulado: " + ;
		          AllTrim(Transform(SuperGetMV("MV_XMAXDES", .F., 99.99), "@E 999.99")) + "%" + CRLF + CRLF

		For nxI := 1 To Len(axFact)
			cxMemo += PadR(axFact[nxI][4], 20) + PrLinea(axFact[nxI]) + CRLF
		Next nxI

		// El tope y el precio dependen del precio base, que es por producto.
		// Se informa sobre el primer item cargado, que alcanza para saber si
		// el tope actuo y que factor lo provoco.
		axDet := PrPrimIt()

		If Len(axDet) > 0
			cxMemo += CRLF + "Sobre el primer item:" + CRLF
			cxMemo += "  precio de lista  " + AllTrim(Transform(axDet[1], "@E 999,999,999.999999")) + CRLF
			cxMemo += "  precio compuesto " + AllTrim(Transform(axDet[2], "@E 999,999,999.999999")) + CRLF
			cxMemo += "  descuento efectivo " + AllTrim(Transform(axDet[3], "@E 999.99")) + "%" + CRLF
			If !Empty(axDet[4])
				cxMemo += CRLF + "TOPE APLICADO. El descuento acumulado cruzo el tope en: " + ;
				          axDet[4] + CRLF
			EndIf
		EndIf

		M->C5_XDETPRC := cxMemo

	EndIf

Return .T.

//---------------------------------------------------------------------------
// PrLinea - El texto de un factor: "010 - 10,00% - Aumento".
//---------------------------------------------------------------------------
Static Function PrLinea(axFact)

	Local cxRet := ""

	If Empty(axFact[1]) .Or. axFact[2] == 0
		Return "sin efecto"
	EndIf

	cxRet := AllTrim(axFact[1]) + " - "
	cxRet += AllTrim(Transform(axFact[2], "@E 999.99")) + "% - "
	cxRet += IIf(axFact[3] == "2", "Descuento", "Aumento")

Return cxRet

//---------------------------------------------------------------------------
// PrPrimIt - Compone el precio del primer item vivo de la grilla, para poder
// mostrar en el memo un caso concreto con numeros.
//
// Devuelve {base, compuesto, descuento efectivo, factor que cruzo el tope} o
// un arreglo vacio si no hay items.
//---------------------------------------------------------------------------
Static Function PrPrimIt()

	Local nxProd := 0
	Local nxQtd  := 0
	Local nxI    := 0
	Local nxBase := 0
	Local axDet  := {}

	If Type("aCols") != "A" .Or. Type("aHeader") != "A"
		Return {}
	EndIf

	nxProd := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_PRODUTO"})
	nxQtd  := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_QTDVEN"})

	If nxProd == 0
		Return {}
	EndIf

	For nxI := 1 To Len(aCols)

		If GdDeleted(nxI) .Or. Empty(aCols[nxI][nxProd])
			Loop
		EndIf

		nxBase := MaTabPrVen(PrGetMem("C5_TABELA"), aCols[nxI][nxProd], ;
		                     IIf(nxQtd > 0, aCols[nxI][nxQtd], 0), ;
		                     PrGetMem("C5_CLIENTE"), PrGetMem("C5_LOJACLI"), ;
		                     PrMoeda(), PrEmis(), 1, .F.)

		axDet := U_PrCompo(nxBase)

		Return {nxBase, axDet[1], axDet[4], axDet[3]}

	Next nxI

Return {}

//---------------------------------------------------------------------------
// U_PrMaxDs - X3_VALID de C6_DESCONT.
//
// El descuento que el vendedor tipea se suma EN CASCADA al que ya viene
// incorporado al precio, asi que el control no puede ser una resta: un 60 ya
// incorporado y un 50 tipeado no dan 110 sino 80 de descuento efectivo.
//
// El maximo tipeable se despeja de esa misma cascada:
//
//     maxManual = 100 * ( 1 - (1 - tope/100) / (1 - compuesto/100) )
//
// Es UNO SOLO para todo el pedido, porque los cuatro factores son de cabecera
// y el porcentaje compuesto es el mismo en todas las lineas.
//
// El mensaje dice el maximo concreto de ESE pedido y el porcentaje ya
// compuesto, para que el vendedor sepa hasta donde puede llegar en lugar de
// probar a ciegas.
//---------------------------------------------------------------------------
User Function PrMaxDs()

	Local nxTope := SuperGetMV("MV_XMAXDES", .F., 99.99)
	Local nxComp := 0
	Local nxMax  := 0
	Local nxDesc := 0

	If !PrAplica(1)
		Return .T.
	EndIf

	If Type("M->C6_DESCONT") == "U"
		Return .T.
	EndIf

	nxDesc := M->C6_DESCONT

	If nxDesc <= 0
		Return .T.
	EndIf

	nxComp := PrDescIt()

	// El precio compuesto quedo por ENCIMA del de lista: no hay descuento
	// incorporado, asi que el tope se aplica tal cual al descuento tipeado.
	If nxComp < 0
		nxComp := 0
	EndIf

	If nxComp >= nxTope
		PrAvisa("El precio de este pedido ya trae " + ;
		        AllTrim(Transform(nxComp, "@E 999.99")) + "% de descuento por la " + ;
		        "composicion, que alcanza el tope de " + ;
		        AllTrim(Transform(nxTope, "@E 999.99")) + "%." + CRLF + ;
		        "No se puede cargar descuento adicional en este pedido.")
		Return .F.
	EndIf

	nxMax := 100 * (1 - (1 - nxTope / 100) / (1 - nxComp / 100))

	If nxDesc > nxMax
		PrAvisa("El precio ya trae " + AllTrim(Transform(nxComp, "@E 999.99")) + ;
		        "% de descuento por la composicion." + CRLF + ;
		        "El maximo que se puede cargar en este pedido es " + ;
		        AllTrim(Transform(nxMax, "@E 999.99")) + "%, para no pasar el tope de " + ;
		        AllTrim(Transform(nxTope, "@E 999.99")) + "%.")
		Return .F.
	EndIf

Return .T.

//---------------------------------------------------------------------------
// U_PrRegla - Control de la Regla de Descuento estandar. Se llama desde
// M410LIOK, la validacion de linea del Pedido de Venta.
//
// POR QUE HACE FALTA
//
// El descuento por producto de la Regla de Descuento estandar (ACO y ACP) lo
// asigna el estandar POR PROGRAMA, sobre el precio ya compuesto. Al asignarse
// por programa NO dispara el X3_VALID del campo, asi que U_PrMaxDs no lo ve.
//
// Los dos mecanismos conviven: la validacion cubre lo que el vendedor TIPEA, y
// esto cubre lo que trae la regla.
//
// QUE HACE
//
// Si la combinacion del descuento ya incorporado al precio con el de la regla
// supera MV_XMAXDES, el descuento estandar NO se aplica: C6_DESCONT y
// C6_VALDESC quedan en cero y el motivo queda registrado. Asi en los campos no
// queda nada cargado, que es el requisito.
//
// Devuelve siempre .T.: no rechaza la linea, la corrige.
//---------------------------------------------------------------------------
User Function PrRegla()

	Local nxPosDes := 0
	Local nxPosVlr := 0
	Local nxPosPrc := 0
	Local nxPosQtd := 0
	Local nxPosTot := 0
	Local nxTope   := SuperGetMV("MV_XMAXDES", .F., 99.99)
	Local nxComp   := 0
	Local nxRegla  := 0
	Local nxComb   := 0

	If !PrAplica(1)
		Return .T.
	EndIf

	If Type("aCols") != "A" .Or. Type("aHeader") != "A" .Or. Type("n") != "N"
		Return .T.
	EndIf

	nxPosDes := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_DESCONT"})
	nxPosVlr := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_VALDESC"})
	nxPosPrc := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_PRCVEN"})
	nxPosQtd := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_QTDVEN"})
	nxPosTot := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_VALOR"})

	If nxPosDes == 0
		Return .T.
	EndIf

	nxRegla := aCols[n][nxPosDes]

	If nxRegla <= 0
		Return .T.
	EndIf

	nxComp := PrDescIt()

	If nxComp < 0
		nxComp := 0
	EndIf

	// Descuento efectivo acumulado, no la suma aritmetica de los dos.
	nxComb := (1 - (1 - nxComp / 100) * (1 - nxRegla / 100)) * 100

	If nxComb <= nxTope
		Return .T.
	EndIf

	aCols[n][nxPosDes] := 0

	If nxPosVlr > 0
		aCols[n][nxPosVlr] := 0
	EndIf

	// El importe de la linea vuelve a ser precio por cantidad.
	If nxPosTot > 0 .And. nxPosPrc > 0 .And. nxPosQtd > 0
		aCols[n][nxPosTot] := a410Arred(aCols[n][nxPosPrc] * aCols[n][nxPosQtd], "C6_VALOR")
	EndIf

	PrAvisa("El descuento de la Regla de Descuento (" + ;
	        AllTrim(Transform(nxRegla, "@E 999.99")) + "%) combinado con el " + ;
	        AllTrim(Transform(nxComp, "@E 999.99")) + "% ya incorporado al precio " + ;
	        "daria " + AllTrim(Transform(nxComb, "@E 999.99")) + "% de descuento " + ;
	        "efectivo, por encima del tope de " + ;
	        AllTrim(Transform(nxTope, "@E 999.99")) + "%." + CRLF + ;
	        "No se aplica el descuento de la regla.")

Return .T.

//---------------------------------------------------------------------------
// PrDescIt - Descuento que la composicion ya incorporo al precio de la linea
// activa, en porcentaje.
//
// Se calcula sobre el producto de ESA linea, no sobre un promedio: el
// porcentaje compuesto es el mismo para todas -los cuatro factores son de
// cabecera- pero el precio base no, y componer sobre el precio real es lo que
// evita diferencias de redondeo entre el tope y lo que se cobro.
//---------------------------------------------------------------------------
Static Function PrDescIt()

	Local nxPosPrd := 0
	Local nxPosQtd := 0
	Local nxBase   := 0
	Local axDet    := {}

	If Type("aCols") != "A" .Or. Type("aHeader") != "A" .Or. Type("n") != "N"
		Return 0
	EndIf

	nxPosPrd := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_PRODUTO"})
	nxPosQtd := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_QTDVEN"})

	If nxPosPrd == 0 .Or. Empty(aCols[n][nxPosPrd])
		Return 0
	EndIf

	nxBase := MaTabPrVen(PrGetMem("C5_TABELA"), aCols[n][nxPosPrd], ;
	                     IIf(nxPosQtd > 0, aCols[n][nxPosQtd], 0), ;
	                     PrGetMem("C5_CLIENTE"), PrGetMem("C5_LOJACLI"), ;
	                     PrMoeda(), PrEmis(), 1, .F.)

	If nxBase <= 0
		Return 0
	EndIf

	axDet := U_PrCompo(nxBase)

Return axDet[4]

//---------------------------------------------------------------------------
// U_PrRecal - Recalcula el precio de los items ya cargados.
//
// SE ENGANCHA AL X3_VLDUSER DE C5_CONDPAG. Decision del usuario del 20/09/2026,
// con el mismo criterio que se uso en UNION: al cambiar la condicion de pago
// hay que recalcular, y punto.
//
// POR QUE NO ALCANZA CON EL ESTANDAR
//
// El estandar recalcula la tabla de precios cuando cambia algo de la cabecera,
// salvo que MV_PVRECAL este en .T., que DESHABILITA ese recalculo: A410ReCalc
// toma el precio que ya esta en la linea y no vuelve a llamar a A410Tabela, asi
// que este punto no se ejecuta y ningun precio se mueve.
//
// El parametro NO se toca: esta como esta por decision del ambiente, y darlo
// vuelta haria que CUALQUIER cambio de cabecera repise precios editados a mano,
// que es un efecto mucho mas ancho que este problema. La validacion es puntual
// y resuelve el caso concreto.
//
// Si MV_PVRECAL estuviera en .F., el estandar tambien recalcula y esta funcion
// rehace la misma cuenta: el resultado es el mismo, solo se trabaja dos veces.
// No hace falta condicionarla.
//
// Devuelve siempre .T. para poder encadenarse en un X3_VLDUSER sin bloquear.
//---------------------------------------------------------------------------
User Function PrRecal()

	Local axArea   := GetArea()
	Local nxI      := 0
	Local nxLineas := 0

	If Type("aCols") != "A" .Or. Type("aHeader") != "A" .Or. !PrAplica(1)
		RestArea(axArea)
		Return .T.
	EndIf

	// La cabecera cambio: la cache de los factores ya no sirve.
	cxPrClav := ""

	For nxI := 1 To Len(aCols)
		If U_PrLinea(nxI)
			nxLineas++
		EndIf
	Next nxI

	If Type("oGetDad") == "O"
		oGetDad:Refresh()
	EndIf

	PrLog("Recalculo de precios: " + cValToChar(nxLineas) + " lineas.")

	RestArea(axArea)

Return .T.

//---------------------------------------------------------------------------
// U_PrLinea - Pone el precio de UNA linea del aCols: busca la base en la
//             tabla de precios y le aplica la composicion.
//
// POR QUE EXISTE APARTE
//
//    Era el cuerpo del bucle de U_PrRecal. Se saco afuera el 07/12/2026 para
//    que la ventana del F3 del producto -U_ConEsPV- pueda pedir el precio
//    SOLO de las lineas que acaba de agregar.
//
//    Esa ventana arma la linea a mano en el aCols y dispara los gatillos del
//    SX7, pero NO corre la VALIDACION del campo, que es donde el estandar
//    busca el precio -a410Produto()-. El unico gatillo que pone precio es el
//    508, que copia B1_PRV1, y en TOTALPEC B1_PRV1 esta en cero en toda la
//    SB1: por eso el producto entraba sin precio.
//
//    Llamar a U_PrRecal() desde ahi hubiera servido igual, pero recalcula
//    TODO el pedido y de paso pone en cero los descuentos cargados a mano en
//    las lineas que ya estaban. Por eso va de a una linea.
//
// LA CACHE
//
//    No se toca cxPrClav. El que la limpia es U_PrRecal, porque a el lo llama
//    un cambio de cabecera; aca la cabecera es la misma y los factores siguen
//    valiendo.
//
//@param nxLin  numero de linea del aCols
//@return .T. si le puso precio
//---------------------------------------------------------------------------
User Function PrLinea(nxLin)

	Local axArea   := GetArea()
	Local nxPosPrd := 0
	Local nxPosQtd := 0
	Local nxPosUni := 0
	Local nxPosPrc := 0
	Local nxPosTot := 0
	Local nxPosDes := 0
	Local nxPosVld := 0
	Local nxLinAnt := 0
	Local nxBase   := 0
	Local axDet    := {}

	Default nxLin := 0

	If Type("aCols") != "A" .Or. Type("aHeader") != "A" .Or. !PrAplica(1)
		RestArea(axArea)
		Return .F.
	EndIf

	If nxLin < 1 .Or. nxLin > Len(aCols)
		RestArea(axArea)
		Return .F.
	EndIf

	nxPosPrd := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_PRODUTO"})
	nxPosQtd := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_QTDVEN"})
	nxPosUni := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_PRUNIT"})
	nxPosPrc := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_PRCVEN"})
	nxPosTot := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_VALOR"})
	nxPosDes := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_DESCONT"})
	nxPosVld := aScan(aHeader, {|x| AllTrim(Upper(x[2])) == "C6_VALDESC"})

	If nxPosPrd == 0 .Or. nxPosUni == 0 .Or. nxPosPrc == 0
		RestArea(axArea)
		Return .F.
	EndIf

	If GdDeleted(nxLin) .Or. Empty(aCols[nxLin][nxPosPrd])
		RestArea(axArea)
		Return .F.
	EndIf

	nxBase := MaTabPrVen(PrGetMem("C5_TABELA"), aCols[nxLin][nxPosPrd], ;
	                     IIf(nxPosQtd > 0, aCols[nxLin][nxPosQtd], 0), ;
	                     PrGetMem("C5_CLIENTE"), PrGetMem("C5_LOJACLI"), ;
	                     PrMoeda(), PrEmis(), 1, .F.)

	If nxBase <= 0
		RestArea(axArea)
		Return .F.
	EndIf

	axDet := U_PrCompo(nxBase)

	If axDet[1] <= 0
		RestArea(axArea)
		Return .F.
	EndIf

	// Un descuento cargado a mano se penso sobre el precio anterior: si la
	// base cambia, ese porcentaje ya no representa lo que el vendedor
	// decidio, y ademas puede pasar a violar el tope.
	If nxPosDes > 0
		aCols[nxLin][nxPosDes] := 0
	EndIf
	If nxPosVld > 0
		aCols[nxLin][nxPosVld] := 0
	EndIf

	aCols[nxLin][nxPosUni] := axDet[1]
	aCols[nxLin][nxPosPrc] := a410Arred(axDet[1], "C6_PRCVEN")

	If nxPosTot > 0 .And. nxPosQtd > 0
		aCols[nxLin][nxPosTot] := a410Arred(aCols[nxLin][nxPosQtd] * aCols[nxLin][nxPosPrc], "C6_VALOR")
	EndIf

	// La linea activa se guarda y se restaura: los gatillos leen M->C6_* de la
	// linea que indica n, no del indice que nos pasaron. Es el mismo cuidado
	// que toma el estandar en A410ReCalc.
	If Type("n") == "N"
		nxLinAnt := n
		n := nxLin
	EndIf

	// Los campos que cuelgan de C6_PRUNIT por gatillo del SX7 no se disparan
	// al escribir en aCols por programa. Se dispara la cadena a mano para que
	// no queden mostrando el precio anterior.
	RunTrigger(2, nxLin, Nil, , "C6_PRUNIT")

	If Type("n") == "N" .And. nxLinAnt > 0
		n := nxLinAnt
	EndIf

	RestArea(axArea)

Return .T.

//---------------------------------------------------------------------------
// U_PrecPV - Diagnostico de la instalacion del precio.
//
// NO TOCA NADA. Se corre antes de encender el parametro, y otra vez en
// produccion, para no descubrir en el pedido lo que se puede saber de antes.
//---------------------------------------------------------------------------
User Function PrecPV()

	Local cxTxt := ""
	Local cxPar := ""
	Local cxQry := ""

	cxTxt := "DIAGNOSTICO DE LA COMPOSICION DEL PRECIO - " + DToC(Date()) + " " + Time() + CRLF
	cxTxt += Replicate("-", 62) + CRLF + CRLF

	// ---- Parametros ----
	cxPar := AllTrim(SuperGetMV("MV_XPRCCOM", .F., "***"))
	cxTxt += "MV_XPRCCOM  : " + cxPar + ;
	         IIf(cxPar == "S", "  (composicion ACTIVA)", ;
	             IIf(cxPar == "***", "  NO EXISTE - el precio no se compone", "  (apagado)")) + CRLF

	cxPar := AllTrim(SuperGetMV("MV_XCALPRC", .F., "***"))
	cxTxt += "MV_XCALPRC  : " + cxPar + ;
	         IIf(cxPar == "2", "  (aditivo)", "  (multiplicativo, en cascada)") + CRLF

	cxTxt += "MV_XMAXDES  : " + ;
	         AllTrim(Transform(SuperGetMV("MV_XMAXDES", .F., 99.99), "@E 999.99")) + "%" + CRLF

	// Informativo. La validacion U_PrRecal() va SIEMPRE en el X3_VLDUSER de
	// C5_CONDPAG; el parametro solo explica si ademas el estandar recalcula.
	cxTxt += "MV_PVRECAL  : " + ;
	         IIf(GetNewPar("MV_PVRECAL", .F.), ".T.  ->  el estandar NO recalcula al cambiar la cabecera." + ;
	                                           CRLF + "              El recalculo lo hace U_PrRecal() desde C5_CONDPAG.", ;
	                                           ".F.  ->  el estandar tambien recalcula. U_PrRecal() rehace la misma" + ;
	                                           CRLF + "              cuenta: mismo resultado, solo trabaja dos veces.") + CRLF + CRLF

	// ---- Maestros ----
	cxTxt += "Maestros de la composicion" + CRLF
	cxTxt += "  ZAA canales   : " + PrCuenta("ZAA") + CRLF
	cxTxt += "  ZAB jerarquias: " + PrCuenta("ZAB") + CRLF
	cxTxt += "  ZAC categorias: " + PrCuenta("ZAC") + CRLF + CRLF

	// ---- Datos que faltan ----
	cxTxt += "Datos sin cargar (no bloquean, pero el precio no es el esperado)" + CRLF

	cxQry := "SELECT COUNT(*) AS N FROM " + RetSqlName("SA1") + " SA1 "
	cxQry += " WHERE SA1.D_E_L_E_T_ = ' ' AND A1_MSBLQL <> '1' AND RTRIM(A1_XJERARQ) = ''"
	cxTxt += "  clientes sin jerarquia : " + cValToChar(PrConta(cxQry)) + CRLF

	cxQry := "SELECT COUNT(*) AS N FROM " + RetSqlName("SA1") + " SA1 "
	cxQry += " WHERE SA1.D_E_L_E_T_ = ' ' AND A1_MSBLQL <> '1' AND RTRIM(A1_XCATCR) = ''"
	cxTxt += "  clientes sin categoria : " + cValToChar(PrConta(cxQry)) + CRLF

	cxQry := "SELECT COUNT(*) AS N FROM " + RetSqlName("SA3") + " SA3 "
	cxQry += " WHERE SA3.D_E_L_E_T_ = ' ' AND A3_MSBLQL <> '1' AND RTRIM(A3_XCANAL) = ''"
	cxTxt += "  vendedores sin canal   : " + cValToChar(PrConta(cxQry)) + CRLF

	cxQry := "SELECT COUNT(*) AS N FROM " + RetSqlName("SE4") + " SE4 "
	cxQry += " WHERE SE4.D_E_L_E_T_ = ' ' AND (E4_XPERC IS NULL OR E4_XPERC = 0)"
	cxTxt += "  condiciones sin %      : " + cValToChar(PrConta(cxQry)) + CRLF + CRLF

	// ---- Listas de precio activas ----
	//
	// La premisa central del bloque: el cliente tiene que apuntar a la lista
	// BASE, sin ninguno de los cuatro factores ya incorporado. Si sigue
	// apuntando a una lista que nacio con el descuento de su jerarquia, el
	// ajuste se aplica dos veces.
	cxQry := "SELECT COUNT(DISTINCT RTRIM(A1_TABELA)) AS N FROM " + RetSqlName("SA1") + " SA1 "
	cxQry += " WHERE SA1.D_E_L_E_T_ = ' ' AND A1_MSBLQL <> '1' AND RTRIM(A1_TABELA) <> ''"
	cxTxt += "Listas de precio distintas en uso por los clientes: " + ;
	         cValToChar(PrConta(cxQry)) + CRLF
	cxTxt += "  (tendria que ser 1: la lista base)" + CRLF

	PrLog(cxTxt)

	If !IsBlind()
		Aviso("Diagnostico del Precio", cxTxt + CRLF + ;
		      "Tambien quedo en \system\PRFL_LOG.txt", {"Ok"}, 3)
	EndIf

Return .T.

//---------------------------------------------------------------------------
// Auxiliares
//---------------------------------------------------------------------------

// Lectura segura de una variable M-> de la enchoice del pedido.
Static Function PrGetMem(cxVar)
	Local uxVal := GetMemVar(cxVar)
Return IIf(ValType(uxVal) == "C", uxVal, "")

Static Function PrMoeda()
	Local uxVal := GetMemVar("C5_MOEDA")
Return IIf(ValType(uxVal) == "N", uxVal, 1)

Static Function PrEmis()
	Local uxVal := GetMemVar("C5_EMISSAO")
Return IIf(ValType(uxVal) == "D" .And. !Empty(uxVal), uxVal, dDataBase)

// Tamano de un campo, con default. Con ValType de por medio: si el campo no
// existiera, TamSX3 devuelve algo que no es array y el [1] reventaria adentro
// del pedido.
Static Function PrTamCpo(cxCampo, nxDef)
	Local axTam := TamSX3(cxCampo)
	If ValType(axTam) == "A" .And. Len(axTam) >= 1 .And. ValType(axTam[1]) == "N"
		Return axTam[1]
	EndIf
Return nxDef

// Texto corto de los cuatro factores, para el log.
Static Function PrTexto(axFact)
	Local cxRet := ""
	Local nxI   := 0
	For nxI := 1 To Len(axFact)
		If axFact[nxI][2] != 0
			cxRet += IIf(Empty(cxRet), "", " ") + AllTrim(axFact[nxI][4]) + " " + ;
			         IIf(axFact[nxI][3] == "2", "-", "+") + ;
			         AllTrim(Transform(axFact[nxI][2], "@E 999.99")) + "%"
		EndIf
	Next nxI
Return IIf(Empty(cxRet), "sin factores", cxRet)

// Cuantos registros tiene un maestro, como texto listo para el aviso.
Static Function PrCuenta(cxAlias)
	Local axArea := GetArea()
	Local nxCnt  := 0
	If Select(cxAlias) == 0 .And. !ChkFile(cxAlias)
		Return "la tabla NO EXISTE"
	EndIf
	(cxAlias)->(dbSetOrder(1))
	(cxAlias)->(dbGoTop())
	While !(cxAlias)->(Eof())
		nxCnt++
		(cxAlias)->(dbSkip())
	End
	RestArea(axArea)
Return cValToChar(nxCnt) + " registros"

// Devuelve el COUNT de una consulta que trae una sola columna llamada N.
Static Function PrConta(cxQry)
	Local nxRet := 0
	If Select("QPRDIAG") > 0
		QPRDIAG->(dbCloseArea())
	EndIf
	dbUseArea(.T., "TOPCONN", TCGenQry(,, cxQry), "QPRDIAG", .F., .T.)
	nxRet := QPRDIAG->N
	QPRDIAG->(dbCloseArea())
Return nxRet

// Aviso al vendedor. En ejecucion automatica no hay nadie para cerrarlo: ahi
// solo se deja escrito.
Static Function PrAvisa(cxTexto)
	PrLog(cxTexto)
	If !IsBlind()
		Aviso("Composicion del Precio", cxTexto, {"Ok"}, 2)
	EndIf
Return NIL

// Log, en el mismo archivo que usan las demas rutinas del desarrollo.
Static Function PrLog(cxTexto)

	Local cxArq := "\system\PRFL_LOG.txt"
	Local cxLin := ""
	Local nxHdl := 0

	cxLin := DToC(Date()) + " " + Time() + "  PRECIO  " + ;
	         AllTrim(cUserName) + "  " + cxTexto + CRLF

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