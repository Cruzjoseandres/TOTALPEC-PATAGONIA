#Include 'Protheus.ch'
#Include 'ParmType.ch'

/*
=============================================================================
=== Programa = FLETEPV = Autor = ERICK ETCHEVERRY = Fecha = 18/09/2026    ===
=============================================================================
=== Desc.    = Motor del Flete por Peso. Bloque 2 de la MIT044 de         ===
===          = TOTALPEC (Composicion de Precio y Flete).                  ===
===          =                                                            ===
===          = El flete deja de meterse DENTRO del precio del item y pasa ===
===          = a ser un concepto aparte:                                  ===
===          =                                                            ===
===          =   tarifa    C5_XFRETE  = Z21_PRECO de camion+ruta+distancia===
===          =   peso item C6_XPESO   = B1_XPESO x C6_QTDVEN              ===
===          =   flete item C6_XVLFRE = C6_XPESO x C5_XFRETE              ===
===          =   cabecera  C5_PBRUTO  = suma de C6_XPESO                  ===
===          =   cabecera  C5_FRETE   = suma de C6_XVLFRE                 ===
===          =                                                            ===
===          = C6_PRUNIT y C6_PRCVEN NO SE TOCAN. Esa es toda la          ===
===          = diferencia con el modelo anterior.                         ===
=============================================================================
=== Funciones                                                             ===
===          = U_FletePV()  Diagnostico de la instalacion. Se corre a     ===
===          =              mano, sin parametros, antes de probar.        ===
===          = U_FlRecal()  Recalculo completo del pedido. Es el corazon. ===
===          = U_FlManu()   X3_VALID de C5_XCAMION: marca la eleccion     ===
===          =              manual y recalcula.                           ===
===          = U_FlTarif()  Tarifa de la Z21 para camion+ruta+distancia.  ===
===          = U_FlPeso()   Peso de una linea.                            ===
===          = C5_XFLEMOD decide por que peso se cobra: "1" el real,      ===
===          = "2" el tope del camion. Es un campo del PEDIDO: nace       ===
===          = en "2" y se cambia mientras se carga. No hay parametro:     ===
===          = ver FlModo() y la seccion 3b de FlRecCab().                 ===
===          = C5_TPFRETE se marca en "C" (MV_XFLETPO): sin eso el        ===
===          = estandar NO pasa el flete a F2_FRETE. Ver FlTpFre().       ===
===          = El flete del PIE del pedido vive aparte, en FLRODAP.prw +  ===
===          = el PE MT410ROD. FlRecCab() lo llama al final para que el   ===
===          = pie se mueva en el acto.                                   ===
===          = U_FlVlFre()  Disparador del item: recalcula la cabecera  ===
===          =              y devuelve el flete de la linea.            ===
===          = U_FlCamio()  Que camion de la ZAD atiende un peso dado. Si ===
===          = cae en un hueco sube al siguiente que lo aguanta; si       ===
===          =              el peso supera TODOS los rangos devuelve el   ===
===          =              mas grande, y FlRecCab avisa.                 ===
=============================================================================
=== Alcance  = SOLO Pedido de Venta (MATA410), solo venta normal          ===
===          = (C5_TIPO = "N") y NUNCA el segundo pedido que arma la      ===
===          = venta futura. Ver FlActiv() al final del fuente.           ===
===          =                                                            ===
===          = Si el cliente RETIRA EN ALMACEN -C5_XRECALM = 2- la tarifa ===
===          = queda en cero y el pedido no lleva flete. El peso se       ===
===          = calcula igual. Ver FlRetira().                             ===
===          =                                                            ===
=== Moneda   = La tarifa de la Z21 esta en BOLIVIANOS. Se convierte a la   ===
===          = moneda del pedido UNA VEZ, al leerla, y se redondea a 2     ===
===          = decimales igual que la cabecera. Todo lo que se ve queda    ===
===          = en esa moneda y cierra entre si: tarifa, flete por linea    ===
===          = y cabecera. Ver la seccion 3 de FlRecCab().                 ===
=============================================================================
=== Uso      = Compilar DESPUES de U_InsPrFl(), U_CriaTbPF() y            ===
===          = U_CargPrFl(): las tablas y los campos tienen que existir.  ===
===          =                                                            ===
===          = Los enganches con la pantalla NO viajan en el RPO. Hay que ===
===          = cargarlos en el diccionario (X3_VALID y SX7), y estan      ===
===          = listados uno por uno en el documento de Desarrollo.        ===
===          =                                                            ===
===          = Nada de esto corre mientras MV_XFLECOM no este en "S".     ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=============================================================================
*/

// Ultimo pedido en el que ya avisamos que el peso no cae en ningun rango de
// la ZAD. Sin esto el aviso sale una vez por linea cargada, que es una vez
// de mas para un dato que el vendedor ya leyo.
Static cxAviPed := ""
Static cxAviTar := ""

// FACTOR DEL MODO DE COBRO. Vale 1 cuando el flete se cobra por el peso real,
// que es como nacio el desarrollo. Con C5_XFLEMOD en "2" -camion completo- pasa
// a ser tope_del_camion / peso_real, y es lo que convierte el flete de cada
// linea en su PARTE del viaje en vez de su peso por la tarifa.
//
// Lo escribe FlRecCab en cada recalculo y lo lee FlVlLin. Va en un Static y no
// se pasa por parametro porque FlVlLin tambien la llama el disparador del item,
// que no tiene de donde sacarlo. El orden esta garantizado: U_FlVlFre corre
// FlRecCab ANTES de FlVlLin, asi que el factor siempre esta fresco.
Static nxFlFact := 1

//-----------------------------------------------------------------------------
// U_FletePV - Diagnostico de la instalacion del flete.
//
// NO TOCA NADA. Solo mira y cuenta. Se corre antes de la primera prueba, y
// otra vez en produccion antes de encender el parametro, para no descubrir en
// el pedido lo que se puede saber de antemano:
//
//   - si el parametro existe y como esta
//   - si las tablas de logistica existen y tienen datos
//   - si los rangos de peso de la ZAD se solapan o dejan huecos
//   - que combinaciones de camion+ruta+distancia le faltan a la Z21
//   - si los campos del pedido estan en el tamano nuevo
//   - cuantos productos activos no tienen peso cargado
//
// Va sin parametros a proposito: el usuario corre las rutinas con
// TOTALPEC PASAR\UTIL\ejecfonte.prw, que arma U_<nombre>() y no pasa
// argumentos.
//-----------------------------------------------------------------------------
User Function FletePV()

	Local cxTxt  := ""
	Local cxPar  := ""
	Local nxI    := 0
	Local nxJ    := 0
	Local nxK    := 0
	Local nxSinP := 0
	Local axCam  := {}
	Local axRut  := {}
	Local axDis  := {}
	Local axZad  := {}
	Local cxSolap := ""
	Local cxHueco := ""
	Local cxDetal := ""
	Local nxPosib := 0
	Local nxTiene := 0
	Local nxFalta := 0
	Local cxQry  := ""

	cxTxt := "DIAGNOSTICO DEL FLETE POR PESO - " + DToC(Date()) + " " + Time() + CRLF
	cxTxt += Replicate("-", 62) + CRLF + CRLF

	// ---- 1) Parametro ----
	cxPar := AllTrim(SuperGetMV("MV_XFLECOM", .F., "***"))
	If cxPar == "***"
		cxTxt += "MV_XFLECOM      : NO EXISTE. El flete no se calcula." + CRLF
	Else
		cxTxt += "MV_XFLECOM      : " + cxPar + ;
		         IIf(cxPar == "S", "  (flete ACTIVO)", "  (flete apagado)") + CRLF
	EndIf

	cxPar := AllTrim(SuperGetMV("MV_XFLETPO", .F., "***"))
	If cxPar == "***"
		cxTxt += "MV_XFLETPO      : NO EXISTE. Se usa C (CIF)." + CRLF
	Else
		cxTxt += "MV_XFLETPO      : " + cxPar + CRLF
	EndIf

	cxTxt += CRLF

	// ---- 2) Tablas ----
	cxTxt += "Maestros de logistica" + CRLF
	cxTxt += "  ZAD camiones  : " + FlCuenta("ZAD") + CRLF
	cxTxt += "  ZAE rutas     : " + FlCuenta("ZAE") + CRLF
	cxTxt += "  ZAF distancias: " + FlCuenta("ZAF") + CRLF
	cxTxt += "  Z21 tarifas   : " + FlCuenta("Z21") + CRLF + CRLF

	// ---- 3) Rangos de la ZAD: solapamiento y huecos ----
	If Select("ZAD") > 0 .Or. ChkFile("ZAD")

		ZAD->(dbSetOrder(1))
		ZAD->(dbGoTop())
		While !ZAD->(Eof())
			If ZAD->ZAD_FILIAL == xFilial("ZAD")
				AAdd(axZad, {ZAD->ZAD_CODIGO, ZAD->ZAD_PESOIN, ZAD->ZAD_PESOFI, ZAD->ZAD_DESC})
			EndIf
			ZAD->(dbSkip())
		End

		cxTxt += "Rangos de peso de la ZAD (en kilos)" + CRLF
		For nxI := 1 To Len(axZad)
			cxTxt += "  " + axZad[nxI][1] + "  " + ;
			         Transform(axZad[nxI][2], "@E 999,999,999.999") + "  a  " + ;
			         Transform(axZad[nxI][3], "@E 999,999,999.999") + "  " + ;
			         AllTrim(axZad[nxI][4]) + CRLF
		Next nxI

		// Solapamiento: dos rangos que comparten aunque sea un kilo hacen que el
		// camion elegido dependa del orden de lectura, y eso no es un criterio.
		For nxI := 1 To Len(axZad)
			For nxJ := nxI + 1 To Len(axZad)
				If axZad[nxI][2] <= axZad[nxJ][3] .And. axZad[nxJ][2] <= axZad[nxI][3]
					cxSolap += "  " + axZad[nxI][1] + " se solapa con " + axZad[nxJ][1] + CRLF
				EndIf
			Next nxJ
		Next nxI

		If Empty(cxSolap)
			cxTxt += "  Sin solapamientos." + CRLF
		Else
			cxTxt += "  ATENCION - rangos solapados:" + CRLF + cxSolap
		EndIf

		// HUECOS. Un peso que cae entre dos rangos no encuentra camion, el
		// pedido se queda con el que tenga -que puede ser mucho mas chico- y
		// ahi el flete sale de una tarifa que no corresponde. Peor todavia con
		// C5_XFLEMOD en 2: el tope de ese camion chico queda POR DEBAJO del
		// peso real, no se aplica, y el modo "camion completo" parece roto
		// cuando en realidad le falta el maestro.
		aSort(axZad,,, { |x, y| x[2] < y[2] })

		For nxI := 1 To Len(axZad) - 1
			If axZad[nxI + 1][2] > axZad[nxI][3] + 0.001
				cxHueco += "  entre " + ;
				           Transform(axZad[nxI][3], "@E 999,999,999.999") + "  y  " + ;
				           Transform(axZad[nxI + 1][2], "@E 999,999,999.999") + ;
				           "   (despues de " + axZad[nxI][1] + ", antes de " + ;
				           axZad[nxI + 1][1] + ")" + CRLF
			EndIf
		Next nxI

		If Empty(cxHueco)
			cxTxt += "  Sin huecos: los rangos cubren todo." + CRLF
		Else
			cxTxt += "  ATENCION - pesos que no cubre ningun camion:" + CRLF + cxHueco
		EndIf

		cxTxt += CRLF

	EndIf

	// ---- 4) Cobertura de tarifas de la Z21 ----
	//
	// Una combinacion sin tarifa devuelve cero y el pedido queda sin flete
	// calculado sin que nadie se entere.
	//
	// EL RESUMEN POR CAMION VA PRIMERO, y no es cosmetica: el detalle completo
	// puede pasar las cien lineas, y en una pantalla de cien lineas no se ve
	// nada. Lo que hay que ver de un vistazo es el camion que tiene CERO
	// tarifas, porque deja sin flete a TODO pedido que caiga en su rango de
	// peso. Y desde que el peso en un hueco sube al siguiente camion, son
	// justamente los camiones grandes -los que menos cargados estan- los que
	// el sistema elige solo.
	axCam := FlCodigo("ZAD")
	axRut := FlCodigo("ZAE")
	axDis := FlCodigo("ZAF")

	cxTxt += "Tarifas de la Z21, por camion" + CRLF

	If Len(axCam) > 0 .And. Len(axRut) > 0 .And. Len(axDis) > 0

		nxPosib := Len(axRut) * Len(axDis)

		For nxI := 1 To Len(axCam)

			nxTiene := 0

			For nxJ := 1 To Len(axRut)
				For nxK := 1 To Len(axDis)

					If U_FlTarif(axCam[nxI], axRut[nxJ], axDis[nxK]) > 0
						nxTiene++
					Else
						nxFalta++
						// El detalle se corta a 30: pasado eso el problema ya
						// no es cual falta, es que falta casi todo.
						If nxFalta <= 30
							cxDetal += "  falta  " + axCam[nxI] + " / " + ;
							           axRut[nxJ] + " / " + axDis[nxK] + CRLF
						EndIf
					EndIf

				Next nxK
			Next nxJ

			cxTxt += "  " + axCam[nxI] + "  " + ;
			         PadL(cValToChar(nxTiene), 3) + " de " + ;
			         PadL(cValToChar(nxPosib), 3) + ;
			         IIf(nxTiene == 0, "   SIN NINGUNA TARIFA", "") + CRLF

		Next nxI

		cxTxt += CRLF + "Combinaciones sin tarifa: " + cValToChar(nxFalta) + CRLF

		If nxFalta > 0
			cxTxt += cxDetal
			If nxFalta > 30
				cxTxt += "  ... y " + cValToChar(nxFalta - 30) + " mas." + CRLF + ;
				         "  La lista completa, en la consulta D4 de " + ;
				         "PRFL_DIAGNOSTICO.sql." + CRLF
			EndIf
		EndIf

	Else
		cxTxt += "  No se puede evaluar: algun maestro esta vacio." + CRLF
	EndIf
	cxTxt += CRLF

	// ---- 5) Campos del diccionario ----
	cxTxt += "Campos del pedido" + CRLF
	cxTxt += "  C5_XCAMION  tam " + cValToChar(FlTam("C5_XCAMION")) + CRLF
	cxTxt += "  C5_XRUTAFL  tam " + cValToChar(FlTam("C5_XRUTAFL")) + CRLF
	cxTxt += "  C5_XDISTFL  tam " + cValToChar(FlTam("C5_XDISTFL")) + CRLF
	cxTxt += "  C6_XPESO    tam " + cValToChar(FlTam("C6_XPESO"))   + CRLF
	cxTxt += "  C6_XVLFRE   tam " + cValToChar(FlTam("C6_XVLFRE"))  + CRLF
	cxTxt += "  C5_XCAMMAN  tam " + cValToChar(FlTam("C5_XCAMMAN")) + CRLF
	cxTxt += "  C5_XFLEMOD  tam " + cValToChar(FlTam("C5_XFLEMOD")) + ;
	         IIf(FlTam("C5_XFLEMOD") == 0, "  (NO EXISTE: se cobra por peso real)", ;
	                                       "  (modo de cobro del pedido)") + CRLF + CRLF

	// ---- 6) Productos sin peso ----
	//
	// Un producto sin B1_XPESO aporta cero al peso de la linea y por lo tanto
	// cero al flete. No es un error del programa, es un dato que falta.
	cxQry := "SELECT COUNT(*) AS N FROM " + RetSqlName("SB1") + " SB1 "
	cxQry += " WHERE SB1.D_E_L_E_T_ = ' ' AND B1_MSBLQL <> '1' "
	cxQry += "   AND (B1_XPESO IS NULL OR B1_XPESO = 0)"

	If Select("QFLDIAG") > 0
		QFLDIAG->(dbCloseArea())
	EndIf
	dbUseArea(.T., "TOPCONN", TCGenQry(,, cxQry), "QFLDIAG", .F., .T.)
	nxSinP := QFLDIAG->N
	QFLDIAG->(dbCloseArea())

	cxTxt += "Productos activos sin peso en B1_XPESO: " + cValToChar(nxSinP) + CRLF

	FlLog(cxTxt)

	If !IsBlind()
		Aviso("Diagnostico del Flete", cxTxt + CRLF + ;
		      "Tambien quedo en \system\PRFL_LOG.txt", {"Ok"}, 3)
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// U_FlDicc - Deja el diccionario del flete como tiene que estar.
//
// POR QUE NO ESTA DENTRO DE U_InsPrFl()
//
// Porque escribe validaciones que llaman a U_FlManu(), U_FlRecal() y
// U_FlCliEn(). Si el instalador las grabara, entre que corre el instalador y
// que se compila este fuente el pedido quedaria tocando campos cuya validacion
// apunta a funciones que todavia no existen: "function not found" al informar
// el cliente, y nadie puede cargar un pedido.
//
// Por eso va aparte y se corre DESPUES de compilar. El orden completo es:
//
//   1. U_InsPrFl()   tablas, campos, indices y parametros
//   2. U_CriaTbPF()  tablas fisicas
//   3. U_CargPrFl()  datos de los maestros de logistica
//   4. compilar      FLETEPV, M410ACDL, M410LDEL
//   5. U_FlDicc()    <- esto
//
// QUE HACE
//
//   - crea MV_XFLECOM en "N" si no existe
//   - deja las seis validaciones -tres X3_VALID y tres X3_VLDUSER-
//   - vacia el X3_WHEN de los tres campos de logistica y pone ".F." en los
//     tres campos calculados de la cabecera
//   - da de baja los ocho disparadores de cabecera de la primera version
//   - crea los cuatro disparadores del item
//
// Es idempotente: lo que ya este como corresponde se saltea y se informa. Se
// puede volver a correr sin romper nada.
//
// Todo lo que toca queda en \system\PRFL_LOG.txt con el valor anterior, que es
// lo unico que despues permite volver atras.
//-----------------------------------------------------------------------------
User Function FlDicc()

	Local cxEnter := Chr(13) + Chr(10)
	Local nxPar   := 0
	Local nxVal   := 0
	Local nxWhe   := 0
	Local nxBaj   := 0
	Local nxTri   := 0
	Local nxTit   := 0
	Local cxAvi   := ""

	If !MsgYesNo("Se va a dejar el diccionario del flete como corresponde:" + cxEnter + cxEnter + ;
	             "   - parametro MV_XFLECOM, en N si no existe" + cxEnter + ;
	             "   - parametro MV_XFLETPO, en C si no existe" + cxEnter + ;
	             "   - campo C5_XFLEMOD: combo, default 2 (camion) y recalculo" + cxEnter + ;
	             "   - 8 validaciones de cabecera (4 X3_VALID y 4 X3_VLDUSER)" + cxEnter + ;
	             "   - 3 validaciones mas en la grilla, ENCADENADAS" + cxEnter + ;
	             "   - 7 X3_WHEN (camion y modo de cobro, solo al INCLUIR)" + cxEnter + ;
	             "   - los textos de C5_XRUTAFL: Local Entreg" + cxEnter + ;
	             "   - BAJA de 8 disparadores de cabecera de la primera version" + cxEnter + ;
	             "   - ALTA de 4 disparadores en el item" + cxEnter + cxEnter + ;
	             "Ademas REVISA dos cosas que no se tocan solas y avisa:" + cxEnter + ;
	             "   - MV_FRETMOE, que tiene que estar en N" + cxEnter + ;
	             "   - que C5_TPFRETE se pueda usar" + cxEnter + cxEnter + ;
	             "ESTE FUENTE TIENE QUE ESTAR COMPILADO: las validaciones llaman" + cxEnter + ;
	             "a U_FlManu, U_FlRecal, U_FlCliEn y U_FlRodPV." + cxEnter + cxEnter + ;
	             "El valor anterior de cada cosa queda en \system\PRFL_LOG.txt." + cxEnter + cxEnter + ;
	             "Confirma?", "Diccionario del Flete")
		Return .T.
	EndIf

	FlLog("--- U_FlDicc: arranca ---")

	nxPar := FlDicPar()
	nxVal := FlDicVal()
	nxWhe := FlDicWhe()
	nxTit := FlDicTit()
	nxBaj := FlDicBaj()
	nxTri := FlDicTri()
	cxAvi := FlDicChk()

	FlLog("--- U_FlDicc: parametro " + cValToChar(nxPar) + ;
	      "  validaciones " + cValToChar(nxVal) + ;
	      "  when " + cValToChar(nxWhe) + ;
	      "  textos " + cValToChar(nxTit) + ;
	      "  bajas " + cValToChar(nxBaj) + ;
	      "  disparadores " + cValToChar(nxTri) + " ---")

	If !IsBlind()
		Aviso("Diccionario del Flete", ;
		      "Parametro creado  : " + cValToChar(nxPar) + cxEnter + ;
		      "Validaciones      : " + cValToChar(nxVal) + cxEnter + ;
		      "X3_WHEN           : " + cValToChar(nxWhe) + cxEnter + ;
		      "Textos de campos  : " + cValToChar(nxTit) + cxEnter + ;
		      "Disparadores baja : " + cValToChar(nxBaj) + cxEnter + ;
		      "Disparadores alta : " + cValToChar(nxTri) + cxEnter + cxEnter + ;
		      "Un cero quiere decir que ya estaba, no que fallo." + cxEnter + ;
		      IIf(Empty(cxAvi), "", cxEnter + "REVISAR:" + cxEnter + cxAvi) + cxEnter + ;
		      "HAY QUE SALIR DEL SISTEMA Y VOLVER A ENTRAR: el diccionario" + cxEnter + ;
		      "queda en memoria hasta reconectar." + cxEnter + cxEnter + ;
		      "El detalle esta en \system\PRFL_LOG.txt", {"Ok"}, 3)
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// FlDicChk - Revisa lo que NO se puede cambiar solo, y avisa.
//
// Las dos cosas de aca son del ESTANDAR. Tocarlas desde una rutina nuestra
// seria cambiarle el comportamiento a otros procesos sin que nadie se entere,
// asi que se MIRAN y se INFORMAN. La decision es de quien lee el aviso.
//
// 1) MV_FRETMOE. Con "S" y el pedido en moneda > 1, el estandar convierte
//    C5_FRETE de moneda 1 a la del pedido antes de pasarlo a la factura
//    (mata468n.prx:6406), porque da por sentado que esta guardado en moneda
//    LOCAL. Nosotros lo guardamos YA en la moneda del pedido, asi que con "S"
//    se convertiria DOS VECES y la factura saldria con el flete dividido de
//    nuevo por la cotizacion.
//
//    NO se cambia solo porque el mismo parametro gobierna tambien al SEGURO y
//    a los GASTOS: alcanza con que otro desarrollo dependa de eso para romper
//    algo que hoy funciona.
//
// 2) C5_TPFRETE. Si el campo no existe, FlTpFre() no puede marcarlo y el
//    estandar descarta el flete al facturar. Se avisa, que es lo unico
//    razonable: crear un campo del estandar que falta no es trabajo de esto.
//
//    Que el campo EXISTA en la SX3 no garantiza que el memvar M->C5_TPFRETE
//    exista en la pantalla del pedido; eso depende de que este en alguna
//    solapa. Es lo que no se puede verificar desde aca, y por eso el aviso
//    dice que se confirme facturando.
//-----------------------------------------------------------------------------
Static Function FlDicChk()

	Local axArea := GetArea()
	Local cxRet  := ""
	Local cxEnt  := Chr(13) + Chr(10)
	Local cxMoe  := ""

	cxMoe := Upper(AllTrim(SuperGetMV("MV_FRETMOE", .F., "N")))

	If cxMoe == "S"
		cxRet += "  MV_FRETMOE esta en S. Con el pedido en moneda > 1 el flete" + cxEnt + ;
		         "  se convierte DOS VECES y la factura sale de menos." + cxEnt
		FlLog("REVISAR: MV_FRETMOE = S. El estandar volveria a convertir C5_FRETE " + ;
		      "a la moneda del pedido (mata468n.prx:6406), y nosotros ya lo guardamos " + ;
		      "convertido. NO se cambia desde aca porque el mismo parametro gobierna " + ;
		      "el seguro y los gastos.")
	Else
		FlLog("MV_FRETMOE = " + cxMoe + ". Correcto: el estandar no vuelve a convertir.")
	EndIf

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If !SX3->(dbSeek(PadR("C5_TPFRETE", Len(SX3->X3_CAMPO))))
		cxRet += "  No existe C5_TPFRETE. Sin ese campo el estandar NO pasa el" + cxEnt + ;
		         "  flete a la factura (mata468n.prx:6405)." + cxEnt
		FlLog("REVISAR: no existe C5_TPFRETE en la SX3.")
	Else
		FlLog("C5_TPFRETE existe. Confirmar facturando que el flete llega a F2_FRETE.")
	EndIf

	RestArea(axArea)

Return cxRet

//-----------------------------------------------------------------------------
// FlDicPar - Los dos parametros.
//
// MV_XFLECOM es el interruptor. Se crea en "N": subir el RPO no tiene por que
// cambiarle el precio a nadie.
//
// MV_XFLETPO es el TIPO DE FLETE con el que se marca el pedido, y sin el la
// factura sale sin flete. Ver FlTpFre() para el detalle.
//-----------------------------------------------------------------------------
Static Function FlDicPar()

	Local axArea := GetArea()
	Local nxRet  := 0

	dbSelectArea("SX6")
	SX6->(dbSetOrder(1))

	If !SX6->(dbSeek(PadR("", Len(SX6->X6_FIL)) + PadR("MV_XFLETPO", Len(SX6->X6_VAR))))

		RecLock("SX6", .T.)
		FlPut("SX6", "X6_FIL"    , "")
		FlPut("SX6", "X6_VAR"    , "MV_XFLETPO")
		FlPut("SX6", "X6_TIPO"   , "C")
		FlPut("SX6", "X6_DESCRIC", "Tipo de flete del Pedido de Venta: C=CIF F=FOB")
		FlPut("SX6", "X6_DSCSPA" , "Tipo de flete del Pedido de Venta: C=CIF F=FOB")
		FlPut("SX6", "X6_DSCENG" , "Sales Order freight type: C=CIF F=FOB")
		FlPut("SX6", "X6_CONTEUD", "C")
		FlPut("SX6", "X6_CONTSPA", "C")
		FlPut("SX6", "X6_CONTENG", "C")
		FlPut("SX6", "X6_PROPRI" , "U")
		SX6->(MsUnlock())

		FlLog("MV_XFLETPO creado en C (CIF).")
		nxRet++

	EndIf

	If !SX6->(dbSeek(PadR("", Len(SX6->X6_FIL)) + PadR("MV_XFLECOM", Len(SX6->X6_VAR))))

		RecLock("SX6", .T.)
		FlPut("SX6", "X6_FIL"    , "")
		FlPut("SX6", "X6_VAR"    , "MV_XFLECOM")
		FlPut("SX6", "X6_TIPO"   , "C")
		FlPut("SX6", "X6_DESCRIC", "Aplica el calculo de flete por peso en el Pedido de Venta (S/N)")
		FlPut("SX6", "X6_DSCSPA" , "Aplica el calculo de flete por peso en el Pedido de Venta (S/N)")
		FlPut("SX6", "X6_DSCENG" , "Applies weight freight on Sales Order (S/N)")
		FlPut("SX6", "X6_CONTEUD", "N")
		FlPut("SX6", "X6_CONTSPA", "N")
		FlPut("SX6", "X6_CONTENG", "N")
		FlPut("SX6", "X6_PROPRI" , "U")
		SX6->(MsUnlock())

		FlLog("MV_XFLECOM creado en N.")
		nxRet++

	EndIf

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// FlDicVal - Las seis validaciones.
//
// Las tres de logistica EXTIENDEN lo que dejo U_RevFKApl: la parte de ExistCpo
// se conserva y se le agrega la llamada al recalculo. Los parentesis importan:
// sin ellos, Vazio() cortaria la expresion con el campo en blanco y el
// recalculo no correria justo cuando hay que correrlo, que es al borrar un
// codigo y dejar la tarifa en cero.
//
// Las otras tres van en X3_VLDUSER y no en X3_VALID porque son campos que ya
// existian y pueden tener validacion propia: X3_VLDUSER corre ADEMAS de la del
// estandar en vez de reemplazarla.
//-----------------------------------------------------------------------------
Static Function FlDicVal()

	Local axVal := {}
	Local nxRet := 0
	Local nxI   := 0

	//          campo         atributo       expresion                                              funcion a buscar
	AAdd(axVal, {"C5_XCAMION", "X3_VALID"   , "(Vazio() .Or. ExistCpo('ZAD')) .And. U_FlManu()" , "U_FlManu"})
	AAdd(axVal, {"C5_XRUTAFL", "X3_VALID"   , "(Vazio() .Or. ExistCpo('ZAE')) .And. U_FlRecal()", "U_FlRecal"})
	AAdd(axVal, {"C5_XDISTFL", "X3_VALID"   , "(Vazio() .Or. ExistCpo('ZAF')) .And. U_FlRecal()", "U_FlRecal"})
	AAdd(axVal, {"C5_LOJACLI", "X3_VLDUSER" , "U_FlCliEn()"                                     , "U_FlCliEn"})
	AAdd(axVal, {"C5_CLIENT" , "X3_VLDUSER" , "U_FlCliEn()"                                     , "U_FlCliEn"})
	AAdd(axVal, {"C5_LOJAENT", "X3_VLDUSER" , "U_FlCliEn()"                                     , "U_FlCliEn"})
	AAdd(axVal, {"C5_XRECALM", "X3_VLDUSER" , "U_FlRecal()"                                     , "U_FlRecal"})

	// EL MODO DE COBRO. El X3_VALID es el mismo recalculo que la ruta y la
	// distancia: cambiar el modo rehace las lineas y la cabecera en el acto.
	//
	// El X3_RELACAO en "2" es el POR DEFECTO: MATA410 inicializa la cabecera
	// con esa expresion al incluir, asi que todo pedido nuevo nace en camion
	// completo. El combo es lo que impide que alguien grabe cualquier otra cosa.
	AAdd(axVal, {"C5_XFLEMOD", "X3_VALID"   , "U_FlRecal()"                           , "U_FlRecal"})
	AAdd(axVal, {"C5_XFLEMOD", "X3_RELACAO" , '"2"'                                   , NIL})
	AAdd(axVal, {"C5_XFLEMOD", "X3_CBOX"    , "1=Por peso real;2=Por camion completo" , NIL})
	AAdd(axVal, {"C5_XFLEMOD", "X3_CBOXSPA" , "1=Por peso real;2=Por camion completo" , NIL})
	AAdd(axVal, {"C5_XFLEMOD", "X3_CBOXENG" , "1=Actual weight;2=Full truck"          , NIL})

	For nxI := 1 To Len(axVal)
		nxRet += FlDicCpo(axVal[nxI][1], axVal[nxI][2], axVal[nxI][3], axVal[nxI][4])
	Next nxI

	//---------------------------------------------------------------------
	// Las tres de la GRILLA, para que el PIE se actualice mientras se
	// digita y no recien al bajar de linea.
	//
	// Van por FlDicAnd y no por FlDicCpo: son campos del estandar, muy
	// usados, y es normal que ya tengan una validacion de usuario propia.
	// FlDicAnd la CONSERVA y encadena la nuestra con .And., en vez de
	// pisarla. U_FlRodPV devuelve siempre .T., asi que encadenada no puede
	// cambiar el resultado de la que ya estaba.
	//
	// C6_PRODUTO queda AFUERA a proposito: su validacion corre ANTES que
	// sus disparadores, o sea antes de que llegue el precio, y repintar ahi
	// mostraria el importe anterior. De ese campo se encarga el disparador
	// 602, que pasa por FlRecCab y repinta al final.
	//---------------------------------------------------------------------
	nxRet += FlDicAnd("C6_QTDVEN" , "X3_VLDUSER", "U_FlRodPV()", "U_FlRodPV")
	nxRet += FlDicAnd("C6_PRCVEN" , "X3_VLDUSER", "U_FlRodPV()", "U_FlRodPV")
	nxRet += FlDicAnd("C6_DESCONT", "X3_VLDUSER", "U_FlRodPV()", "U_FlRodPV")

	// Cambio de moneda con items ya cargados (Incluir o Modificar):
	// recalcula tarifa, flete por item, cabecera y pie en la nueva moneda.
	nxRet += FlDicAnd("C5_MOEDA"  , "X3_VLDUSER", "U_FlRecal()", "U_FlRecal")

Return nxRet

//-----------------------------------------------------------------------------
// FlDicWhe - Que campos se pueden editar y cuales no.
//
// Los tres de logistica arrastran un X3_WHEN viejo: M->C5_XRECALM == "1", o sea
// "solo editables si NO retira". La REGLA es correcta: con "2" el cliente retira
// y no hay flete. Lo que confundia es que el campo nace en "2" -la mayoria de
// los pedidos no lleva flete-, asi que la condicion casi nunca se cumple y los
// tres aparecen en gris. No era un bug.
//
// Se saca igual, por un motivo distinto: quien decide si hay flete es
// FlRetira(), en un solo lugar. La misma regla repetida en tres X3_WHEN obliga
// a cambiarla en cuatro lados el dia que cambie.
//
// EL CAMION QUEDA EDITABLE SOLO AL INCLUIR (usuario, 14/10/2026): X3_WHEN pasa
// a "INCLUI". Elegir el camion es una decision del momento de la venta; una vez
// grabado el pedido, cambiarlo a mano mueve la tarifa y con ella el flete de
// TODAS las lineas, sobre un pedido que quizas ya se imprimio o se aprobo.
//
// El automatismo NO se ve afectado: el recalculo escribe M->C5_XCAMION directo
// y los memvar no miran el X3_WHEN. O sea que al modificar un pedido el camion
// se sigue ajustando solo por peso; lo que no se puede es forzarlo a mano.
//
// La ruta y la distancia quedan editables siempre, que es como las dejo el
// usuario: son el destino, y corregir un destino mal cargado es habitual.
//
// Los tres de la cabecera pasan a solo lectura: ahora son resultado de un
// calculo, y si quedan editables alguien puede pisar el importe y grabar un
// pedido cuya cabecera no coincide con la suma de sus items.
//-----------------------------------------------------------------------------
Static Function FlDicWhe()

	Local axWhe := {}
	Local nxRet := 0
	Local nxI   := 0

	AAdd(axWhe, {"C5_XCAMION", "INCLUI"})
	AAdd(axWhe, {"C5_XFLEMOD", "INCLUI"})
	AAdd(axWhe, {"C5_XRUTAFL", ""})
	AAdd(axWhe, {"C5_XDISTFL", ""})
	AAdd(axWhe, {"C5_XFRETE" , ".F."})
	AAdd(axWhe, {"C5_FRETE"  , ".F."})
	AAdd(axWhe, {"C5_PBRUTO" , ".F."})

	For nxI := 1 To Len(axWhe)
		nxRet += FlDicCpo(axWhe[nxI][1], "X3_WHEN", axWhe[nxI][2], NIL)
	Next nxI

Return nxRet

//-----------------------------------------------------------------------------
// FlDicAnd - Agrega una expresion a un atributo del SX3 SIN pisar lo que ya
// estaba.
//
// La diferencia con FlDicCpo: aquella REEMPLAZA el contenido. Sirve para los
// campos nuestros, donde sabemos que no hay nada mas. Esta otra es para los
// campos del ESTANDAR, donde puede haber una validacion de otro desarrollo que
// no tenemos por que conocer: si estaba vacio escribe la expresion sola, y si
// habia algo la encadena con .And.
//
// La expresion que se encadena TIENE que devolver siempre .T.. Si devolviera
// .F. alguna vez, estaria bloqueando un campo del estandar desde un agregado
// nuestro, y el usuario no tendria como saber de donde salio.
//-----------------------------------------------------------------------------
Static Function FlDicAnd(cxCampo, cxAtrib, cxExpr, cxBusca)

	Local axArea := GetArea()
	Local cxAnt  := ""
	Local cxNue  := ""
	Local nxRet  := 0

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If !SX3->(dbSeek(PadR(cxCampo, Len(SX3->X3_CAMPO))))
		FlLog("FlDicc: no existe el campo " + cxCampo + ". Salteado.")
		RestArea(axArea)
		Return 0
	EndIf

	If SX3->(FieldPos(cxAtrib)) <= 0
		FlLog("FlDicc: este diccionario no tiene " + cxAtrib + ". Salteado.")
		RestArea(axArea)
		Return 0
	EndIf

	cxAnt := AllTrim(SX3->(FieldGet(SX3->(FieldPos(cxAtrib)))))

	If cxBusca $ cxAnt
		RestArea(axArea)
		Return 0
	EndIf

	If Empty(cxAnt)
		cxNue := cxExpr
	Else
		cxNue := cxAnt + " .And. " + cxExpr
	EndIf

	RecLock("SX3", .F.)
	FlPut("SX3", cxAtrib, cxNue)
	SX3->(MsUnlock())

	FlLog(cxCampo + " " + cxAtrib + ": [" + cxAnt + "] -> [" + cxNue + "]")
	nxRet := 1

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// FlDicTit - Los textos de C5_XRUTAFL.
//
// El campo se llamaba "Ruta Flete". El usuario lo cambio a "Local Entreg" el
// 14/10/2026, porque lo que la ZAE guarda son LUGARES de entrega y no recorridos:
// el vendedor elige adonde va la mercaderia, no por donde pasa el camion.
//
// Se escriben los SEIS textos mas el help. En este ambiente los tres idiomas
// llevan lo mismo -no se traduce- pero hay que grabar los tres igual: la
// pantalla toma el del idioma de la conexion, y si uno queda viejo el campo
// cambia de nombre segun quien entre.
//-----------------------------------------------------------------------------
Static Function FlDicTit()

	Local axTit := {}
	Local nxRet := 0
	Local nxI   := 0

	Local cxTit := "Local Entreg"
	Local cxDes := "Local de entrega/retirada"

	AAdd(axTit, {"X3_TITULO" , cxTit})
	AAdd(axTit, {"X3_TITSPA" , cxTit})
	AAdd(axTit, {"X3_TITENG" , cxTit})
	AAdd(axTit, {"X3_DESCRIC", cxDes})
	AAdd(axTit, {"X3_DESCSPA", cxDes})
	AAdd(axTit, {"X3_DESCENG", cxDes})

	For nxI := 1 To Len(axTit)
		nxRet += FlDicCpo("C5_XRUTAFL", axTit[nxI][1], axTit[nxI][2], NIL)
	Next nxI

Return nxRet

//-----------------------------------------------------------------------------
// FlDicCpo - Escribe un atributo del SX3, si hace falta.
//
// cxBusca es el texto que, si ya esta en el valor actual, hace que se saltee.
// Sirve para no volver a extender una validacion ya extendida. Con NIL se
// compara el valor completo.
//-----------------------------------------------------------------------------
Static Function FlDicCpo(cxCampo, cxAtrib, cxValor, cxBusca)

	Local axArea := GetArea()
	Local cxAnt  := ""
	Local nxRet  := 0

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If !SX3->(dbSeek(PadR(cxCampo, Len(SX3->X3_CAMPO))))
		FlLog("FlDicc: no existe el campo " + cxCampo + ". Salteado.")
		RestArea(axArea)
		Return 0
	EndIf

	If SX3->(FieldPos(cxAtrib)) <= 0
		FlLog("FlDicc: este diccionario no tiene " + cxAtrib + ". Salteado.")
		RestArea(axArea)
		Return 0
	EndIf

	cxAnt := AllTrim(SX3->(FieldGet(SX3->(FieldPos(cxAtrib)))))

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
	FlPut("SX3", cxAtrib, cxValor)
	SX3->(MsUnlock())

	FlLog(cxCampo + " " + cxAtrib + ": [" + cxAnt + "] -> [" + AllTrim(cxValor) + "]")
	nxRet := 1

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// FlDicBaj - Baja de los ocho disparadores de cabecera de la primera version.
//
// Los cinco de C5_LOJACLI los reemplaza U_FlCliEn(), que ademas lee el cliente
// de ENTREGA. Si quedaran, pisarian la logistica de la direccion de entrega con
// la del cliente de facturacion.
//
// Los tres que llenaban C5_XFRETE son redundantes: las validaciones de los
// campos de logistica ya recalculan la tarifa.
//
// Solo borra los NUESTROS: exige X7_PROPRI = "U" y que el destino sea uno de
// los campos del flete. Un disparador ajeno que use la misma secuencia no se
// toca.
//-----------------------------------------------------------------------------
Static Function FlDicBaj()

	Local axBaj := {}
	Local axDes := {"C5_XCAMION", "C5_XRUTAFL", "C5_XDISTFL", "C5_XFRETE", "C5_XCAMMAN"}
	Local axArea := GetArea()
	Local cxDest := ""
	Local nxRet  := 0
	Local nxI    := 0

	AAdd(axBaj, {"C5_LOJACLI", "600"})
	AAdd(axBaj, {"C5_LOJACLI", "601"})
	AAdd(axBaj, {"C5_LOJACLI", "602"})
	AAdd(axBaj, {"C5_LOJACLI", "603"})
	AAdd(axBaj, {"C5_LOJACLI", "604"})
	AAdd(axBaj, {"C5_XCAMION", "601"})
	AAdd(axBaj, {"C5_XRUTAFL", "601"})
	AAdd(axBaj, {"C5_XDISTFL", "601"})

	dbSelectArea("SX7")
	SX7->(dbSetOrder(1))

	For nxI := 1 To Len(axBaj)

		If !SX7->(dbSeek(PadR(axBaj[nxI][1], Len(SX7->X7_CAMPO)) + ;
		                 PadR(axBaj[nxI][2], Len(SX7->X7_SEQUENC))))
			Loop
		EndIf

		cxDest := AllTrim(SX7->X7_CDOMIN)

		If AllTrim(SX7->X7_PROPRI) != "U" .Or. aScan(axDes, {|x| x == cxDest}) == 0
			FlLog("FlDicc: el disparador " + axBaj[nxI][1] + "/" + axBaj[nxI][2] + ;
			      " apunta a [" + cxDest + "] y no es nuestro. NO se borra.")
			Loop
		EndIf

		FlLog("Baja disparador " + axBaj[nxI][1] + "/" + axBaj[nxI][2] + ;
		      " -> " + cxDest + "  regla [" + AllTrim(SX7->X7_REGRA) + "]")

		RecLock("SX7", .F.)
		SX7->(dbDelete())
		SX7->(MsUnlock())

		nxRet++

	Next nxI

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// FlDicTri - Alta de los cuatro disparadores del item.
//
// Los mismos dos sobre los dos campos que pueden cambiar el peso de una linea:
// el producto y la cantidad. El 601 escribe el peso y el 602 el flete; el del
// flete es ademas el que mueve la cabecera en vivo.
//
// El orden entre los dos no importa: U_FlVlFre vuelve a calcular el peso por su
// cuenta en vez de leer C6_XPESO, asi ninguno depende de que el otro haya
// corrido antes.
//
// Ademas deja X3_TRIGGER en "S" en los dos campos origen. Sin esa marca el
// estandar no busca disparadores para el campo y los cuatro no se ejecutan
// nunca, sin dar error.
//-----------------------------------------------------------------------------
Static Function FlDicTri()

	Local axTri  := {}
	Local axArea := GetArea()
	Local nxRet  := 0
	Local nxI    := 0

	//          origen        seq    destino      regla
	AAdd(axTri, {"C6_PRODUTO", "601", "C6_XPESO" , "U_FlPeso(M->C6_PRODUTO,M->C6_QTDVEN)"})
	AAdd(axTri, {"C6_PRODUTO", "602", "C6_XVLFRE", "U_FlVlFre(M->C6_PRODUTO,M->C6_QTDVEN)"})
	AAdd(axTri, {"C6_QTDVEN" , "601", "C6_XPESO" , "U_FlPeso(M->C6_PRODUTO,M->C6_QTDVEN)"})
	AAdd(axTri, {"C6_QTDVEN" , "602", "C6_XVLFRE", "U_FlVlFre(M->C6_PRODUTO,M->C6_QTDVEN)"})

	dbSelectArea("SX7")
	SX7->(dbSetOrder(1))

	For nxI := 1 To Len(axTri)

		If SX7->(dbSeek(PadR(axTri[nxI][1], Len(SX7->X7_CAMPO)) + ;
		                PadR(axTri[nxI][2], Len(SX7->X7_SEQUENC))))
			FlLog("FlDicc: la secuencia " + axTri[nxI][1] + "/" + axTri[nxI][2] + ;
			      " YA EXISTE y apunta a [" + AllTrim(SX7->X7_CDOMIN) + "]. No se toca.")
			Loop
		EndIf

		RecLock("SX7", .T.)
		FlPut("SX7", "X7_CAMPO"  , axTri[nxI][1])
		FlPut("SX7", "X7_SEQUENC", axTri[nxI][2])
		FlPut("SX7", "X7_REGRA"  , axTri[nxI][4])
		FlPut("SX7", "X7_CDOMIN" , axTri[nxI][3])
		FlPut("SX7", "X7_TIPO"   , "P")
		FlPut("SX7", "X7_SEEK"   , "N")
		FlPut("SX7", "X7_ALIAS"  , "")
		FlPut("SX7", "X7_ORDEM"  , 0)
		FlPut("SX7", "X7_CHAVE"  , "")
		FlPut("SX7", "X7_CONDIC" , "")
		FlPut("SX7", "X7_PROPRI" , "U")
		SX7->(MsUnlock())

		FlLog("Alta disparador " + axTri[nxI][1] + "/" + axTri[nxI][2] + ;
		      " -> " + axTri[nxI][3] + "  regla [" + axTri[nxI][4] + "]")

		nxRet++

	Next nxI

	// La marca que hace que el estandar busque disparadores para el campo.
	FlDicCpo("C6_PRODUTO", "X3_TRIGGER", "S", NIL)
	FlDicCpo("C6_QTDVEN" , "X3_TRIGGER", "S", NIL)

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// FlPut - Graba un campo solo si existe en este diccionario.
//
// Los nombres de campo cambian entre versiones. Con FieldPos de por medio, un
// campo que no exista se saltea en vez de abortar la rutina a la mitad y dejar
// el diccionario escrito por la mitad.
//-----------------------------------------------------------------------------
Static Function FlPut(cxAlias, cxCampo, xxValor)

	Local nxPos := (cxAlias)->(FieldPos(cxCampo))

	If nxPos > 0
		(cxAlias)->(FieldPut(nxPos, xxValor))
	EndIf

Return NIL

//-----------------------------------------------------------------------------
// U_FlRecal - Recalcula el flete completo del pedido que esta en pantalla.
//
// Se la llama desde tres lugares y siempre hace lo mismo:
//
//   M410ACDL      cada vez que se confirma una linea
//   M410lDel      cada vez que se borra o se restaura una linea
//   X3_VALID      cuando cambia camion, ruta o distancia en la cabecera
//
// Hay un cuarto camino, el disparador del item, que entra por U_FlVlFre y llega
// a la misma cuenta con la linea todavia en edicion. Ver FlRecCab.
//
// nxLinInv es la linea cuya marca de borrado hay que dar vuelta. Sirve para el
// borrado: el estandar llama a la validacion ANTES de marcar la linea, asi que
// si contaramos lo que se ve en aCols estariamos sumando un item que en un
// instante mas no va a existir. Con la marca invertida el total sale como va a
// quedar, no como esta.
//
// Devuelve siempre .T. Es a proposito: va colgada de un X3_VALID y de un punto
// de entrada que puede rechazar la linea. Un problema de flete -una tarifa que
// falta, un peso fuera de rango- avisa y deja constancia, pero no tiene por que
// impedir que se cargue el pedido.
//-----------------------------------------------------------------------------
User Function FlRecal(nxLinInv)

	Default nxLinInv := 0

Return FlRecCab(nxLinInv, 0, "", 0)

//-----------------------------------------------------------------------------
// FlRecCab - La cuenta de cabecera. ES LA UNICA FUNCION QUE ESCRIBE.
//
// LA LINEA EN EDICION
//
// nxLinMem, cxPrdMem y nxQtdMem existen para un solo caso: el disparador del
// item, que corre con la linea TODAVIA ABIERTA. En ese momento lo que el
// vendedor acaba de tipear esta en M->C6_PRODUTO y M->C6_QTDVEN, pero aCols
// puede seguir teniendo el valor anterior: la grilla lo vuelca al salir de la
// linea. Si la cuenta leyera aCols para esa linea, sumaria la cantidad VIEJA.
//
// Por eso, con nxLinMem mayor que cero, esa linea se toma de los parametros y
// no de aCols. Y ademas NO se le escribe nada: sus dos campos los llenan los
// propios disparadores (601 el peso, 602 el flete). Escribirlos tambien desde
// aca seria tener dos lugares escribiendo el mismo dato con la linea abierta.
//
// En los otros tres caminos nxLinMem llega en cero y todo se lee de aCols.
//-----------------------------------------------------------------------------
Static Function FlRecCab(nxLinInv, nxLinMem, cxPrdMem, nxQtdMem)

	Local axArea  := GetArea()
	Local nxPosPr := 0
	Local nxPosQt := 0
	Local nxPosPe := 0
	Local nxPosFl := 0
	Local nxLen   := 0
	Local nxI     := 0
	Local nxPeso  := 0
	Local nxFlet  := 0
	Local nxTotPe := 0
	Local nxTotFl := 0
	Local nxTarif := 0
	Local nxTarBs := 0
	Local nxQtd   := 0
	Local nxDecFl := FlDec("C6_XVLFRE", 2)
	Local nxDecPb := FlDec("C5_PBRUTO", 4)
	Local cxCamio := ""
	Local cxPrd   := ""
	Local lxBorra := .F.
	Local lxTope  := .F.
	Local lxHueco := .F.
	Local nxMayor := 0
	Local nxTopSig := 0
	Local nxPesFac := 0
	Local nxTopeCa := 0
	Local nxPesMay := 0
	Local nxLinMay := 0
	Local nxEsper  := 0
	Local nxResto  := 0

	Default nxLinInv := 0
	Default nxLinMem := 0
	Default cxPrdMem := ""
	Default nxQtdMem := 0

	If !FlActiv()
		Return .T.
	EndIf

	// Sin grilla no hay nada que recalcular. Pasa, por ejemplo, si el X3_VALID
	// se dispara desde una rutina que edita la SC5 sin items.
	If Type("aCols") != "A" .Or. Type("aHeader") != "A"
		Return .T.
	EndIf

	nxPosPr := FlPosCp("C6_PRODUTO")
	nxPosQt := FlPosCp("C6_QTDVEN")
	nxPosPe := FlPosCp("C6_XPESO")
	nxPosFl := FlPosCp("C6_XVLFRE")

	// Si los campos del flete no estan en la grilla no es un error: puede ser
	// otra rutina con otra estructura de items. Se sale sin hacer ruido.
	If nxPosPr == 0 .Or. nxPosQt == 0 .Or. nxPosPe == 0 .Or. nxPosFl == 0
		RestArea(axArea)
		Return .T.
	EndIf

	// Lo mismo con la cabecera: si alguno de los tres codigos de logistica no
	// esta en memoria, esta pantalla no es el Pedido de Venta.
	If Type("M->C5_XCAMION") == "U" .Or. Type("M->C5_XRUTAFL") == "U" .Or. ;
	   Type("M->C5_XDISTFL") == "U" .Or. Type("M->C5_XFRETE") == "U"
		RestArea(axArea)
		Return .T.
	EndIf

	nxLen := Len(aHeader) + 1

	// ---------------------------------------------------------------------
	// 1) Peso total del pedido
	// ---------------------------------------------------------------------
	For nxI := 1 To Len(aCols)

		lxBorra := aCols[nxI][nxLen]
		If nxI == nxLinInv
			lxBorra := !lxBorra
		EndIf

		If lxBorra
			Loop
		EndIf

		cxPrd := aCols[nxI][nxPosPr]
		nxQtd := aCols[nxI][nxPosQt]
		If nxI == nxLinMem
			cxPrd := cxPrdMem
			nxQtd := nxQtdMem
		EndIf

		nxTotPe += U_FlPeso(cxPrd, nxQtd)

	Next nxI

	// ---------------------------------------------------------------------
	// 2) Camion que corresponde a ese peso
	//
	// Solo mientras el vendedor no lo haya elegido a mano. En cuanto lo elige,
	// C5_XCAMMAN se enciende y el camion queda fijo aunque el peso siga
	// creciendo: la decision del vendedor le gana al automatismo.
	// ---------------------------------------------------------------------
	If Type("M->C5_XCAMMAN") != "U" .And. AllTrim(M->C5_XCAMMAN) != "1"

		cxCamio := U_FlCamio(nxTotPe, @lxTope, @nxMayor, @lxHueco)

		If !Empty(cxCamio)

			If AllTrim(cxCamio) != AllTrim(M->C5_XCAMION)
				FlLog("Camion recalculado por peso: " + AllTrim(M->C5_XCAMION) + ;
				      " -> " + AllTrim(cxCamio) + ;
				      "  (peso " + AllTrim(Transform(nxTotPe, "@E 999,999,999.999")) + ")")
				M->C5_XCAMION := PadR(cxCamio, FlTam("C5_XCAMION"))
			EndIf

			If lxTope

				// EL PEDIDO SE PASO DEL CAMION MAS GRANDE. Se usa ese igual, pero
				// hay que decirlo: la tarifa es la del tope de la tabla y el
				// pedido, en la realidad, no entra en un solo viaje. Es una
				// decision comercial, no un error, asi que NO se bloquea.
				//
				// Ojo con el aviso de mas abajo: FlAvisa solo muestra uno por
				// pedido y aca NO se limpia cxAviPed, para que el cartel no
				// vuelva a salir en cada recalculo mientras se carga.
				FlAvisa("El peso del pedido (" + ;
				        AllTrim(Transform(nxTotPe, "@E 999,999,999.999")) + " kg) SUPERA " + ;
				        "el camion mas grande, que llega hasta " + ;
				        AllTrim(Transform(nxMayor, "@E 999,999,999.999")) + " kg." + CRLF + ;
				        "Se usa ese camion (" + AllTrim(cxCamio) + ") y su tarifa." + CRLF + ;
				        "Revisar si la mercaderia entra en un solo viaje.")

			ElseIf lxHueco

				// EL PESO CAYO EN UN HUECO DE LA TABLA. Se sube al siguiente
				// camion que lo aguanta, que es la decision del usuario: antes
				// de dejar el pedido con un camion que le queda chico -y una
				// tarifa que no tiene nada que ver con el viaje- se prefiere el
				// salto hacia arriba, aunque sea grande.
				//
				// El aviso igual sale, y a proposito: el hueco es un maestro
				// incompleto y hay que cargarlo. Lo que cambia es que ahora el
				// pedido queda bien mientras tanto.
				nxTopSig := FlTopeCa(cxCamio)

				FlAvisa("El peso del pedido (" + ;
				        AllTrim(Transform(nxTotPe, "@E 999,999,999.999")) + " kg) no cae " + ;
				        "en el rango de ningun tipo de camion." + CRLF + ;
				        "Se usa el siguiente que lo aguanta: " + AllTrim(cxCamio) + ;
				        IIf(nxTopSig > 0, " (hasta " + ;
				            AllTrim(Transform(nxTopSig, "@E 999,999,999.999")) + " kg)", "") + ;
				        ", y su tarifa." + CRLF + ;
				        "Faltan rangos de peso en los tipos de camion: conviene cargarlos.")

			Else
				cxAviPed := ""
			EndIf

		ElseIf nxTotPe > 0

			// Desde que el hueco sube al siguiente camion, U_FlCamio vuelve
			// vacia por un solo motivo: la ZAD no tiene ningun camion para esta
			// sucursal. Ya no es un rango mal cargado, es la tabla vacia.
			//
			// Se mantiene el camion que tuviera el pedido y no se bloquea: el
			// vendedor no tiene por que quedarse sin poder cargar.
			FlAvisa("No hay ningun tipo de camion cargado para esta sucursal." + CRLF + ;
			        "Se mantiene el camion " + AllTrim(M->C5_XCAMION) + ;
			        " y el flete sale de su tarifa, si la tiene." + CRLF + ;
			        "Cargar los tipos de camion con sus rangos de peso.")

		EndIf

	EndIf

	// ---------------------------------------------------------------------
	// 3) Tarifa vigente
	//
	// RETIRO EN ALMACEN: tarifa cero. Si el cliente pasa a buscar la
	// mercaderia no hay camion, y por lo tanto no hay flete que cobrar.
	//
	// El control va SOBRE LA TARIFA y no sobre FlActiv() a proposito. Si
	// apagara el motor entero, cambiar "Recoge Alm" a Si con items ya
	// cargados dejaria el flete anterior pegado en la cabecera: el motor
	// saldria antes de recalcular nada. Puesto aca, la tarifa pasa a cero y
	// el mismo recorrido de siempre limpia las lineas y las dos sumas.
	//
	// El PESO se sigue calculando: el pedido pesa lo que pesa, lo lleve quien
	// lo lleve, y C5_PBRUTO es un dato del pedido, no del flete.
	// ---------------------------------------------------------------------
	If FlRetira()

		nxTarif := 0

	Else

		nxTarif := U_FlTarif(M->C5_XCAMION, M->C5_XRUTAFL, M->C5_XDISTFL)

		// TARIFA CERO: EL PEDIDO SE GRABA SIN FLETE Y SE VE PERFECTO.
		//
		// Es la falla mas traicionera del desarrollo, porque no rompe nada:
		// la pantalla muestra 0,00 y nadie puede distinguir un pedido sin
		// flete de uno al que le falta la tarifa. Antes esto solo se
		// escribia en el log, que nadie mira mientras carga un pedido.
		//
		// Ahora avisa, por su propio canal: si el camion cambio solo y el
		// nuevo no tiene tarifa cargada, los dos avisos tienen que salir.
		// Con un solo canal el segundo se comia al primero.
		//
		// NO BLOQUEA: puede haber pedidos legitimos sin flete, y frenar la
		// carga por un maestro incompleto es peor que avisar.
		If nxTarif <= 0 .And. nxTotPe > 0

			FlAvisa("No hay tarifa cargada para esta combinacion:" + CRLF + ;
			        "  camion " + AllTrim(M->C5_XCAMION) + ;
			        "  ruta " + AllTrim(M->C5_XRUTAFL) + ;
			        "  distancia " + AllTrim(M->C5_XDISTFL) + CRLF + ;
			        "EL PEDIDO QUEDA SIN FLETE." + CRLF + ;
			        "Cargar la tarifa en el maestro Z21, o elegir otro camion.", "TARIFA")

		ElseIf nxTarif > 0

			// Volvio a haber tarifa: se habilita el aviso por si vuelven a
			// dejar el pedido en una combinacion que no existe.
			cxAviTar := ""

		EndIf

		//-----------------------------------------------------------------
		// LA TARIFA SE GUARDA EN LA MONEDA DEL PEDIDO, REDONDEADA A 2.
		//
		// La Z21 la tiene en bolivianos, porque es un precio por kilo y se
		// carga en moneda local. Pero el pedido puede estar en dolares, y
		// entonces todos los importes que se ven -el flete de cada linea, el
		// de la cabecera, el total- estan en dolares. Una tarifa en otra
		// moneda en el medio de esa pantalla no se puede leer.
		//
		// Se convierte ACA y no en cada linea, y se redondea a los decimales
		// del campo. Es una decision tomada a proposito: la cabecera y el
		// flete por item llevan dos decimales, entonces la tarifa tambien.
		// El numero que se ve es exactamente el que multiplica, asi cualquiera
		// puede rehacer la cuenta a mano -peso x tarifa- y le va a cerrar al
		// centavo, sin decimales escondidos.
		//
		// El costo de esa decision es precision en la tarifa por kilo: 0,21 Bs
		// son 0,030172 USD y quedan en 0,03, un 0,6% menos. Si alguna tarifa
		// de la Z21 es tan chica que convertida y redondeada da cero, el
		// pedido se queda sin flete. Eso tambien avisa.
		//-----------------------------------------------------------------
		If nxTarif > 0 .And. FlMoeda() != 1
			nxTarif := xMoeda(nxTarif, 1, FlMoeda(), FlEmis(), 8)
		EndIf

		nxTarBs := nxTarif
		nxTarif := Round(nxTarif, FlDec("C5_XFRETE", 2))

		// LA TARIFA EXISTE PERO SE EVAPORO AL REDONDEAR.
		//
		// Es la misma falla silenciosa de la combinacion sin tarifa, con otra
		// causa, y por eso va por el mismo canal: nunca pueden salir las dos
		// -una necesita la tarifa en cero y la otra la necesita mayor que
		// cero-, asi que no se pisan.
		//
		// El texto distingue los dos casos a proposito. Mandar a cargar una
		// tarifa que YA ESTA cargada es la peor forma de avisar: el usuario la
		// busca, la encuentra, y deja de creerle al cartel.
		If nxTarBs > 0 .And. nxTarif <= 0 .And. nxTotPe > 0

			FlAvisa("La tarifa de esta combinacion existe, pero se pierde al " + ;
			        "convertirla:" + CRLF + ;
			        "  camion " + AllTrim(M->C5_XCAMION) + ;
			        "  ruta " + AllTrim(M->C5_XRUTAFL) + ;
			        "  distancia " + AllTrim(M->C5_XDISTFL) + CRLF + ;
			        "En la moneda del pedido queda por debajo de un centavo y " + ;
			        "redondea a cero." + CRLF + ;
			        "EL PEDIDO QUEDA SIN FLETE. Revisar la tarifa en el maestro Z21.", ;
			        "TARIFA")

		EndIf

	EndIf

	M->C5_XFRETE := nxTarif

	// ---------------------------------------------------------------------
	// 3b) POR QUE PESO SE COBRA: el real o el del camion entero
	//
	// C5_XFLEMOD = "1"  por el peso de los productos. Es como nacio el
	//                   desarrollo, y ahora se elige pedido por pedido.
	//
	// C5_XFLEMOD = "2"  por el TOPE del camion, y es el valor con que nace el
	//                   campo. Un pedido de 2.000 kg que cae en el camion de
	//                   1.000 a 3.000 paga 3.000 x tarifa y no 2.000 x tarifa:
	//                   se cobra el viaje, no la carga.
	//
	// Campo vacio -pedido grabado antes de que el campo existiera- se trata
	// como "2". Si el campo no esta en el diccionario, "1". Ver FlModo().
	//
	// SOLO SE APLICA SI EL TOPE ES MAYOR QUE EL PESO REAL. Si el pedido se
	// paso del camion mas grande -el caso que U_FlCamio resuelve devolviendo
	// ese camion- el tope es MENOR que lo que se lleva, y cobrar por el tope
	// seria cobrar de menos. Ahi se vuelve al peso real.
	//
	// EL PESO BRUTO NO SE TOCA. C5_PBRUTO y C6_XPESO siguen siendo el peso de
	// verdad: es un dato del pedido, no de como se cobra. Lo unico que cambia
	// es el importe.
	// ---------------------------------------------------------------------
	nxPesFac := nxTotPe
	nxFlFact := 1

	If nxTarif > 0 .And. nxTotPe > 0 .And. FlModo() == "2"

		nxTopeCa := FlTopeCa(M->C5_XCAMION)

		If nxTopeCa > nxTotPe
			nxPesFac := nxTopeCa
			nxFlFact := nxPesFac / nxTotPe
		EndIf

	EndIf

	// ---------------------------------------------------------------------
	// 4) Peso y flete de cada linea
	//
	// Se recorren TODAS, no solo la ultima. Cambiar de camion cambia la tarifa
	// y por lo tanto el flete de los items que ya estaban cargados: cargar un
	// item puede modificar el flete de los anteriores.
	// ---------------------------------------------------------------------
	For nxI := 1 To Len(aCols)

		lxBorra := aCols[nxI][nxLen]
		If nxI == nxLinInv
			lxBorra := !lxBorra
		EndIf

		If lxBorra
			Loop
		EndIf

		cxPrd := aCols[nxI][nxPosPr]
		nxQtd := aCols[nxI][nxPosQt]
		If nxI == nxLinMem
			cxPrd := cxPrdMem
			nxQtd := nxQtdMem
		EndIf

		// Las dos por las mismas funciones que usan los disparadores del item:
		// hay UNA formula, no dos que se parecen.
		nxPeso := U_FlPeso(cxPrd, nxQtd)
		nxFlet := FlVlLin(cxPrd, nxQtd)

		If nxI != nxLinMem
			aCols[nxI][nxPosPe] := nxPeso
			aCols[nxI][nxPosFl] := nxFlet

			// La mas pesada de las que SE ESCRIBEN, para dejarle el resto del
			// prorrateo. La linea en edicion queda afuera a proposito: no se
			// toca su aCols, asi que tampoco se le puede ajustar nada.
			If nxPeso > nxPesMay
				nxPesMay := nxPeso
				nxLinMay := nxI
			EndIf
		EndIf

		nxTotFl += nxFlet

	Next nxI

	// ---------------------------------------------------------------------
	// 4b) EL RESTO DEL PRORRATEO, AL ITEM MAS PESADO
	//
	// Solo en el modo "camion completo". Repartir 630 entre lineas redondeando
	// cada una a dos decimales no da 630 exacto casi nunca, y el negocio cobra
	// el viaje: tiene que dar el tope por la tarifa, al centavo.
	//
	// La diferencia va a la linea mas pesada y no a la ultima: es la que mas
	// flete lleva, asi que el centavo se nota menos contra su propio importe.
	//
	// Con una linea en edicion el ajuste puede quedar para la proxima pasada;
	// al confirmar la linea, M410ACDL vuelve a entrar aca con la grilla
	// completa y cierra.
	// ---------------------------------------------------------------------
	If nxFlFact != 1 .And. nxLinMay > 0

		nxEsper := Round(nxPesFac * nxTarif, nxDecFl)
		nxResto := Round(nxEsper - nxTotFl, nxDecFl)

		If nxResto != 0 .And. Round(aCols[nxLinMay][nxPosFl] + nxResto, nxDecFl) > 0
			aCols[nxLinMay][nxPosFl] := Round(aCols[nxLinMay][nxPosFl] + nxResto, nxDecFl)
			nxTotFl += nxResto
		EndIf

	EndIf

	// ---------------------------------------------------------------------
	// 5) Sumas a los campos ESTANDAR de la cabecera
	//
	// C5_FRETE entra al total del pedido por cuenta del estandar
	// (MATN410.prw, Ma410Rodap: nTotPed += M->C5_FRETE) y viaja a la factura
	// tambien por el estandar (mata461.prx: MaFisAlt("NF_FRETE", C5_FRETE)).
	//
	// La suma se hace sobre los importes YA REDONDEADOS de cada linea, no sobre
	// el producto sin redondear. Asi la cabecera es exactamente la suma de lo
	// que se ve en la grilla, que es lo que despues se prorratea en la factura.
	// ---------------------------------------------------------------------
	M->C5_PBRUTO := Round(nxTotPe, nxDecPb)
	M->C5_FRETE  := Round(nxTotFl, nxDecFl)

	// SIN ESTO LA FACTURA SALE SIN FLETE. Ver FlTpFre().
	FlTpFre()

	// La cabecera se refresca siempre. oGetPV es el MsMGet del pedido, Private
	// en MATA410; el propio estandar lo refresca asi (MATN410, Ma410Rodap).
	If Type("oGetPV") == "O"
		oGetPV:Refresh()
	EndIf

	// La grilla SOLO cuando nadie esta editando una linea y el estandar no la
	// va a redibujar por su cuenta. Con una linea abierta, refrescar la grilla
	// la repinta desde aCols -que para esa linea todavia tiene el valor viejo-
	// y el vendedor veria volver la cantidad que acaba de cambiar. Desde el
	// disparador, las otras lineas se ven actualizadas al bajar de linea.
	// Dentro de A410LinOk y de A410ValDel el estandar ya redibuja.
	If nxLinMem == 0 .And. Type("oGetDad") == "O" .And. ;
	   !IsInCallStack("A410LINOK") .And. !IsInCallStack("A410VALDEL")
		oGetDad:Refresh()
	EndIf

	// EL PIE TAMBIEN. C5_FRETE acaba de cambiar y Ma410Rodap lo suma al total
	// (MATN410:223), asi que el '=' de abajo quedaria viejo hasta que alguien
	// toque un item. Con esto, cambiar camion, ruta, distancia o "Recoge Alm"
	// mueve el pie EN EL ACTO.
	//
	// Esta al final a proposito: primero se escriben C5_PBRUTO y C5_FRETE, y
	// recien despues se repinta, para que el pie lea los valores nuevos.
	If FindFunction("U_FlRodCb")
		U_FlRodCb()
	EndIf

	RestArea(axArea)

Return .T.

//-----------------------------------------------------------------------------
// FlTpFre - Marca el TIPO DE FLETE del pedido, que es lo que decide si el
// importe llega o no a la factura.
//
// EL PROBLEMA, Y ES DEL ESTANDAR
//
// El pedido mostraba el flete y lo grababa bien, pero F2_FRETE salia en cero.
// La razon esta en a468nFrete (mata468n.prx:6405-6408), en la rama de BOLIVIA:
//
//   ElseIf cPaisLoc == "BOL"
//       nParfrete += Iif( ... , Iif(SC5->C5_TPFRETE $ "F|C", SC5->C5_FRETE, 0))
//
// y mas abajo Replace F2_FRETE With nFrete (linea 3763). O sea: el flete SOLO
// pasa a la factura si C5_TPFRETE vale "F" o "C". Con el campo en blanco, el
// estandar lo descarta en silencio.
//
// En el pedido no se notaba porque Ma410Rodap suma M->C5_FRETE sin mirar
// C5_TPFRETE: el total de abajo estaba bien y el problema recien aparecia al
// facturar.
//
// QUE SIGNIFICA CADA VALOR. Lo define el libro fiscal (sefii.prw:559-560):
//
//   nFreteCIF += Iif(F2_TPFRETE == "C", F2_FRETE, 0)
//   nFreteFOB += Iif(F2_TPFRETE == "F", F2_FRETE, 0)
//
// "C" = CIF, el transporte lo pone el vendedor y lo cobra en la factura.
// "F" = FOB, corre por cuenta del cliente.
//
// Por defecto se marca "C", que es lo que describe este desarrollo: el camion,
// la ruta y la distancia son maestros NUESTROS, y el importe se le cobra al
// cliente en nuestra factura. Como es una clasificacion fiscal y la puede
// cambiar contabilidad, sale de MV_XFLETPO y no esta escrito en el fuente.
//
// OJO: la rama de BRASIL (linea 6411) exige == "F", solo FOB. Por eso un
// consultor brasileno dice que "el estandar lo pasa": alla los pedidos nacen
// en "F". La rama boliviana es mas permisiva, acepta las dos.
//
// NO PISA UNA ELECCION VALIDA. Si el pedido ya tiene "F" o "C" se respeta: el
// vendedor o contabilidad pueden haberlo puesto a proposito. Solo se completa
// cuando esta en blanco o con un valor que haria perder el flete, y en ese
// caso queda en el log.
//-----------------------------------------------------------------------------
Static Function FlTpFre()

	Local uxVal := Nil
	Local cxAnt := ""
	Local cxNue := ""

	If Type("M->C5_TPFRETE") == "U"
		Return .F.
	EndIf

	// Sin flete no hay nada que clasificar, y asi un pedido que retira en
	// almacen no queda marcado como si transportaramos algo.
	If M->C5_FRETE <= 0
		Return .F.
	EndIf

	uxVal := GetMemVar("C5_TPFRETE")
	cxAnt := IIf(ValType(uxVal) == "C", AllTrim(uxVal), "")

	If cxAnt == "F" .Or. cxAnt == "C"
		Return .F.
	EndIf

	cxNue := Upper(AllTrim(SuperGetMV("MV_XFLETPO", .F., "C")))

	// Un parametro mal cargado no puede dejar la factura sin flete.
	If cxNue != "F" .And. cxNue != "C"
		FlLog("MV_XFLETPO tiene [" + cxNue + "], que no es F ni C. Se usa C.")
		cxNue := "C"
	EndIf

	M->C5_TPFRETE := PadR(cxNue, FlTam("C5_TPFRETE"))

	If !Empty(cxAnt)
		FlLog("C5_TPFRETE venia en [" + cxAnt + "], que no pasa el filtro de " + ;
		      "a468nFrete y dejaria la factura sin flete. Se puso [" + cxNue + "].")
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// U_FlManu - X3_VALID de C5_XCAMION.
//
// Lo unico que distingue un camion elegido por el vendedor de uno puesto por el
// sistema es POR DONDE ENTRO el valor:
//
//   disparador SX7 y recalculo automatico  ->  escriben M->C5_XCAMION directo,
//                                              y el X3_VALID no se dispara
//   el vendedor tipeando o eligiendo del F3 ->  el X3_VALID SI se dispara
//
// Asi que alcanza con encender la marca aca. No hace falta comparar valores ni
// llevar registro de nada.
//
// Si el vendedor BORRA el camion, la marca se apaga y el automatismo vuelve a
// tomar el control. Es la unica forma de deshacer una eleccion manual sin salir
// del pedido.
//-----------------------------------------------------------------------------
User Function FlManu()

	If Type("M->C5_XCAMMAN") != "U"
		M->C5_XCAMMAN := IIf(Empty(M->C5_XCAMION), "", "1")
	EndIf

	U_FlRecal()

Return .T.

//-----------------------------------------------------------------------------
// U_FlCliEn - Propone la logistica del pedido desde el CLIENTE DE ENTREGA.
//
// POR QUE EL DE ENTREGA Y NO EL DE FACTURACION
//
// El flete depende de ADONDE VA la mercaderia, no de a quien se le factura.
// Por defecto los dos son el mismo -el estandar copia C5_CLIENTE/C5_LOJACLI a
// C5_CLIENT/C5_LOJAENT-, pero en cuanto se cambia el de entrega, el camion, la
// ruta y la distancia tienen que seguir a la direccion de entrega.
//
// EL RESPALDO AL DE FACTURACION NO ES UN ADORNO. Cuando el vendedor tipea el
// cliente, el de entrega lo llena un disparador del estandar, y no hay garantia
// de que ya este cargado cuando corre esta funcion. Sin el respaldo, la primera
// pasada no encontraria cliente y el pedido quedaria sin logistica. Con el
// respaldo, el peor caso es que use el mismo cliente, que es justo el valor por
// defecto del campo de entrega.
//
// SE ENGANCHA AL X3_VLDUSER DE TRES CAMPOS, y cada uno cubre un momento:
//
//   C5_LOJACLI  el alta normal. Es el ultimo campo del par de facturacion, asi
//               que cuando se valida ya estan los dos. Aca el de entrega
//               todavia esta vacio -la validacion de un campo corre ANTES que
//               sus disparadores- y por eso hace falta el respaldo.
//   C5_CLIENT   cambio del cliente de entrega. Hace falta porque las dos
//               tiendas suelen ser la misma -"01"-, y entonces C5_LOJAENT no
//               cambia y su validacion puede no llegar a dispararse.
//   C5_LOJAENT  cambio de la tienda de entrega.
//
// Las tres llaman a lo mismo y la ultima que corre deja el valor bueno. Si una
// corre con la clave a medias no encuentra al cliente y no escribe nada, que es
// la falla segura: deja el trabajo para la siguiente.
//
// Devuelve siempre .T.
//-----------------------------------------------------------------------------
User Function FlCliEn()

	Local axArea := GetArea()
	Local cxCli  := ""
	Local cxLoja := ""

	If !FlActiv()
		Return .T.
	EndIf

	If Type("M->C5_XCAMION") == "U" .Or. Type("M->C5_XRUTAFL") == "U" .Or. ;
	   Type("M->C5_XDISTFL") == "U"
		Return .T.
	EndIf

	cxCli  := FlMem("C5_CLIENT")
	cxLoja := FlMem("C5_LOJAENT")

	// EL RESPALDO MIRA LOS DOS CAMPOS, no solo el cliente.
	//
	// La clave del cliente es codigo + tienda, y los dos no se llenan a la vez.
	// Si el codigo de entrega ya estuviera cargado pero la tienda todavia no
	// -porque cada uno lo escribe un disparador distinto-, buscar con la tienda
	// en blanco no encuentra al cliente y el pedido se quedaria sin logistica.
	// Con cualquiera de los dos vacio se usa el par de facturacion completo,
	// que por defecto es el mismo cliente.
	If Empty(cxCli) .Or. Empty(cxLoja)
		cxCli  := FlMem("C5_CLIENTE")
		cxLoja := FlMem("C5_LOJACLI")
	EndIf

	If Empty(cxCli)
		Return .T.
	EndIf

	If Select("SA1") == 0 .And. !ChkFile("SA1")
		Return .T.
	EndIf

	SA1->(dbSetOrder(1))

	If !SA1->(MsSeek(xFilial("SA1") + cxCli + cxLoja))
		RestArea(axArea)
		Return .T.
	EndIf

	// Cliente nuevo, logistica nueva: una eleccion manual de camion que hubiera
	// quedado de antes ya no aplica a esta direccion de entrega.
	If Type("M->C5_XCAMMAN") != "U"
		M->C5_XCAMMAN := ""
	EndIf

	M->C5_XCAMION := PadR(FlCpoA1("A1_XCAMPA"), FlTam("C5_XCAMION"))
	M->C5_XRUTAFL := PadR(FlCpoA1("A1_XRUTPA"), FlTam("C5_XRUTAFL"))
	M->C5_XDISTFL := PadR(FlCpoA1("A1_XDISPA"), FlTam("C5_XDISTFL"))

	RestArea(axArea)

	// Deja al dia la tarifa, el camion por peso y las dos sumas de cabecera.
	U_FlRecal()

Return .T.

//-----------------------------------------------------------------------------
// U_FlTarif - Tarifa por kilo de la Z21 para una combinacion.
//
// POR QUE BARRIDO Y NO dbSeek
//
// La Z21 tiene 161 filas. Un barrido completo en memoria es instantaneo, y la
// alternativa -posicionar por el indice 3, el de camion+ruta+distancia- ataria
// el calculo del pedido a que ese indice exista. Si por lo que sea no esta
// creado en un ambiente, un dbSetOrder a un orden inexistente aborta el pedido
// entero por una tarifa. El indice sigue haciendo falta para el F3 y el browse;
// para esto no.
//
// POR QUE NO HAY CACHE
//
// Habia una, de una sola entrada, y causo una falla que costo encontrar: la
// combinacion devolvia cero, se cargaba la tarifa que faltaba, y el pedido
// SEGUIA en cero. El cero quedaba guardado para toda la sesion, porque nada
// lo invalidaba. Mientras alguien esta completando los maestros -que es
// exactamente lo que pasa al implantar- la cache miente todo el dia.
//
// Y mentia dos veces: el diagnostico U_FletePV() llama a esta misma funcion,
// asi que informaba como faltante una tarifa que ya estaba cargada.
//
// El barrido no necesita ayuda. Son 161 filas en memoria; aun con cincuenta
// lineas en el pedido son unas pocas miles de comparaciones, que no se notan.
// Un dato siempre fresco vale mas que una cache que ahorra lo que no duele.
//-----------------------------------------------------------------------------
User Function FlTarif(cxCam, cxRut, cxDis)

	Local axArea := GetArea()
	Local nxRet  := 0

	Default cxCam := ""
	Default cxRut := ""
	Default cxDis := ""

	// RETIRO EN ALMACEN: ni siquiera se muestra la tarifa. El disparador que
	// llena C5_XFRETE pasa por aca, asi que este es el unico lugar donde se
	// puede evitar que un pedido que no cobra flete muestre igual un precio por
	// kilo en la cabecera.
	//
	// No afecta al diagnostico U_FletePV(): corre fuera del pedido, donde
	// C5_XRECALM no existe y FlRetira() da falso.
	If FlRetira()
		Return 0
	EndIf

	If Empty(cxCam) .Or. Empty(cxRut) .Or. Empty(cxDis)
		Return 0
	EndIf

	If Select("Z21") == 0 .And. !ChkFile("Z21")
		Return 0
	EndIf

	Z21->(dbSetOrder(1))
	Z21->(dbGoTop())

	While !Z21->(Eof())

		If AllTrim(Z21->Z21_CAMION) == AllTrim(cxCam) .And. ;
		   AllTrim(Z21->Z21_RUTA)   == AllTrim(cxRut) .And. ;
		   AllTrim(Z21->Z21_DISTAN) == AllTrim(cxDis)
			nxRet := Z21->Z21_PRECO
			Exit
		EndIf

		Z21->(dbSkip())

	End

	RestArea(axArea)

Return nxRet

//-----------------------------------------------------------------------------
// U_FlPeso - Peso de una linea: peso unitario del producto por la cantidad.
//
// Un producto sin B1_XPESO devuelve cero y por lo tanto no aporta flete. No se
// avisa por linea a proposito: seria un cartel por cada item de un pedido de
// servicios. El diagnostico U_FletePV() cuenta cuantos productos estan asi.
//-----------------------------------------------------------------------------
User Function FlPeso(cxProd, nxQtd)

	Local nxUni := 0

	Default cxProd := ""
	Default nxQtd  := 0

	// EL INTERRUPTOR TAMBIEN MANDA ACA. Esta funcion la llaman directo los
	// disparadores del item, que no pasan por U_FlRecal. Sin este control, con
	// MV_XFLECOM en N la grilla igual mostraba peso y flete por linea -y la
	// cabecera en cero-, que es justo el estado mas confuso: parece que el
	// flete funciona a medias. U_FlVlFre pasa por aca, asi que el control
	// cubre los dos disparadores.
	If !FlActiv()
		Return 0
	EndIf

	If Empty(cxProd) .Or. nxQtd <= 0
		Return 0
	EndIf

	nxUni := Posicione("SB1", 1, xFilial("SB1") + cxProd, "B1_XPESO")

	If ValType(nxUni) != "N"
		Return 0
	EndIf

	// Se redondea ACA, una sola vez, a los decimales del campo. Asi el valor
	// que devuelve el disparador y el que usa la suma de cabecera son el
	// mismo numero, y C5_PBRUTO es exactamente la suma de lo que se ve en la
	// grilla. Si cada lugar redondeara por su cuenta apareceria una
	// diferencia de gramos imposible de explicar.
Return Round(nxUni * nxQtd, FlDec("C6_XPESO", 3))

//-----------------------------------------------------------------------------
// U_FlVlFre - Disparador 602 del item: C6_PRODUTO y C6_QTDVEN -> C6_XVLFRE.
//
// Hace DOS cosas, y el orden es lo que importa:
//
//   1) Recalcula la cabecera con la linea en edicion (FlRecCab). Eso puede
//      cambiar el camion, y con el camion la tarifa.
//   2) Devuelve el flete de ESTA linea, ya con la tarifa nueva.
//
// Al reves, la linea que hizo cambiar el camion quedaria calculada con la
// tarifa del camion anterior.
//
// Asi la cabecera -Peso Bruto, Flete y camion- se mueve mientras el vendedor
// tipea la cantidad, y no recien al bajar de linea. Pedido del usuario del
// 21/09/2026. M410ACDL sigue corriendo al confirmar la linea y rehace la misma
// cuenta con la linea ya volcada a aCols: da el mismo numero, y es la que
// queda grabada.
//
// El disparador 601 (C6_XPESO) sigue llamando a U_FlPeso, que no escribe nada:
// el peso de la linea no depende de la tarifa, asi que puede correr antes.
//-----------------------------------------------------------------------------
User Function FlVlFre(cxProd, nxQtd)

	Default cxProd := ""
	Default nxQtd  := 0

	If !FlActiv()
		Return 0
	EndIf

	If Type("n") == "N" .And. n > 0
		FlRecCab(0, n, cxProd, nxQtd)
	EndIf

Return FlVlLin(cxProd, nxQtd)

//-----------------------------------------------------------------------------
// FlVlLin - Flete de una linea: el peso por la tarifa de la cabecera.
//
// No escribe nada. La usan U_FlVlFre y la cuenta de cabecera, asi hay UNA
// formula y no dos que se parecen. La tarifa se lee de M->C5_XFRETE, que es
// donde la dejaron el disparador de cabecera o FlRecCab.
//
// LA TARIFA YA VIENE EN LA MONEDA DEL PEDIDO
//
// La convierte FlRecCab al leerla de la Z21, una sola vez por recalculo, y la
// deja en M->C5_XFRETE ya redondeada a los decimales del campo. Aca solo se
// multiplica.
//
// Por eso el flete de la linea es, literalmente, el peso por la tarifa QUE SE
// VE: no hay decimales escondidos detras del numero de la pantalla, y la
// verificacion a mano cierra al centavo.
//
// El redondeo final, a los decimales de C6_XVLFRE, es por la multiplicacion. Y
// como C5_FRETE suma estos importes ya redondeados, la cabecera es exactamente
// la suma de lo que se ve en la grilla.
//-----------------------------------------------------------------------------
Static Function FlVlLin(cxProd, nxQtd)

	Local nxTar := 0

	If Type("M->C5_XFRETE") == "U"
		Return 0
	EndIf

	nxTar := M->C5_XFRETE

	If ValType(nxTar) != "N" .Or. nxTar <= 0
		Return 0
	EndIf

	// nxFlFact vale 1 en el modo normal, asi que esto es el peso por la tarifa
	// de siempre. Con el modo "camion completo" reparte el viaje entre las
	// lineas segun lo que pesa cada una. Ver FlFactor().
Return Round(U_FlPeso(cxProd, nxQtd) * nxTar * FlFactor(), FlDec("C6_XVLFRE", 2))

//-----------------------------------------------------------------------------
// U_FlCamio - Que tipo de camion de la ZAD atiende un peso dado.
//
// Devuelve el codigo, o vacio si no hay con que atenderlo.
//
// SI EL PESO SE PASA DE TODOS LOS RANGOS, DEVUELVE EL CAMION MAS GRANDE.
//
// Antes devolvia vacio y el pedido se quedaba con el camion que tuviera, que
// podia ser el de 5 TON para 40.000 kg: la tarifa no tenia nada que ver con el
// viaje y nadie lo notaba, porque el flete igual salia con un numero. Ahora al
// menos cobra la tarifa del camion mas grande que existe, que es la respuesta
// menos equivocada, y FlRecCab avisa que el pedido se paso del tope.
//
// SI EL PESO CAE EN UN HUECO, DEVUELVE EL SIGUIENTE CAMION QUE LO AGUANTA.
//
// Un hueco -o un peso menor que el rango mas chico- es un maestro incompleto,
// no un pedido raro. Antes se mantenia el camion vigente, que podia quedarle
// chico al pedido y cobrarle una tarifa que no correspondia. Ahora se sube al
// camion de menor tope entre los que soportan ese peso: 15.000 kg con un hueco
// entre 8.000 y 27.000 se van al de 30.000. El salto puede ser grande, pero
// nunca cobra de menos, y el aviso sigue saliendo para que carguen los rangos
// que faltan.
//
// Para el modo "camion completo" (C5_XFLEMOD = 2) esto es ademas lo que hace
// que el parametro funcione: con el camion chico el tope quedaba POR DEBAJO
// del peso real y el modo no se aplicaba nunca.
//
// Devuelve el PRIMERO que encuentra. Con los rangos bien cargados eso es
// suficiente porque solo hay uno; si hubiera dos, el resultado dependeria del
// orden de lectura y por eso el diagnostico controla el solapamiento.
//
// lxTope, nxMayor y lxHueco vuelven POR REFERENCIA, para que FlRecCab pueda
// avisar con el numero concreto sin tener que recorrer la ZAD otra vez.
// lxTope y lxHueco nunca vuelven los dos en .T.: o se paso de todos, o cayo
// entre dos.
//-----------------------------------------------------------------------------
User Function FlCamio(nxPeso, lxTope, nxMayor, lxHueco)

	Local axArea := GetArea()
	Local cxRet  := ""
	Local cxMay  := ""
	Local cxSig  := ""
	Local nxSigue := 0

	Default nxPeso  := 0
	Default lxTope  := .F.
	Default nxMayor := 0
	Default lxHueco := .F.

	lxTope  := .F.
	lxHueco := .F.
	nxMayor := 0

	If nxPeso <= 0
		Return ""
	EndIf

	If Select("ZAD") == 0 .And. !ChkFile("ZAD")
		Return ""
	EndIf

	ZAD->(dbSetOrder(1))
	ZAD->(dbGoTop())

	While !ZAD->(Eof())

		If ZAD->ZAD_FILIAL == xFilial("ZAD")

			If nxPeso >= ZAD->ZAD_PESOIN .And. nxPeso <= ZAD->ZAD_PESOFI
				cxRet := ZAD->ZAD_CODIGO
				Exit
			EndIf

			// El tope de la tabla, por si el peso termina pasandose de todos.
			// Se va quedando con el mayor ZAD_PESOFI del barrido.
			If ZAD->ZAD_PESOFI > nxMayor
				nxMayor := ZAD->ZAD_PESOFI
				cxMay   := ZAD->ZAD_CODIGO
			EndIf

			// El siguiente que lo aguanta, por si el peso cae en un hueco: de
			// todos los camiones cuyo tope alcanza, el de tope MAS CHICO. Un
			// solo criterio resuelve los dos casos: el hueco entre dos rangos y
			// el peso mas chico que el rango mas chico.
			If ZAD->ZAD_PESOFI >= nxPeso .And. ;
			   (nxSigue == 0 .Or. ZAD->ZAD_PESOFI < nxSigue)
				nxSigue := ZAD->ZAD_PESOFI
				cxSig   := ZAD->ZAD_CODIGO
			EndIf

		EndIf

		ZAD->(dbSkip())

	End

	// Si hubo Exit, el barrido quedo a medias y nxMayor no sirve: se limpia
	// para que nadie lo lea como si fuera el tope de la tabla.
	//
	// El orden de los dos casos no es casual: si el peso se paso de TODOS, no
	// hay ningun camion con tope suficiente y cxSig queda vacio solo. Asi que
	// preguntar primero por el hueco no le roba el caso al tope.
	If !Empty(cxRet)
		nxMayor := 0
	ElseIf !Empty(cxSig)
		cxRet   := cxSig
		lxHueco := .T.
		nxMayor := 0
	ElseIf !Empty(cxMay) .And. nxPeso > nxMayor
		cxRet  := cxMay
		lxTope := .T.
	EndIf

	RestArea(axArea)

Return cxRet

//-----------------------------------------------------------------------------
// FlModo - Como se cobra el flete: "1" por el peso real de los productos, "2"
// por el tope del camion.
//
// LO DECIDE EL CAMPO C5_XFLEMOD DEL PEDIDO, que nace en "2" por su X3_RELACAO.
// Vale para los dos caminos de alta: A410Inclui inicializa los memvar con los
// inicializadores del diccionario -RegToMemory("SC5", .T., .F.), mata410.prx
// linea 1085-, y por ahi entran tanto la pantalla como el ExecAuto. El vendedor
// lo puede pasar a "1" mientras carga y el X3_VALID rehace todo.
//
// EL VACIO SON DOS CASOS DISTINTOS Y SE RESUELVEN AL REVES:
//
//   El campo NO ESTA en el diccionario  ->  "1". La instalacion quedo a medio
//   camino -RPO subido sin correr U_InsPrFl-, y ahi lo correcto es comportarse
//   como antes de este cambio y no cobrarle a nadie el viaje completo sin que
//   nadie lo haya elegido.
//
//   El campo ESTA y viene VACIO  ->  "2". Es un pedido grabado antes de que el
//   campo existiera; al recalcularlo se le aplica la regla del negocio, que es
//   cobrar el viaje.
//
// NO HAY PARAMETRO. MV_XFLEMOD existio en la primera version de este cambio y
// se saco: con el campo inicializado por el diccionario no se leia nunca, y un
// parametro que no decide nada es un parametro que alguien va a mover creyendo
// que si. El interruptor general sigue siendo MV_XFLECOM.
//-----------------------------------------------------------------------------
Static Function FlModo()

	If Type("M->C5_XFLEMOD") == "U"
		Return "1"
	EndIf

Return IIf(AllTrim(M->C5_XFLEMOD) == "1", "1", "2")

//-----------------------------------------------------------------------------
// FlTopeCa - Hasta cuanto carga un tipo de camion: su ZAD_PESOFI.
//
// Devuelve 0 si no hay codigo, si no existe el maestro o si el camion no esta:
// el cero hace que FlRecCab se quede con el peso real, que es la falla segura.
//-----------------------------------------------------------------------------
Static Function FlTopeCa(cxCamion)

	Local axArea := GetArea()
	Local nxRet  := 0

	Default cxCamion := ""

	If Empty(AllTrim(cxCamion))
		Return 0
	EndIf

	If Select("ZAD") == 0 .And. !ChkFile("ZAD")
		Return 0
	EndIf

	ZAD->(dbSetOrder(1))

	If ZAD->(dbSeek(xFilial("ZAD") + PadR(AllTrim(cxCamion), FlTam("ZAD_CODIGO"))))
		nxRet := ZAD->ZAD_PESOFI
	EndIf

	RestArea(axArea)

Return IIf(ValType(nxRet) == "N", nxRet, 0)

//-----------------------------------------------------------------------------
// FlFactor - El factor del modo de cobro que dejo FlRecCab.
//
// Vale 1 en el modo normal, asi que FlVlLin multiplica por uno y el flete de la
// linea es el peso por la tarifa de siempre.
//
// Existe como funcion y no se lee el Static directo porque FlVlLin la llama
// tambien desde el disparador del item, y asi hay un solo lugar donde proteger
// el valor si alguna vez queda en algo que no es numero.
//-----------------------------------------------------------------------------
Static Function FlFactor()

	If ValType(nxFlFact) != "N" .Or. nxFlFact <= 0
		Return 1
	EndIf

Return nxFlFact

//-----------------------------------------------------------------------------
// FlRetira - El cliente retira la mercaderia en el almacen: no hay flete.
//
// SE REUSA EL CAMPO VIEJO C5_XRECALM en vez de crear uno nuevo: ya esta en la
// pantalla y la gente lo conoce.
//
// CUAL ES EL VALOR QUE RETIRA, Y COMO SE DEFINIO
//
// "2" es RETIRA EN ALMACEN, o sea SIN flete. Lo define el X3_CBOX del campo,
// que en pantalla dibuja "2 - SI": la pregunta es "Recoge Alm?" y la respuesta
// SI es el valor 2. Confirmado por el usuario el 01/10/2026 mirando el pedido.
//
// NO CONFIAR EN ValFleEx.prw PARA ESTO. La rutina vieja de flete por deposito
// calcula cuando vale "2" -linea 31- y su docstring dice "'2' = Envio a
// destino". Parece lo contrario, pero es otro negocio: ValFleEx cobra
// NNR_XFRETE, el flete del DEPOSITO DESTINO, o sea el traslado hasta el
// deposito donde el cliente va a retirar. Que cobre justo cuando retira es
// coherente. El comentario de esa rutina esta mal redactado, nada mas.
//
// Me guie por ese comentario el 30/09 y quedo al reves. La etiqueta del combo
// es la fuente, porque es lo que el vendedor lee cuando elige.
//
// Solo bloquea con un "2" explicito. Vacio o cualquier otro valor calculan
// flete: mismo criterio que con C5_TIPO, el caso dudoso cae del lado de
// calcular.
//
// EL FLETE SE HABILITA, NO SE APAGA. El campo nace en "2" -retira- y asi queda:
// decision del usuario del 01/10/2026, porque la MAYORIA de los pedidos de
// TOTALPEC no lleva flete. El vendedor lo pone en "1" en los que si.
//
// Por eso el default NO se toca, y por eso tampoco hay que alarmarse si un
// pedido recien abierto muestra flete cero: es el estado normal.
//-----------------------------------------------------------------------------
Static Function FlRetira()

	Local uxVal := GetMemVar("C5_XRECALM")

Return ValType(uxVal) == "C" .And. AllTrim(uxVal) == "2"

//-----------------------------------------------------------------------------
// FlFleAnt - El pedido GRABADO ya tiene el flete cobrado ADENTRO del precio.
//
// Es la pregunta que decide si a un pedido con C5_XFLEMOD vacio hay que dejarlo
// quieto. Se contesta con DOS campos de la SC5, y el orden importa:
//
//   1) C5_FRETE distinto de cero -> NO. El flete esta APARTE, en el campo
//      estandar: este pedido es del circuito nuevo aunque el modo este vacio.
//      Es el caso de la copia y del remito de la venta futura.
//
//   2) C5_XFRETE mayor que cero -> SI. Esa es la tarifa con la que M410AGRV
//      prorrateaba el flete adentro de C6_PRUNIT, C6_PRCVEN y C6_VALOR: el PE
//      viejo dispara con "if M->C5_XFRETE > 0", asi que la tarifa grabada ES la
//      marca de que el prorrateo corrio.
//
//   3) Los dos en cero -> NO. Pedido viejo sin flete: no hay nada que cobrar
//      dos veces, asi que se le puede agregar productos y cobrarle flete.
//
// SE LEE EL REGISTRO, NO LA MEMORIA, y es a proposito. El motor escribe su
// tarifa en M->C5_XFRETE apenas recalcula; si se mirara la memoria, un pedido
// que arranco habilitado -caso 3- se apagaria solo en la pasada siguiente, en
// cuanto el motor le pusiera la tarifa. El registro no se mueve hasta grabar,
// asi que la respuesta es la misma durante toda la edicion.
//
// En COPIAR y en MODIFICAR la SC5 esta posicionada en el pedido del browse, que
// es el que hay que mirar. En el alta no, y por eso FlActiv ya la excluye antes
// de llamar aca.
//
// Con FieldPos de por medio los dos campos: C5_XFRETE es personalizado y
// C5_FRETE podria no estar en un diccionario recortado. Si falta alguno la
// respuesta es NO, que deja el motor andando: el caso dudoso cae del lado de
// calcular, el mismo criterio que C5_TIPO y que FlRetira.
//-----------------------------------------------------------------------------
Static Function FlFleAnt()

	Local nxTar := 0
	Local nxFle := 0
	Local nxPos := 0

	If Select("SC5") == 0 .Or. SC5->(Eof())
		Return .F.
	EndIf

	nxPos := SC5->(FieldPos("C5_FRETE"))

	If nxPos > 0
		nxFle := SC5->(FieldGet(nxPos))
	EndIf

	nxPos := SC5->(FieldPos("C5_XFRETE"))

	If nxPos > 0
		nxTar := SC5->(FieldGet(nxPos))
	EndIf

	If ValType(nxFle) != "N" .Or. ValType(nxTar) != "N"
		Return .F.
	EndIf

	// Flete aparte: circuito nuevo, no se toca el motor.
	If Round(nxFle, 2) != 0
		Return .F.
	EndIf

Return Round(nxTar, 2) > 0

//-----------------------------------------------------------------------------
// FlActiv - Interruptor general del bloque de flete.
//
// Se lee por defecto en "N": si el parametro todavia no existe, el pedido se
// comporta exactamente como antes de compilar esto. Es lo que permite subir el
// RPO sin tocar la operacion.
//
// Tambien deja afuera todo lo que no sea venta normal. Cobrarle flete a una
// devolucion o a una bonificacion no tiene sentido, y es el mismo criterio con
// el que la MIT044 acota la composicion del precio.
//-----------------------------------------------------------------------------
Static Function FlActiv()

	Local uxTipo := Nil
	Local cxTipo := ""
	Local lxCopia := FWIsInCallStack("A410COPIA")

	If AllTrim(SuperGetMV("MV_XFLECOM", .F., "N")) != "S"
		Return .F.
	EndIf

	// SEGUNDO PEDIDO DE LA VENTA FUTURA: SE COPIA, NO SE RECALCULA.
	//
	// Al facturar una venta futura (C5_DOCGER = "3"), A468RemFut arma un
	// segundo pedido: el del remito, C5_DOCGER = "2".
	//
	// Desde el 22/10/2026 ese pedido queda IGUAL QUE EL PRIMERO. El punto de
	// entrada COMPRA ANTICIPADA\A468RMFUT.PRW copia de la SC6 los precios y los
	// descuentos -antes los forzaba a 1, con un MsSeek que posicionaba la linea
	// original y despues no la leia- y de la SC5 la moneda con su cotizacion, el
	// flete, el peso bruto, el tipo de flete y los tres codigos de logistica.
	//
	// POR ESO EL MOTOR SE SALE, y no porque no haya flete que calcular: ya esta
	// calculado, es el del primer pedido. Si recalculara y una tarifa de la Z21
	// hubiera cambiado -o el peso cayera en otro rango de camion- el remito
	// saldria con un flete distinto al de la venta que lo origino, y esa
	// diferencia no la explica nadie.
	//
	// Es el mismo resguardo que usan M410LiOk.tlpp, PrAplica() del bloque de
	// precio y las rutinas viejas de prorrateo, con la misma expresion.
	If FWIsInCallStack("A468RemFut")
		Return .F.
	EndIf

	// Solo el Pedido de Venta. MaTabPrVen y los campos de la SC5 los tocan
	// otras rutinas -presupuesto, punto de venta, contratos, integraciones- y
	// el flete por peso esta definido para el pedido y nada mas.
	If !FWIsInCallStack("MATA410")
		Return .F.
	EndIf

	// PEDIDO ANTERIOR AL PASE: NO SE LE TOCA NADA.
	//
	// Hasta este desarrollo el flete de TOTALPEC lo cobraba el punto de entrada
	// M410AGRV, que lo metia ADENTRO del precio del item -C6_PRUNIT, C6_PRCVEN,
	// C6_VALOR- y dejaba C5_FRETE en cero. Esos pedidos ya tienen el flete
	// cobrado y se facturan bien tal como estan grabados.
	//
	// Si este motor los recalculara les pondria el flete OTRA VEZ, ahora en
	// C5_FRETE, y el cliente lo pagaria dos veces: una adentro del precio y una
	// aparte en la factura.
	//
	// EL DISCRIMINADOR ES C5_XFLEMOD VACIO, y es confiable: el campo nace en "2"
	// por su X3_RELACAO, y A410Inclui aplica los inicializadores en los DOS
	// caminos de alta -pantalla y ExecAuto-. Un pedido con el campo vacio solo
	// puede ser uno grabado antes de que el campo existiera.
	//
	// Se exige ademas que NO sea un alta: si alguna vez un camino de alta no
	// aplicara el X3_RELACAO, el pedido nuevo tiene que calcular flete igual, y
	// de COMO cobrarlo se encarga FlModo.
	//
	// LA COPIA ENTRA AL CONTROL, Y HAY QUE PEDIRLO APARTE.
	//
	// A410Copia pone INCLUI := .T. -mata410.prx linea 3052-, asi que sin lxCopia
	// la copia pasaria por un alta y el control de arriba no se evaluaria nunca.
	//
	// Y eso importa porque la copia de un pedido VIEJO trae los precios con el
	// flete YA ADENTRO: A410Copia los lee de la SC6 tal cual estan grabados.
	// Alcanzaba con confirmar una linea -M410ACDL-, borrar una -M410lDel-, cambiar
	// un producto o una cantidad -disparadores del item- o tocar ruta, distancia,
	// camion o Recoge Alm, y el flete se cobraba DOS VECES: una adentro del precio
	// y una aparte en C5_FRETE. Solo se salvaba el que copiaba y grababa sin tocar
	// nada, porque no hay recalculo al grabar.
	//
	// El string es el mismo que usa M410AGRV.prw, que ya corre asi en produccion.
	//
	// Entrar al control NO ES LO MISMO QUE APAGARSE. Hasta el 13/12 era lo mismo,
	// porque el control era solo el campo vacio. Desde el 14/12 la copia se apaga
	// unicamente si el pedido que se copio tiene el flete adentro del precio, que
	// es lo que contesta FlFleAnt(). Sigue abajo.
	//
	// EL CAMPO VACIO NO ALCANZA PARA DECIR "ES VIEJO" (14/12/2026)
	//
	// Hasta hoy el campo vacio apagaba el motor por si solo. Resulto demasiado:
	// HAY PEDIDOS NUEVOS QUE NACEN CON EL CAMPO VACIO y tienen el flete bien
	// cobrado aparte en C5_FRETE.
	//
	// Pasa en los dos caminos que no aplican inicializadores:
	//
	//   - LA COPIA. A410Copia hace RegToMemory("SC5", .F., .F.) -mata410.prx
	//     linea 3088- y despues blanquea a mano nota, serie, OS, pedido de
	//     exportacion y los campos del GCT. El modo lo HEREDA del original tal
	//     cual: si el original lo tenia vacio, la copia nace vacia.
	//
	//   - EL REMITO DE LA VENTA FUTURA. A468RMFUT.PRW lo copia con PonerCab,
	//     asi que tambien hereda el vacio del primer pedido.
	//
	// Una vez que uno nace vacio, el vacio se propaga en cadena: copia de la
	// copia, remito de la copia. En PATAGONIA quedaron 12 pedidos asi entre el
	// 04/12 y el 13/12, TODOS con su flete nuevo bien calculado -tarifa 0,04,
	// peso 1.000, flete 200-, y el motor los trataba como viejos: al copiarlos o
	// modificarlos el item que se agregaba salia con Peso Item 0,00 y Flete Item
	// 0,0000, porque U_FlPeso y U_FlVlFre se salen por aca. Reporte del usuario
	// del 14/12/2026, sobre la copia del 024035.
	//
	// LO QUE DE VERDAD HAY QUE PREGUNTAR ES SI EL FLETE YA ESTA COBRADO ADENTRO
	// DEL PRECIO, que es el unico motivo por el que no hay que recalcular. Eso
	// lo contesta FlFleAnt() leyendo el pedido GRABADO, y con eso el candado
	// queda como lo pidio el usuario el 14/12/2026:
	//
	//   "si fuera antiguo y no tiene flete deberia dejar adicionar productos y
	//    flete, pero si es antiguo y tiene flete no deberia dejar"
	//
	// En produccion la cuenta cierra sola: de los 34.488 pedidos vivos, 10.670
	// tienen C5_XFRETE > 0 -esos quedan apagados, son los que llevan el flete
	// adentro del precio- y 23.818 estan en cero, asi que se les va a poder
	// agregar productos y cobrarles flete nuevo. Ninguno tiene C5_FRETE cargado,
	// porque el circuito viejo nunca uso ese campo.
	//
	// SE SIGUE EXIGIENDO QUE NO SEA UN ALTA PURA, y ahora importa mas que antes:
	// en el alta SC5-> esta posicionada en cualquier registro del browse, asi
	// que FlFleAnt() estaria leyendo un pedido ajeno. El alta de verdad no
	// necesita el control: nace con el campo en "2" por su X3_RELACAO.
	//
	// LA COPIA SIGUE ENTRANDO AL CONTROL -por eso lxCopia-, pero ya no se apaga
	// por ser copia: se apaga solo si el pedido que copio tiene el flete adentro
	// del precio. La copia de un pedido viejo SIN flete ahora calcula, que es
	// justo lo que faltaba.
	//
	// ES PERMANENTE PARA ESE PEDIDO. El campo tiene X3_WHEN = INCLUI, asi que ya
	// no se puede editar a mano. Para habilitarle el flete nuevo a un pedido
	// viejo que SI lo tiene adentro del precio hay que sacarselo primero del
	// precio y despues sellarle el campo desde afuera.
	If Type("M->C5_XFLEMOD") == "C" .And. Empty(AllTrim(M->C5_XFLEMOD)) .And. ;
	   !(Type("INCLUI") == "L" .And. INCLUI .And. !lxCopia) .And. FlFleAnt()
		Return .F.
	EndIf

	// Venta normal. Cobrarle flete a una devolucion o a una bonificacion no
	// tiene sentido, y es el mismo criterio con el que la MIT044 acota la
	// composicion del precio.
	//
	// Se EXCLUYEN los tipos conocidos en vez de exigir "N", el mismo criterio y
	// por el mismo motivo que PrAplica en OM010PRC.prw: si no se puede saber el
	// tipo, el caso raro cae del lado de calcular. Exigir "N" hace que un
	// C5_TIPO vacio apague el flete en una venta normal sin avisar.
	uxTipo := GetMemVar("C5_TIPO")
	cxTipo := IIf(ValType(uxTipo) == "C", AllTrim(uxTipo), "")

	If cxTipo == "D" .Or. cxTipo == "B" .Or. cxTipo == "C"
		Return .F.
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// FlMem - Lectura segura de una variable M-> de la enchoice del pedido.
//-----------------------------------------------------------------------------
Static Function FlMem(cxVar)

	Local uxVal := GetMemVar(cxVar)

Return IIf(ValType(uxVal) == "C", uxVal, "")

//-----------------------------------------------------------------------------
// FlMoeda - Moneda del pedido. Con 1 -la local- no hay nada que convertir.
//-----------------------------------------------------------------------------
Static Function FlMoeda()

	Local uxVal := GetMemVar("C5_MOEDA")

Return IIf(ValType(uxVal) == "N" .And. uxVal > 0, uxVal, 1)

//-----------------------------------------------------------------------------
// FlEmis - Fecha del pedido, que es la cotizacion que corresponde usar. Un
// pedido viejo tiene que seguir convirtiendo con la cotizacion de su dia.
//-----------------------------------------------------------------------------
Static Function FlEmis()

	Local uxVal := GetMemVar("C5_EMISSAO")

Return IIf(ValType(uxVal) == "D" .And. !Empty(uxVal), uxVal, dDataBase)

//-----------------------------------------------------------------------------
// FlCpoA1 - Un campo del cliente POSICIONADO. Con FieldPos de por medio: si el
// campo no existiera en este diccionario devuelve vacio en vez de abortar.
//-----------------------------------------------------------------------------
Static Function FlCpoA1(cxCampo)

	Local nxPos := SA1->(FieldPos(cxCampo))

Return IIf(nxPos > 0, SA1->(FieldGet(nxPos)), "")

//-----------------------------------------------------------------------------
// FlPosCp - Posicion de un campo en la grilla.
//-----------------------------------------------------------------------------
Static Function FlPosCp(cxCampo)
Return aScan(aHeader, {|x| AllTrim(x[2]) == cxCampo})

//-----------------------------------------------------------------------------
// FlDec - Decimales de un campo, con default.
//
// Con ValType de por medio: si el campo no existiera en el diccionario, TamSX3
// devuelve algo que no es array y el [2] reventaria adentro del pedido.
//-----------------------------------------------------------------------------
Static Function FlDec(cxCampo, nxDef)

	Local axTam := TamSX3(cxCampo)

	If ValType(axTam) == "A" .And. Len(axTam) >= 2 .And. ValType(axTam[2]) == "N"
		Return axTam[2]
	EndIf

Return nxDef

//-----------------------------------------------------------------------------
// FlTam - Tamano de un campo, con el mismo resguardo.
//-----------------------------------------------------------------------------
Static Function FlTam(cxCampo)

	Local axTam := TamSX3(cxCampo)

	If ValType(axTam) == "A" .And. Len(axTam) >= 1 .And. ValType(axTam[1]) == "N"
		Return axTam[1]
	EndIf

Return 0

//-----------------------------------------------------------------------------
// FlCuenta - Cuantos registros tiene una tabla, como texto listo para el aviso.
//-----------------------------------------------------------------------------
Static Function FlCuenta(cxAlias)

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

//-----------------------------------------------------------------------------
// FlCodigo - Codigos cargados en un maestro de logistica.
//-----------------------------------------------------------------------------
Static Function FlCodigo(cxAlias)

	Local axArea := GetArea()
	Local axRet  := {}
	Local cxCpo  := cxAlias + "_CODIGO"

	If Select(cxAlias) == 0 .And. !ChkFile(cxAlias)
		Return {}
	EndIf

	(cxAlias)->(dbSetOrder(1))
	(cxAlias)->(dbGoTop())
	While !(cxAlias)->(Eof())
		If (cxAlias)->(FieldGet(FieldPos(cxAlias + "_FILIAL"))) == xFilial(cxAlias)
			AAdd(axRet, (cxAlias)->(FieldGet(FieldPos(cxCpo))))
		EndIf
		(cxAlias)->(dbSkip())
	End

	RestArea(axArea)

Return axRet

//-----------------------------------------------------------------------------
// FlAvisa - Aviso al vendedor, una sola vez por pedido Y POR CANAL.
//
// Dos canales, porque son dos problemas distintos y pueden pasar juntos: el
// camion que cambio solo (canal CAMION) y la combinacion sin tarifa (canal
// TARIFA). Con un solo contador el segundo aviso no salia nunca, y justo el
// que no salia era el que deja el pedido sin flete.
//
// Uno por pedido y por canal: el cartel no puede salir en cada recalculo
// mientras se cargan los items.
//
// En ejecucion automatica -venta futura, efectivizar presupuesto, integraciones-
// no hay nadie para cerrar la ventana: ahi solo se deja escrito.
//-----------------------------------------------------------------------------
Static Function FlAvisa(cxTexto, cxCanal)

	Local cxPed := ""

	Default cxCanal := "CAMION"

	If Type("M->C5_NUM") != "U"
		cxPed := AllTrim(M->C5_NUM)
	EndIf

	FlLog(cxTexto)

	If cxCanal == "TARIFA"
		If cxPed == cxAviTar
			Return NIL
		EndIf
		cxAviTar := cxPed
	Else
		If cxPed == cxAviPed
			Return NIL
		EndIf
		cxAviPed := cxPed
	EndIf

	If !IsBlind()
		Aviso("Flete", cxTexto, {"Ok"}, 2)
	EndIf

Return NIL

//-----------------------------------------------------------------------------
// FlLog - Deja constancia en el mismo archivo que usan las rutinas de
// instalacion, \system\PRFL_LOG.txt.
//
// Abre y cierra en cada linea: si el pedido cae, lo escrito hasta ese momento
// ya esta en disco, que es justo cuando el log sirve para algo.
//-----------------------------------------------------------------------------
Static Function FlLog(cxTexto)

	Local cxArq := "\system\PRFL_LOG.txt"
	Local cxLin := ""
	Local nxHdl := 0

	cxLin := DToC(Date()) + " " + Time() + "  FLETE  " + ;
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
