#Include 'Protheus.ch'
#Include 'Parmtype.ch'
#Include 'FileIO.ch'
#Include 'TopConn.ch'

/*
=============================================================================
=== Programa = INSPRFL  = Autor = ERICK ETCHEVERRY = Fecha = 10/09/2026  ===
=============================================================================
=== Desc.    = Crea el diccionario del desarrollo Composicion de Precio   ===
===          = y Flete por Peso (MIT044 - TOTALPEC):                      ===
===          =                                                            ===
===          = SEIS TABLAS NUEVAS (SX2 / SX3 / SIX)                       ===
===          =   ZAA - Canales de venta          codigo + % + tipo        ===
===          =   ZAB - Jerarquia de cliente      codigo + % + tipo        ===
===          =   ZAC - Categoria de credito      codigo + % + tipo        ===
===          =   ZAD - Tipo de camion            codigo + rango de peso   ===
===          =   ZAE - Rutas                     codigo + descripcion     ===
===          =   ZAF - Distancias                codigo + rango de km     ===
===          =                                                            ===
===          = CAMPOS EN TABLAS ESTANDAR                                  ===
===          =   SA3  A3_XCANAL                                           ===
===          =   SA1  A1_XJERARQ A1_XCATCR A1_XCAMPA A1_XRUTPA A1_XDISPA  ===
===          =   SE4  E4_XPERC E4_XTIPO                                   ===
===          =   SC5  C5_XCAMION C5_XRUTAFL C5_XDISTFL C5_XCAMMAN         ===
===          =        C5_XCANAL C5_XJERARQ C5_XCATCR C5_XCONDPG           ===
===          =        C5_XDETPRC C5_XFLEMOD                               ===
===          =   SC6  C6_XPESO C6_XVLFRE                                  ===
===          =                                                            ===
===          = PARAMETROS                                                 ===
===          =   MV_XPRCCOM  S/N   enciende la composicion del precio     ===
===          =   MV_XCALPRC  1/2   1 multiplicativo   2 aditivo           ===
===          =   MV_XMAXDES  N     tope de descuento acumulado, en %      ===
===          =                                                            ===
===          = Los campos se crean COPIANDO un campo plantilla del propio ===
===          = diccionario, para heredar picture, X3_USADO y X3_RESERV    ===
===          = validos del ambiente. Un campo armado desde cero con esos  ===
===          = dos en blanco NO SE MUESTRA en pantalla: es la falla mas   ===
===          = comun al crear campos por programa. La plantilla se elige  ===
===          = de una lista separada por "|" y gana la primera que exista.===
===          =                                                            ===
=== Uso      = 1) U_InsPrFl()     -> diccionario + AMPLIA los existentes  ===
===          = 2) Salir y volver a entrar al sistema (recarga diccionario)===
===          = 3) U_CriaTbPF()    -> crea / altera las tablas fisicas     ===
===          = 4) Registrar los mantenedores en el menu de SIGAFAT        ===
===          = 5) U_CargPrFl()    -> carga ZAD/ZAE/ZAF desde el combo     ===
===          = 6) U_MigZ12Ge()    -> genera el mapeo, no escribe tablas   ===
===          = 7) U_MigZ12Ap()    -> carga ZAB/ZAC y traduce la SA1       ===
===          = 8) Cargar ZAA a mano y completar los % de todos            ===
===          = 9) U_RevFKVer()    -> verifica sin escribir                ===
===          =10) U_RevFKApl()    -> engancha F3 y validaciones           ===
===          =11) Salir y volver a entrar                                 ===
===          =12) Recien ahi poner MV_XPRCCOM en S                        ===
===          =                                                            ===
=== Codigos  = El codigo nuevo tiene SEIS posiciones, y como se llega a   ===
===          = el depende de como sean las claves DE TODO EL MAESTRO:     ===
===          =                                                            ===
===          =   Todas numericas -> RELLENO CON CEROS A LA IZQUIERDA      ===
===          =        01 -> 000001     001 -> 000001                      ===
===          =        Conserva la identidad: el 01 se reconoce dentro     ===
===          =        del 000001, no depende del orden y se revierte      ===
===          =        sacando los ceros.                                  ===
===          =                                                            ===
===          =   Alguna con letras -> CORRELATIVO NUMERICO                ===
===          =        A -> 000001   B -> 000002   C -> 000003             ===
===          =        Rellenar daria "00000A", que mezcla relleno con     ===
===          =        letra y no se parece a un codigo de maestro.        ===
===          =                                                            ===
===          = El criterio se decide sobre el CONJUNTO y no valor por     ===
===          = valor, para que no convivan los dos en un mismo maestro:   ===
===          = mezclados, una clave "1" daria "000001" por relleno y una  ===
===          = clave "A" daria "000001" por correlativo. Dos registros    ===
===          = distintos con el mismo codigo, y sin ningun error.         ===
===          =                                                            ===
===          = Medido el 11/09/2026:                                      ===
===          =   Z2 -> ZAB   001 002 003 004        relleno               ===
===          =   Z1 -> ZAC   A B C E N              correlativo           ===
===          =   Z21/combo   01 a 07                relleno               ===
===          = Sin colisiones y sin huerfanos en ninguno de los dos.      ===
===          =                                                            ===
===          = Que se traduce:                                            ===
===          =   ZAD ZAE ZAF -> Z21 (3 campos) y SC5 (3 campos), en       ===
===          =                  U_CargPrFl. Incluye pedidos historicos.   ===
===          =   ZAB ZAC     -> SA1 (2 campos), en U_MigZ12Ap.            ===
===          =   ZAA         -> nace limpio, no hay nada que traducir.    ===
===          =                                                            ===
=== Ojo      = LOS CODIGOS SON C,6 COMO DICE EL MIT044. Pero el ambiente  ===
=== 10/09/26 = ya tiene varios de estos campos creados MAS CHICOS, y sin  ===
===          = maestro -algunos resuelven con un combo-. Medido contra el ===
===          = diccionario real:                                          ===
===          =   A1_XJERARQ  C,3   ->  hay que ampliar a C,6              ===
===          =   A1_XCATCR   C,1   ->  hay que ampliar a C,6              ===
===          =   C5_XCAMION  C,2   ->  hay que ampliar a C,6              ===
===          =   C5_XRUTAFL  C,2   ->  hay que ampliar a C,6              ===
===          =   C5_XDISTFL  C,2   ->  hay que ampliar a C,6              ===
===          =   Z21_CAMION / Z21_RUTA / Z21_DISTAN  C,2  ->  C,6         ===
===          =   B1_XPESO    N,10,3  existe, no se toca                   ===
===          =   C5_XFRETE   N,12,2  C5_FRETE N,12,2  C5_PBRUTO N,11,4    ===
===          =                                                            ===
===          = Ampliar el campo NO alcanza. El valor viejo queda adentro  ===
===          = rellenado con espacios -el "01" de camion pasa a "01    "- ===
===          = y ese no tiene por que ser el codigo del maestro nuevo.    ===
===          = Por eso hay un paso de HOMOLOGACION, que traduce cada      ===
===          = valor viejo al codigo nuevo antes de encender la           ===
===          = validacion. El mapeo esta en el documento de homologacion, ===
===          = no en este fuente: es una decision de negocio.             ===
=============================================================================
=== Doc      = Documentacion\Homologacion de Codigos - Precio y Flete     ===
===          = (TOTALPEC).html                                            ===
===          = Documentacion\Implantacion - Precio y Flete (TOTALPEC).html===
===          =                                                            ===
=== Log      = TODO lo que estas rutinas hacen queda en                   ===
===          =   \system\PRFL_LOG.txt                                     ===
===          = con fecha, hora, empresa, sucursal y usuario de cada        ===
===          = corrida. Ahi estan los valores ANTERIORES de cada X3_F3,   ===
===          = X3_VALID y X3_RELACAO, cada traduccion de codigo y cada    ===
===          = campo salteado: es lo que permite reconstruir o revertir.  ===
===          = El archivo se acumula, no se pisa entre corridas.           ===
===          =                                                            ===
===          = Los pasos 1 y 3 se ejecutan con el ambiente EN EXCLUSIVA.  ===
===          = El paso 3 ALTERA las tablas fisicas SA1, SA3, SE4, SC5 y   ===
===          = SC6 para agregarles las columnas nuevas: nadie puede estar ===
===          = operando.                                                  ===
===          =                                                            ===
=== Ojo      = Este fuente SOLO crea el diccionario. No calcula precio ni ===
===          = flete: eso va en las etapas siguientes del desarrollo.     ===
===          = Mientras MV_XPRCCOM siga en N, nada de esto altera un      ===
===          = precio existente.                                          ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=== Base     = MIT044 - Especificacion de Personalizacion - Totalpec -    ===
===          = Composicion de Precio y Flete                              ===
=============================================================================
*/

//-----------------------------------------------------------------------------
// U_InsPrFl - Crea SX2 / SX3 / SIX de las seis tablas nuevas, los campos en
//              las tablas estandar y los tres parametros.
// (17/09/2026: antes se llamaba U_CriaPrFl. Lleva el nombre del fuente, INSPRFL.prw)
//-----------------------------------------------------------------------------
User Function InsPrFl()

	Local axArea  := GetArea()
	Local cxEnter := Chr(13) + Chr(10)
	Local nxTabs  := 0
	Local nxCpos  := 0
	Local nxIdx   := 0
	Local nxStd   := 0
	Local nxAmp   := 0
	Local nxPar   := 0

	If !MsgYesNo("Se va a crear el diccionario de Composicion de Precio y Flete:" + cxEnter + ;
	             "seis tablas nuevas -ZAA a ZAF-, los campos propios en SA1," + cxEnter + ;
	             "SA3, SE4, SC5 y SC6, y los parametros MV_XPRCCOM," + cxEnter + ;
	             "MV_XCALPRC y MV_XMAXDES." + cxEnter + cxEnter + ;
	             "El ambiente tiene que estar en EXCLUSIVA." + cxEnter + cxEnter + ;
	             "Confirma?", "Diccionario Precio y Flete")
		RestArea(axArea)
		Return
	EndIf

	// Con el diccionario en base (StartSysInDB=1) los SX* NO vienen abiertos
	// como workarea, y dbSelectArea("SX2") revienta con
	//   "Alias does not exist: SX2".
	// Se abren explicitamente antes de tocarlos.
	If !AbreDic("SX2") .Or. !AbreDic("SX3") .Or. !AbreDic("SIX") .Or. !AbreDic("SX6")
		RestArea(axArea)
		Return
	EndIf

	AbreLog("U_InsPrFl")

	nxTabs := CriaSX2()
	nxCpos := CriaSX3()
	nxIdx  := CriaSIX()
	nxStd  := CriaStd()
	nxAmp  := AmplCpo()
	nxPar  := CriaSX6()

	Aviso("Diccionario Precio y Flete", ;
	      "Proceso finalizado." + cxEnter + ;
	      "Tablas creadas  : " + cValToChar(nxTabs) + cxEnter + ;
	      "Campos ZAA-ZAF  : " + cValToChar(nxCpos) + cxEnter + ;
	      "Indices creados : " + cValToChar(nxIdx)  + cxEnter + ;
	      "Campos estandar : " + cValToChar(nxStd)  + cxEnter + ;
	      "Campos ampliados: " + cValToChar(nxAmp)  + cxEnter + ;
	      "Parametros      : " + cValToChar(nxPar)  + cxEnter + cxEnter + ;
	      "1) Salga y vuelva a entrar al sistema para recargar el diccionario." + cxEnter + ;
	      "2) Ejecute la rutina U_CriaTbPF() para crear las tablas fisicas.", ;
	      {"Ok"}, 3)

	RestArea(axArea)

Return

//-----------------------------------------------------------------------------
// U_CriaTbPF - Crea las tablas fisicas ZAA a ZAF y ALTERA las tablas estandar
// (15/09/2026) Antes se llamaba CriaPrFlT: el RPO trunca el nombre a 10 caracteres
// con el U_ incluido, y U_CRIAPRFLT quedaba U_CRIAPRFL, igual que U_CriaPrFl (hoy U_InsPrFl) ->
// 'Redefinition of function'. Todo User Function de este fuente: maximo 8 letras.
// para incorporarles los campos nuevos. Usa la API X31, el mismo criterio de
// los updates de TOTVS: X31UpdTable() crea la tabla y tambien altera su
// estructura si ya existe.
//
// Requiere el ambiente en exclusividad y el diccionario ya recargado.
//-----------------------------------------------------------------------------
User Function CriaTbPF()

	Local axArea  := GetArea()
	// La Z21 va en la lista aunque no sea nueva: se le ampliaron tres columnas
	// y X31UpdTable es lo que lleva ese cambio a la tabla fisica.
	Local axTabs  := {"ZAA", "ZAB", "ZAC", "ZAD", "ZAE", "ZAF", ;
	                  "SA1", "SA3", "SE4", "SC5", "SC6", "Z21"}
	Local cxEnter := Chr(13) + Chr(10)
	Local cxErro  := ""
	Local nxI     := 0

	If !AbreDic("SX2") .Or. !AbreDic("SX3") .Or. !AbreDic("SIX")
		RestArea(axArea)
		Return
	EndIf

	If !MsgYesNo("Se van a crear las tablas ZAA a ZAF y a ALTERAR las tablas" + cxEnter + ;
	             "SA1, SA3, SE4, SC5 y SC6 para agregarles las columnas nuevas." + cxEnter + cxEnter + ;
	             "NADIE puede estar operando el sistema." + cxEnter + cxEnter + ;
	             "Confirma?", "Tablas fisicas Precio y Flete")
		RestArea(axArea)
		Return
	EndIf

	AbreLog("U_CriaTbPF")

	__SetX31Mode(.F.)

	For nxI := 1 To Len(axTabs)

		// La tabla no puede estar abierta cuando X31 la reescribe.
		If Select(axTabs[nxI]) > 0
			dbSelectArea(axTabs[nxI])
			dbCloseArea()
		EndIf

		X31UpdTable(axTabs[nxI])

		If __GetX31Error()
			cxErro += axTabs[nxI] + ": " + __GetX31Trace() + cxEnter
		EndIf

	Next nxI

	If !Empty(cxErro)
		Aviso("Tablas fisicas", "Hubo errores:" + cxEnter + cxErro, {"Ok"}, 3)
	Else
		Aviso("Tablas fisicas", ;
		      "Tablas creadas y alteradas sin errores." + cxEnter + cxEnter + ;
		      "Verifique en el Configurador que las columnas nuevas" + cxEnter + ;
		      "aparezcan en SA1, SA3, SE4, SC5 y SC6.", {"Ok"}, 3)
	EndIf

	RestArea(axArea)

Return

//-----------------------------------------------------------------------------
// CriaSX2 - Las seis tablas nuevas.
//
// X2_MODO "C" -compartido- en los seis maestros: los porcentajes de canal,
// jerarquia y categoria, y las tarifas de logistica, son politica comercial de
// la empresa y no de cada sucursal. Si alguna vez hiciera falta que una
// sucursal tenga su propia tabla, se cambia a "E" en el Configurador y se
// recrea el indice; no hay nada en el codigo que dependa de esto.
//-----------------------------------------------------------------------------
Static Function CriaSX2()

	Local axTabs := {}
	Local nxCria := 0
	Local nxI    := 0

	//---------------------------------------------------------------------
	// QUE SIGNIFICA LA ULTIMA COLUMNA
	//
	// El codigo de sucursal de este ambiente tiene tres segmentos -empresa,
	// unidad de negocio y sucursal- y la SX2 tiene un flag de comparticion
	// para cada uno: X2_MODOEMP, X2_MODOUN y X2_MODO. Cada flag en "C" borra
	// su segmento de lo que devuelve xFilial(), y en "E" lo conserva.
	//
	// Los tres maestros de logistica -camion, ruta, distancia- y los dos de
	// cliente -jerarquia, categoria- van COMPARTIDOS EN TODO: son catalogos
	// del negocio, no de una sucursal, y la Z21 que los usa como clave ya es
	// compartida con la sucursal en blanco. Si fueran exclusivos por empresa,
	// una sucursal de otra empresa -la 0201, PATAGONIA- no veria ninguno, y
	// tampoco daria error: los browses saldrian vacios y el pedido calcularia
	// flete cero.
	//
	// El canal de venta es el unico que queda EXCLUSIVO POR EMPRESA: cuelga
	// del vendedor, y los vendedores son de cada empresa.
	//
	//          alias  archivo   nombre espanol                    nombre ingles              modo empresa
	AAdd(axTabs, {"ZAA", "ZAA010", "Canales de Venta"           , "Sales Channels"    , "E"})
	AAdd(axTabs, {"ZAB", "ZAB010", "Jerarquia de Cliente"       , "Customer Hierarchy", "C"})
	AAdd(axTabs, {"ZAC", "ZAC010", "Categoria de Credito"       , "Credit Category"   , "C"})
	AAdd(axTabs, {"ZAD", "ZAD010", "Tipos de Camion"            , "Truck Types"       , "C"})
	AAdd(axTabs, {"ZAE", "ZAE010", "Rutas de Entrega"           , "Delivery Routes"   , "C"})
	AAdd(axTabs, {"ZAF", "ZAF010", "Distancias"                 , "Distances"         , "C"})

	dbSelectArea("SX2")
	SX2->(dbSetOrder(1))

	For nxI := 1 To Len(axTabs)

		If SX2->(dbSeek(axTabs[nxI][1]))
			Loop
		EndIf

		RecLock("SX2", .T.)
		PutCpo("SX2", "X2_CHAVE"  , axTabs[nxI][1])
		PutCpo("SX2", "X2_PATH"   , "")
		PutCpo("SX2", "X2_ARQUIVO", axTabs[nxI][2])
		PutCpo("SX2", "X2_NOME"   , axTabs[nxI][3])
		PutCpo("SX2", "X2_NOMESPA", axTabs[nxI][3])
		PutCpo("SX2", "X2_NOMEENG", axTabs[nxI][4])
		PutCpo("SX2", "X2_MODO"   , "C")
		PutCpo("SX2", "X2_TTS"    , "S")
		PutCpo("SX2", "X2_UNICO"  , axTabs[nxI][1] + "_FILIAL+" + axTabs[nxI][1] + "_CODIGO")
		// Sucursal y unidad de negocio SIEMPRE compartidas; la empresa, segun
		// la tabla. Los tres flags juntos son los que definen que devuelve
		// xFilial(), y por lo tanto con que contenido se graba el campo
		// <alias>_FILIAL de cada registro. Cambiar un flag DESPUES de haber
		// cargado datos deja los registros viejos invisibles: quedan con el
		// segmento que ya no se usa, y ningun seek los encuentra.
		PutCpo("SX2", "X2_MODOEMP", axTabs[nxI][5])
		PutCpo("SX2", "X2_MODOUN" , "C")
		PutCpo("SX2", "X2_PYME"   , "S")
		SX2->(MsUnlock())

		nxCria++

	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// CriaSX3 - Campos de las seis tablas nuevas.
//
// axCpos: 1-tabla    2-campo     3-plantilla  4-tipo     5-tamanho  6-decimal
//         7-titulo   8-descrip   9-obrigat   10-browse  11-F3      12-valid
//        13-cbox    14-picture
//
// El X3_ORDEM se numera de a una tabla por vez, arrancando en 01. Como el
// bucle saltea los campos que ya existen y NO renumera, todo campo que se
// agregue en el futuro tiene que ir AL FINAL de su bloque: metido en el medio,
// el orden que le tocaria ya esta ocupado y choca contra el indice
// X3_ARQUIVO + X3_ORDEM. Reordenar es tarea del Configurador, despues y a mano.
//
// Las plantillas se eligen por tipo y tamano parecido, no por significado:
// lo unico que se hereda y de verdad importa es la picture y los X3_USADO /
// X3_RESERV del ambiente.
//-----------------------------------------------------------------------------
Static Function CriaSX3()

	Local axCpos  := {}
	Local axTempl := {}
	Local cxCampo := ""
	Local cxTempl := ""
	Local cxTabAt := ""
	Local nxOrdem := 0
	Local nxCria  := 0
	Local nxI     := 0
	Local nxJ     := 0
	// TamCpo y no TamSX3: el SX3 no tiene fila descriptora de X3_ORDEM.
	// El motivo completo esta en ProxOrdem.
	Local nxTamOrd := TamCpo("X3_ORDEM", 2)

	// Plantillas de uso repetido. Se resuelven contra el diccionario del
	// ambiente, no contra una lista fija de la version.
	Local cxPFil  := "Z21_FILIAL|ACO_FILIAL|A1_FILIAL|B1_FILIAL"
	Local cxPCod  := "Z21_CAMION|ACO_CODREG|A1_COD|B1_COD"
	Local cxPDesc := "A1_NOME|B1_DESC|DA0_DESCRI"
	Local cxPPerc := "ACO_PERDES|C6_DESCONT|B1_PICM"
	Local cxPTipo := "A1_MSBLQL|B1_MSBLQL"
	Local cxPPeso := "B1_XPESO|B1_PESO|C6_QTDVEN|C6_PRCVEN"

	Local cxCbTip := "1=Aumento;2=Descuento"

	If nxTamOrd <= 0
		nxTamOrd := 2
	EndIf

	// ---------------------------------------------------------------------
	// ZAA - Canales de venta
	// ---------------------------------------------------------------------
	AAdd(axCpos, {"ZAA", "ZAA_FILIAL", cxPFil , "C", TamCpo("ACO_FILIAL", 2), 0, ;
	              "Sucursal"   , "Sucursal"                          , "N", "N", "", "", "", ""})

	AAdd(axCpos, {"ZAA", "ZAA_CODIGO", cxPCod , "C",  6, 0, ;
	              "Cod.Canal"  , "Codigo del Canal"                  , "S", "S", "", "", "", "="})

	AAdd(axCpos, {"ZAA", "ZAA_DESC"  , cxPDesc, "C", 40, 0, ;
	              "Descripcion", "Descripcion del Canal"             , "S", "S", "", "", "", ""})

	// NO OBLIGATORIO. Ver el comentario de ZAB_PERC: un porcentaje en cero es
	// un dato valido y el obligatorio no lo deja grabar.
	AAdd(axCpos, {"ZAA", "ZAA_PERC"  , cxPPerc, "N",  6, 2, ;
	              "% Canal"    , "Porcentaje que aporta el Canal"    , "N", "S", "", ;
	              "M->ZAA_PERC >= 0 .And. M->ZAA_PERC <= 100", "", "="})

	AAdd(axCpos, {"ZAA", "ZAA_TIPO"  , cxPTipo, "C",  1, 0, ;
	              "Tipo"       , "1=Aumento  2=Descuento"            , "S", "S", "", ;
	              "Pertence('12')", cxCbTip, ""})

	// ---------------------------------------------------------------------
	// ZAB - Jerarquia de cliente
	// ---------------------------------------------------------------------
	AAdd(axCpos, {"ZAB", "ZAB_FILIAL", cxPFil , "C", TamCpo("ACO_FILIAL", 2), 0, ;
	              "Sucursal"   , "Sucursal"                          , "N", "N", "", "", "", ""})

	AAdd(axCpos, {"ZAB", "ZAB_CODIGO", cxPCod , "C",  6, 0, ;
	              "Cod.Jerarq" , "Codigo de la Jerarquia"            , "S", "S", "", "", "", "="})

	AAdd(axCpos, {"ZAB", "ZAB_DESC"  , cxPDesc, "C", 40, 0, ;
	              "Descripcion", "Descripcion de la Jerarquia"       , "S", "S", "", "", "", ""})

	// NO OBLIGATORIO, Y ES IMPORTANTE.
	//
	// En Protheus el obligatorio se controla contra VACIO, y para un campo
	// numerico el CERO ES VACIO: con X3_OBRIGAT puesto, la pantalla no deja
	// grabar un porcentaje en 0.
	//
	// Pero 0 es un valor PERFECTAMENTE VALIDO aca: significa "esta jerarquia no
	// mueve el precio". De hecho es lo que hay que cargar en los tres maestros
	// que no se quieren usar todavia, y es justo lo que pedian las pruebas.
	//
	// El rango lo sigue cuidando el X3_VALID, que exige 0 a 100. Lo que se saca
	// es la obligatoriedad, no la validacion.
	AAdd(axCpos, {"ZAB", "ZAB_PERC"  , cxPPerc, "N",  6, 2, ;
	              "% Jerarquia", "Porcentaje que aporta la Jerarquia", "N", "S", "", ;
	              "M->ZAB_PERC >= 0 .And. M->ZAB_PERC <= 100", "", "="})

	AAdd(axCpos, {"ZAB", "ZAB_TIPO"  , cxPTipo, "C",  1, 0, ;
	              "Tipo"       , "1=Aumento  2=Descuento"            , "S", "S", "", ;
	              "Pertence('12')", cxCbTip, ""})

	// ---------------------------------------------------------------------
	// ZAC - Categoria de credito
	// ---------------------------------------------------------------------
	AAdd(axCpos, {"ZAC", "ZAC_FILIAL", cxPFil , "C", TamCpo("ACO_FILIAL", 2), 0, ;
	              "Sucursal"   , "Sucursal"                          , "N", "N", "", "", "", ""})

	AAdd(axCpos, {"ZAC", "ZAC_CODIGO", cxPCod , "C",  6, 0, ;
	              "Cod.Categ"  , "Codigo de la Categoria de Credito" , "S", "S", "", "", "", "="})

	AAdd(axCpos, {"ZAC", "ZAC_DESC"  , cxPDesc, "C", 40, 0, ;
	              "Descripcion", "Descripcion de la Categoria"       , "S", "S", "", "", "", ""})

	// NO OBLIGATORIO. Ver el comentario de ZAB_PERC.
	AAdd(axCpos, {"ZAC", "ZAC_PERC"  , cxPPerc, "N",  6, 2, ;
	              "% Categoria", "Porcentaje que aporta la Categoria", "N", "S", "", ;
	              "M->ZAC_PERC >= 0 .And. M->ZAC_PERC <= 100", "", "="})

	AAdd(axCpos, {"ZAC", "ZAC_TIPO"  , cxPTipo, "C",  1, 0, ;
	              "Tipo"       , "1=Aumento  2=Descuento"            , "S", "S", "", ;
	              "Pertence('12')", cxCbTip, ""})

	// ---------------------------------------------------------------------
	// ZAD - Tipo de camion.  El rango de peso es lo que permite proponer el
	// camion solo a partir de C5_PBRUTO. Los rangos NO deben solaparse: si un
	// peso cae en dos camiones, gana el primero del indice y el resultado
	// depende del orden de carga, que no es un criterio.
	// ---------------------------------------------------------------------
	AAdd(axCpos, {"ZAD", "ZAD_FILIAL", cxPFil , "C", TamCpo("ACO_FILIAL", 2), 0, ;
	              "Sucursal"   , "Sucursal"                          , "N", "N", "", "", "", ""})

	AAdd(axCpos, {"ZAD", "ZAD_CODIGO", cxPCod , "C",  6, 0, ;
	              "Cod.Camion" , "Codigo del Tipo de Camion"         , "S", "S", "", "", "", "="})

	AAdd(axCpos, {"ZAD", "ZAD_DESC"  , cxPDesc, "C", 40, 0, ;
	              "Descripcion", "Descripcion del Camion"            , "S", "S", "", "", "", ""})

	AAdd(axCpos, {"ZAD", "ZAD_PESOIN", cxPPeso, "N", 14, 3, ;
	              "Peso Desde" , "Peso inicial del rango del Camion" , "S", "S", "", ;
	              "M->ZAD_PESOIN >= 0", "", "="})

	AAdd(axCpos, {"ZAD", "ZAD_PESOFI", cxPPeso, "N", 14, 3, ;
	              "Peso Hasta" , "Peso final del rango del Camion"   , "S", "S", "", ;
	              "M->ZAD_PESOFI >= M->ZAD_PESOIN", "", "="})

	// ---------------------------------------------------------------------
	// ZAE - Rutas
	// ---------------------------------------------------------------------
	AAdd(axCpos, {"ZAE", "ZAE_FILIAL", cxPFil , "C", TamCpo("ACO_FILIAL", 2), 0, ;
	              "Sucursal"   , "Sucursal"                          , "N", "N", "", "", "", ""})

	AAdd(axCpos, {"ZAE", "ZAE_CODIGO", cxPCod , "C",  6, 0, ;
	              "Cod.Ruta"   , "Codigo de la Ruta"                 , "S", "S", "", "", "", "="})

	AAdd(axCpos, {"ZAE", "ZAE_DESC"  , cxPDesc, "C", 40, 0, ;
	              "Descripcion", "Descripcion de la Ruta"            , "S", "S", "", "", "", ""})

	// ---------------------------------------------------------------------
	// ZAF - Distancias
	// ---------------------------------------------------------------------
	AAdd(axCpos, {"ZAF", "ZAF_FILIAL", cxPFil , "C", TamCpo("ACO_FILIAL", 2), 0, ;
	              "Sucursal"   , "Sucursal"                          , "N", "N", "", "", "", ""})

	AAdd(axCpos, {"ZAF", "ZAF_CODIGO", cxPCod , "C",  6, 0, ;
	              "Cod.Dist"   , "Codigo de la Distancia"            , "S", "S", "", "", "", "="})

	AAdd(axCpos, {"ZAF", "ZAF_DESC"  , cxPDesc, "C", 40, 0, ;
	              "Descripcion", "Descripcion de la Distancia"       , "S", "S", "", "", "", ""})

	AAdd(axCpos, {"ZAF", "ZAF_KM1"   , cxPPeso, "N", 14, 3, ;
	              "Km Desde"   , "Kilometro inicial del rango"       , "S", "S", "", ;
	              "M->ZAF_KM1 >= 0", "", "="})

	AAdd(axCpos, {"ZAF", "ZAF_KM2"   , cxPPeso, "N", 14, 3, ;
	              "Km Hasta"   , "Kilometro final del rango"         , "S", "S", "", ;
	              "M->ZAF_KM2 >= M->ZAF_KM1", "", "="})

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	For nxI := 1 To Len(axCpos)

		// El orden arranca de nuevo en cada tabla.
		If axCpos[nxI][1] != cxTabAt
			cxTabAt := axCpos[nxI][1]
			nxOrdem := 0
		EndIf

		nxOrdem++

		cxCampo := PadR(axCpos[nxI][2], 10)

		SX3->(dbSetOrder(2))
		If SX3->(dbSeek(cxCampo))
			Loop
		EndIf

		cxTempl := BuscPlant(axCpos[nxI][3])

		If Empty(cxTempl)
			Aviso("Diccionario Precio y Flete", ;
			      "No se encontro ninguna plantilla de " + AllTrim(axCpos[nxI][3]) + "." + Chr(13) + Chr(10) + ;
			      "El campo " + AllTrim(axCpos[nxI][2]) + " no fue creado.", {"Ok"}, 3)
			Loop
		EndIf

		SX3->(dbSetOrder(2))
		SX3->(dbSeek(cxTempl))

		// Copia integra del campo plantilla
		axTempl := {}
		For nxJ := 1 To SX3->(FCount())
			AAdd(axTempl, SX3->(FieldGet(nxJ)))
		Next nxJ

		RecLock("SX3", .T.)

		For nxJ := 1 To Len(axTempl)
			SX3->(FieldPut(nxJ, axTempl[nxJ]))
		Next nxJ

		PutCpo("SX3", "X3_ARQUIVO", axCpos[nxI][01])
		// Al tamano que tenga X3_ORDEM en ESTE diccionario, no a 2 fijo: si el
		// ambiente lo tiene en 3, grabar "01" donde el resto del diccionario
		// dice "001" ordena mal, porque la comparacion es de texto.
		PutCpo("SX3", "X3_ORDEM"  , StrZero(nxOrdem, nxTamOrd))
		PutCpo("SX3", "X3_CAMPO"  , cxCampo)
		PutCpo("SX3", "X3_TIPO"   , axCpos[nxI][04])
		PutCpo("SX3", "X3_TAMANHO", axCpos[nxI][05])
		PutCpo("SX3", "X3_DECIMAL", axCpos[nxI][06])
		PutCpo("SX3", "X3_TITULO" , axCpos[nxI][07])
		PutCpo("SX3", "X3_TITSPA" , axCpos[nxI][07])
		PutCpo("SX3", "X3_TITENG" , axCpos[nxI][07])
		PutCpo("SX3", "X3_DESCRIC", axCpos[nxI][08])
		PutCpo("SX3", "X3_DESCSPA", axCpos[nxI][08])
		PutCpo("SX3", "X3_DESCENG", axCpos[nxI][08])
		// OBLIGATORIO SE MARCA CON EL CAMPO NO VACIO, no con una letra. En este
		// ambiente los campos no obligatorios lo tienen EN BLANCO y los
		// obligatorios traen una "x". Grabar "N" no lo desmarca: al no estar
		// vacio, la pantalla lo pide igual y sale con el asterisco rojo.
		PutCpo("SX3", "X3_OBRIGAT", IIf(axCpos[nxI][09] == "S", "x", ""))
		PutCpo("SX3", "X3_BROWSE" , axCpos[nxI][10])

		// "=" conserva lo heredado del campo plantilla
		PutOpc("SX3", "X3_F3"     , axCpos[nxI][11])
		PutOpc("SX3", "X3_VALID"  , axCpos[nxI][12])
		PutOpc("SX3", "X3_CBOX"   , axCpos[nxI][13])
		PutOpc("SX3", "X3_CBOXSPA", axCpos[nxI][13])
		PutOpc("SX3", "X3_CBOXENG", axCpos[nxI][13])
		PutOpc("SX3", "X3_PICTURE", axCpos[nxI][14])

		// El WHEN y la RELACAO de la plantilla NO sirven aca: apuntan a campos
		// de otra tabla que en esta pantalla no existen, y la expresion cae con
		// "variable does not exist". Se vacian siempre.
		PutCpo("SX3", "X3_WHEN"   , "")
		PutCpo("SX3", "X3_RELACAO", "")

		PutCpo("SX3", "X3_PICTVAR", "")
		PutCpo("SX3", "X3_VISUAL" , "A")
		PutCpo("SX3", "X3_CONTEXT", "R")
		PutCpo("SX3", "X3_PROPRI" , "U")
		PutCpo("SX3", "X3_NIVEL"  , 1)
		// X3_RESERV NO se toca: se hereda de la plantilla. Vaciarlo deja el campo
		// marcado como incompleto en el Configurador -sale en rojo- y lo
		// diferencia de los campos creados a mano.
		PutCpo("SX3", "X3_GRPSXG" , "")
		PutCpo("SX3", "X3_TRIGGER", "")
		PutCpo("SX3", "X3_VLDUSER", "")
		PutCpo("SX3", "X3_FOLDER" , "")
		PutCpo("SX3", "X3_AGRUP"  , "")
		PutCpo("SX3", "X3_CONDSQL", "")
		PutCpo("SX3", "X3_IDXSRV" , "")
		PutCpo("SX3", "X3_CHECK"  , "")
		PutCpo("SX3", "X3_INIBRW" , "")

		SX3->(MsUnlock())

		nxCria++

	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// CriaSIX - Indices de las seis tablas nuevas, mas uno que le falta a la Z21.
//
// El indice 1 es siempre FILIAL + CODIGO: es la clave unica declarada en
// X2_UNICO y la que usa el F3 de los campos que apuntan a estos maestros.
//
// ZAD y ZAF llevan ademas un indice por el inicio del rango, pensado para
// buscar "que camion atiende este peso" sin recorrer la tabla.
//
// SINCERAMENTE, ESE SEGUNDO INDICE NO HACE FALTA. ZAD tiene 4 filas y ZAF 7:
// recorrerlas enteras es mas rapido que posicionar un indice y retroceder. Se
// deja por si algun dia crecen, pero no hay que defenderlo: su clave usa STR()
// sobre un campo numerico, que es de las expresiones que a veces no se crean
// bien en la tabla fisica. Si el paso de creacion se traba por esto, se borra
// la fila del SIX y el desarrollo funciona igual.
//-----------------------------------------------------------------------------
Static Function CriaSIX()

	Local axIdx  := {}
	Local nxCria := 0
	Local nxI    := 0

	AAdd(axIdx, {"ZAA", "1", "ZAA_FILIAL+ZAA_CODIGO"  , "Codigo del Canal"})
	AAdd(axIdx, {"ZAB", "1", "ZAB_FILIAL+ZAB_CODIGO"  , "Codigo de la Jerarquia"})
	AAdd(axIdx, {"ZAC", "1", "ZAC_FILIAL+ZAC_CODIGO"  , "Codigo de la Categoria"})

	AAdd(axIdx, {"ZAD", "1", "ZAD_FILIAL+ZAD_CODIGO"  , "Codigo del Camion"})
	AAdd(axIdx, {"ZAD", "2", "ZAD_FILIAL+STR(ZAD_PESOIN,14,3)", "Peso Inicial del Rango"})

	AAdd(axIdx, {"ZAE", "1", "ZAE_FILIAL+ZAE_CODIGO"  , "Codigo de la Ruta"})

	AAdd(axIdx, {"ZAF", "1", "ZAF_FILIAL+ZAF_CODIGO"  , "Codigo de la Distancia"})
	AAdd(axIdx, {"ZAF", "2", "ZAF_FILIAL+STR(ZAF_KM1,14,3)"  , "Km Inicial del Rango"})

	// ---- Z21, que NO es nueva ----
	//
	// La tarifa se busca por camion + ruta + distancia: son los tres datos que
	// el pedido tiene, y el codigo -que es un correlativo- es justamente lo que
	// no se sabe. La Z21 ya tiene un indice que NOMBRA esas tres columnas:
	//
	//   orden 2   Z21_FILIAL+Z21_CODIGO+Z21_CAMION+Z21_RUTA+Z21_DISTAN
	//             "Codigo Flet.+Camion+Ruta+Distancia"
	//
	// pero no sirve para eso. Un indice se aprovecha desde la IZQUIERDA, y ahi
	// Z21_CODIGO va adelante: para entrar por camion habria que conocer antes
	// el codigo. Quien lo creo apuntaba a esta busqueda y puso la clave en el
	// orden equivocado.
	//
	// Este es el que falta. Va aca y no en la etapa del calculo porque la Z21
	// ya esta en la lista de tablas que se alteran: crearlo despues obligaria a
	// pedir el ambiente en exclusiva una segunda vez, para un indice.
	AAdd(axIdx, {"Z21", "3", "Z21_FILIAL+Z21_CAMION+Z21_RUTA+Z21_DISTAN", ;
	             "Camion+Ruta+Distancia"})

	dbSelectArea("SIX")
	SIX->(dbSetOrder(1))

	For nxI := 1 To Len(axIdx)

		If SIX->(dbSeek(axIdx[nxI][1] + axIdx[nxI][2]))
			Loop
		EndIf

		RecLock("SIX", .T.)
		PutCpo("SIX", "INDICE"   , axIdx[nxI][1])
		PutCpo("SIX", "ORDEM"    , axIdx[nxI][2])
		PutCpo("SIX", "CHAVE"    , axIdx[nxI][3])
		PutCpo("SIX", "DESCRICAO", axIdx[nxI][4])
		PutCpo("SIX", "DESCSPA"  , axIdx[nxI][4])
		PutCpo("SIX", "DESCENG"  , axIdx[nxI][4])
		PutCpo("SIX", "PROPRI"   , "U")
		PutCpo("SIX", "F3"       , "S")
		PutCpo("SIX", "NICKNAME" , "")
		PutCpo("SIX", "SHOWPESQ" , "S")
		SIX->(MsUnlock())

		nxCria++

	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// CriaStd - Campos propios en las tablas estandar.
//
// Todos los codigos que apuntan a un maestro nuevo llevan F3 y una validacion
// del tipo  Vazio .Or. ExistCpo.  El "vazio o" no es un descuido: la
// especificacion define que un maestro sin cargar se IGNORA y que el pedido
// nunca se bloquea por falta de alguno de los cuatro datos. Exigirlos aca
// contradiria esa decision y frenaria el alta de clientes.
//
// Los campos de trazabilidad -los C5_X de 60- y los calculados del item van en
// SOLO VISUALIZACION: los escribe el proceso, no el usuario. Un campo de
// trazabilidad editable deja de ser trazabilidad.
//-----------------------------------------------------------------------------
Static Function CriaStd()

	Local nxCria := 0

	// ---- SA3 - Vendedor ----
	nxCria += CriaCpoX("SA3", "A3_XCANAL" , "C",  6, 0, ;
	                   "Canal Venta", "Sales Channel", ;
	                   "Canal de Venta del Vendedor (valida ZAA)", ;
	                   "Sales channel of the salesperson (ZAA)", ;
	                   "Vazio() .Or. ExistCpo('ZAA')", "", "", ;
	                   "Z21_CAMION|ACO_CODREG|A1_COD", "A", "ZAA")

	// ---- SA1 - Cliente ----
	//
	// A1_XJERARQ (C,3) y A1_XCATCR (C,1) NO SE CREAN: ya existen en la SA1,
	// con datos cargados y con F3 a las tablas genericas Z1 y Z2 de la SX5.
	// Lo que necesitan es cambiar de destino, y eso lo hace U_RevFKApl(), que
	// altera el campo en lugar de crearlo.
	nxCria += CriaCpoX("SA1", "A1_XCAMPA" , "C",  6, 0, ;
	                   "Camion Prec", "Default Truck", ;
	                   "Tipo de Camion precargado del Cliente (valida ZAD)", ;
	                   "Customer default truck type (ZAD)", ;
	                   "Vazio() .Or. ExistCpo('ZAD')", "", "", ;
	                   "Z21_CAMION|ACO_CODREG|A1_COD", "A", "ZAD")

	nxCria += CriaCpoX("SA1", "A1_XRUTPA" , "C",  6, 0, ;
	                   "Ruta Prec", "Default Route", ;
	                   "Ruta precargada del Cliente (valida ZAE)", ;
	                   "Customer default route (ZAE)", ;
	                   "Vazio() .Or. ExistCpo('ZAE')", "", "", ;
	                   "Z21_RUTA|ACO_CODREG|A1_COD", "A", "ZAE")

	nxCria += CriaCpoX("SA1", "A1_XDISPA" , "C",  6, 0, ;
	                   "Dist Prec", "Default Distance", ;
	                   "Distancia precargada del Cliente (valida ZAF)", ;
	                   "Customer default distance (ZAF)", ;
	                   "Vazio() .Or. ExistCpo('ZAF')", "", "", ;
	                   "Z21_DISTAN|ACO_CODREG|A1_COD", "A", "ZAF")

	// ---- SE4 - Condicion de Pago ----
	nxCria += CriaCpoX("SE4", "E4_XPERC"  , "N",  6, 2, ;
	                   "% Cond.Pago", "Pay.Term %", ;
	                   "Porcentaje que aporta la Condicion de Pago", ;
	                   "Percentage contributed by the payment term", ;
	                   "M->E4_XPERC >= 0 .And. M->E4_XPERC <= 100", "", "", ;
	                   "ACO_PERDES|C6_DESCONT|B1_PICM", "A", "")

	nxCria += CriaCpoX("SE4", "E4_XTIPO"  , "C",  1, 0, ;
	                   "Tipo", "Type", ;
	                   "1=Aumento  2=Descuento", ;
	                   "1=Markup  2=Discount", ;
	                   "Vazio() .Or. Pertence('12')", "1=Aumento;2=Descuento", "", ;
	                   "A1_MSBLQL|B1_MSBLQL", "A", "")

	// ---- SC5 - Cabecera del Pedido: logistica ----
	//
	// C5_XCAMION, C5_XRUTAFL y C5_XDISTFL (los tres C,2) NO SE CREAN: ya
	// existen en la SC5, sin F3 y sin validacion. Enganchar la consulta y la
	// validacion contra los maestros nuevos es trabajo de U_RevFKApl().

	// Marca interna. No se muestra en el browse ni se edita: la escribe el
	// proceso cuando el vendedor elige el camion a mano, y es lo que detiene
	// el recalculo automatico por peso.
	nxCria += CriaCpoX("SC5", "C5_XCAMMAN", "C",  1, 0, ;
	                   "Camion Man.", "Manual Truck", ;
	                   "1=El camion fue elegido a mano, no recalcular por peso", ;
	                   "1=Truck chosen manually, do not recalculate by weight", ;
	                   "", "", "", ;
	                   "A1_MSBLQL|B1_MSBLQL", "V", "")

	// COMO SE COBRA EL FLETE EN ESTE PEDIDO. "1" por el peso real de los
	// productos, "2" por el tope del camion -se cobra el viaje y no la carga-.
	//
	// Nace en "2" por el X3_RELACAO que escribe U_FlDicc, y el vendedor lo puede
	// cambiar MIENTRAS CARGA el pedido: el X3_VALID llama a U_FlRecal, que rehace
	// todas las lineas y la cabecera, no solo la ultima.
	//
	// No hay parametro detras: el X3_RELACAO del diccionario es el unico default,
	// y lo aplican los dos caminos de alta -pantalla y ExecAuto-. Ver FlModo().
	nxCria += CriaCpoX("SC5", "C5_XFLEMOD", "C",  1, 0, ;
	                   "Cobro Flete", "Freight Mode", ;
	                   "Como se cobra el flete: 1=por peso real  2=por camion completo", ;
	                   "Freight charge: 1=actual weight  2=full truck", ;
	                   "", "", "", ;
	                   "A1_MSBLQL|B1_MSBLQL", "A", "")

	// ---- SC5 - Cabecera del Pedido: trazabilidad de la composicion ----
	//
	// LA PLANTILLA DECIDE SI EL CAMPO SALE OBLIGATORIO. En este ambiente la
	// obligatoriedad no viaja en X3_OBRIGAT sino en X3_RESERV, que se hereda
	// del campo clonado. Estos cuatro clonaban A1_NOME, que es obligatorio, y
	// salian con asterisco rojo en el pedido pese a tener X3_OBRIGAT vacio.
	// Son campos de trazabilidad que llena el proceso: el usuario no los
	// escribe. Por eso clonan A1_EMAIL, que es largo y NO es obligatorio.
	// Comprobado el 17/09/2026 en pruebas: copiandole el X3_RESERV de
	// A1_EMAIL a C5_XCANAL, el asterisco desaparecio solo en ese campo.
	nxCria += CriaCpoX("SC5", "C5_XCANAL" , "C", 60, 0, ;
	                   "Trz.Canal", "Trc.Channel", ;
	                   "Trazabilidad: canal aplicado, porcentaje y tipo", ;
	                   "Trace: channel applied, percentage and type", ;
	                   "", "", "", ;
	                   "A1_EMAIL|A1_COMPLEM|C5_MENNOTA", "V", "")

	nxCria += CriaCpoX("SC5", "C5_XJERARQ", "C", 60, 0, ;
	                   "Trz.Jerarq", "Trc.Hierarchy", ;
	                   "Trazabilidad: jerarquia aplicada, porcentaje y tipo", ;
	                   "Trace: hierarchy applied, percentage and type", ;
	                   "", "", "", ;
	                   "A1_EMAIL|A1_COMPLEM|C5_MENNOTA", "V", "")

	nxCria += CriaCpoX("SC5", "C5_XCATCR" , "C", 60, 0, ;
	                   "Trz.Categ", "Trc.Category", ;
	                   "Trazabilidad: categoria de credito aplicada, % y tipo", ;
	                   "Trace: credit category applied, percentage and type", ;
	                   "", "", "", ;
	                   "A1_EMAIL|A1_COMPLEM|C5_MENNOTA", "V", "")

	nxCria += CriaCpoX("SC5", "C5_XCONDPG", "C", 60, 0, ;
	                   "Trz.Cond.Pago", "Trc.Pay.Term", ;
	                   "Trazabilidad: condicion de pago aplicada, % y tipo", ;
	                   "Trace: payment term applied, percentage and type", ;
	                   "", "", "", ;
	                   "A1_EMAIL|A1_COMPLEM|C5_MENNOTA", "V", "")

	// El detalle completo va en memo: los cuatro codigos con su % y su tipo,
	// mas el factor que hizo cruzar el tope, no entran en 60 posiciones.
	//
	// PLANTILLA CORREGIDA el 11/09/2026. Antes decia "C5_MENNOTA|A1_OBS|B1_UCOM"
	// y esa lista estaba mal en los tres:
	//   C5_MENNOTA en este ambiente es C,60 y no memo
	//   A1_OBS     es C,6
	//   B1_UCOM    es una FECHA, no un texto
	// Lo del memo se resuelve en CriaCpoX y no con la plantilla: de la
	// plantilla solo se hereda X3_USADO y X3_RESERV, que no dependen del tipo.
	// Por eso alcanza con clonar cualquier campo vigente de la MISMA tabla.
	nxCria += CriaCpoX("SC5", "C5_XDETPRC", "M", 10, 0, ;
	                   "Detalle Precio", "Price Detail", ;
	                   "Composicion completa del precio y, si actuo el tope, que factor", ;
	                   "Full price breakdown and, if capped, which factor", ;
	                   "", "", "", ;
	                   "C5_MENNOTA|C5_XFRETE|A1_NOME", "V", "")

	// ---- SC6 - Item del Pedido ----
	//
	// MISMO CASO QUE LOS CUATRO DE TRAZABILIDAD: la obligatoriedad viaja en
	// X3_RESERV y se hereda de la plantilla. C6_XPESO clonaba C6_QTDVEN y
	// C6_XVLFRE clonaba C6_VALOR, los dos obligatorios, y las dos columnas
	// salian con asterisco rojo en la grilla del pedido. Peor que en la
	// cabecera: van en solo visualizacion, asi que un campo obligatorio que
	// nadie puede llenar traba la linea entera.
	// Los dos los escribe el proceso del flete. Por eso clonan C6_DESCONT,
	// que es numerico, del mismo item y NO es obligatorio.
	nxCria += CriaCpoX("SC6", "C6_XPESO"  , "N", 14, 3, ;
	                   "Peso Item", "Item Weight", ;
	                   "Peso de la linea: B1_XPESO por la cantidad vendida", ;
	                   "Line weight: B1_XPESO times quantity sold", ;
	                   "", "", "", ;
	                   "C6_DESCONT|C6_VALDESC|C6_PRCVEN", "V", "")

	nxCria += CriaCpoX("SC6", "C6_XVLFRE" , "N", 14, 2, ;
	                   "Flete Item", "Item Freight", ;
	                   "Flete de la linea: C6_XPESO por la tarifa de cabecera", ;
	                   "Line freight: C6_XPESO times header rate", ;
	                   "", "", "", ;
	                   "C6_DESCONT|C6_VALDESC|C6_PRCVEN", "V", "")

Return nxCria

//-----------------------------------------------------------------------------
// U_CargPrFl - Carga ZAD, ZAE y ZAF con los datos que el sistema YA TIENE.
//
// DE DONDE SALEN ESTOS DATOS
//
// No se inventaron: son el combo que hoy tienen los campos de la SC5, leido del
// diccionario el 10/09/2026.
//
//   C5_XCAMION  01=25 TON; 02=10 TON; 03=8 TON; 04=5 TON
//   C5_XRUTAFL  01=PADRAO; 02=BENI; 03=SAN IGNACIO; 04=PUERTO QUIJARRO;
//               05=CAMIRI; 06=CBB
//   C5_XDISTFL  01=0-100 KM; 02=101-200 KM; 03=201-300 KM; 04=301-400 KM;
//               05=401-500 KM; 06=501-600 KM; 07= +600 KM
//
// Y coinciden uno a uno con los codigos que la Z21 usa en sus 161 tarifas. Por
// eso NO HAY QUE ACTUALIZAR NINGUN DATO: el pedido y la tarifa ya hablaban el
// mismo idioma, solo que ese idioma vivia en un combo en vez de una tabla.
// Ampliar la columna deja el "01" como "01    ", y con el maestro cargado con
// ese mismo codigo el enganche cierra solo.
//
// LO UNICO QUE NO SALE DEL COMBO son los rangos numericos:
//
//   ZAF - los km estan en el propio texto del combo, se transcriben.
//         El 07 es "+600 KM", sin tope: se carga 999999.
//
//   ZAD - el combo da la CAPACIDAD del camion, no un rango. Los limites de
//         abajo son una PROPUESTA: cada camion atiende desde donde termina el
//         anterior hasta su capacidad, en KILOS -B1_XPESO es "Peso Kg."-, o
//         sea 5 TON = 5000. Los cortes en ,001 evitan que un peso exacto de
//         5000 caiga en dos camiones a la vez.
//         REVISAR CON COMERCIAL antes de dar esto por bueno.
//
// Es idempotente: saltea el codigo que ya exista, asi que se puede volver a
// correr sin duplicar.
//-----------------------------------------------------------------------------
User Function CargPrFl()

	Local axDatos := {}
	Local cxEnter := Chr(13) + Chr(10)
	Local nxCria  := 0
	Local nxTrad  := 0
	Local nxI     := 0

	// alias | codigo | descripcion | desde | hasta
	AAdd(axDatos, {"ZAD", "01", "25 TON"         , 10000.001, 25000})
	AAdd(axDatos, {"ZAD", "02", "10 TON"         ,  8000.001, 10000})
	AAdd(axDatos, {"ZAD", "03", "8 TON"          ,  5000.001,  8000})
	AAdd(axDatos, {"ZAD", "04", "5 TON"          ,         0,  5000})

	AAdd(axDatos, {"ZAE", "01", "PADRAO"         , 0, 0})
	AAdd(axDatos, {"ZAE", "02", "BENI"           , 0, 0})
	AAdd(axDatos, {"ZAE", "03", "SAN IGNACIO"    , 0, 0})
	AAdd(axDatos, {"ZAE", "04", "PUERTO QUIJARRO", 0, 0})
	AAdd(axDatos, {"ZAE", "05", "CAMIRI"         , 0, 0})
	AAdd(axDatos, {"ZAE", "06", "CBB"            , 0, 0})

	AAdd(axDatos, {"ZAF", "01", "0-100 KM"       ,   0,    100})
	AAdd(axDatos, {"ZAF", "02", "101-200 KM"     , 101,    200})
	AAdd(axDatos, {"ZAF", "03", "201-300 KM"     , 201,    300})
	AAdd(axDatos, {"ZAF", "04", "301-400 KM"     , 301,    400})
	AAdd(axDatos, {"ZAF", "05", "401-500 KM"     , 401,    500})
	AAdd(axDatos, {"ZAF", "06", "501-600 KM"     , 501,    600})
	AAdd(axDatos, {"ZAF", "07", "+600 KM"        , 601, 999999})

	If !MsgYesNo("Se van a cargar los maestros de logistica con los valores que" + cxEnter + ;
	             "hoy estan en el combo de la SC5, RELLENADOS CON CEROS:" + cxEnter + cxEnter + ;
	             "   ZAD  4 tipos de camion     01 -> 000001" + cxEnter + ;
	             "   ZAE  6 rutas               01 -> 000001" + cxEnter + ;
	             "   ZAF  7 distancias          01 -> 000001" + cxEnter + cxEnter + ;
	             "Y se traduce el codigo viejo por el nuevo en la Z21 y en la" + cxEnter + ;
	             "SC5, incluidos los pedidos historicos. Antes se respaldan" + cxEnter + ;
	             "las dos tablas." + cxEnter + cxEnter + ;
	             "Los rangos de PESO de la ZAD son una propuesta y hay que" + cxEnter + ;
	             "revisarlos con comercial." + cxEnter + cxEnter + ;
	             "Confirma?", "Carga de maestros")
		Return
	EndIf

	AbreLog("U_CargPrFl")

	If !RespLogis()
		Return
	EndIf

	For nxI := 1 To Len(axDatos)
		nxCria += GrabMaest(axDatos[nxI][1], axDatos[nxI][2], axDatos[nxI][3], ;
		                    axDatos[nxI][4], axDatos[nxI][5])
	Next nxI

	// La traduccion va DESPUES de crear los seis registros de cada maestro: si
	// fallara a mitad, el maestro completo ya esta y se puede repetir.
	nxTrad += TradLogis("ZAD", "Z21", "Z21_CAMION")
	nxTrad += TradLogis("ZAD", "SC5", "C5_XCAMION")
	nxTrad += TradLogis("ZAE", "Z21", "Z21_RUTA")
	nxTrad += TradLogis("ZAE", "SC5", "C5_XRUTAFL")
	nxTrad += TradLogis("ZAF", "Z21", "Z21_DISTAN")
	nxTrad += TradLogis("ZAF", "SC5", "C5_XDISTFL")

	Aviso("Carga de maestros", ;
	      "Registros creados  : " + cValToChar(nxCria) + cxEnter + ;
	      "Codigos traducidos : " + cValToChar(nxTrad) + cxEnter + cxEnter + ;
	      "Respaldos: ZBK_Z21_PRFL y ZBK_SC5_PRFL." + cxEnter + ;
	      "El detalle quedo en \system\PRFL_LOG.txt." + cxEnter + cxEnter + ;
	      "Siguiente paso: U_MigZ12Ge().", ;
	      {"Ok"}, 3)

Return

//-----------------------------------------------------------------------------
// RespLogis - Respaldo de la Z21 y de los tres campos de la SC5, antes de
//             traducir. Una sola vez, y si falla no se toca nada.
//-----------------------------------------------------------------------------
Static Function RespLogis()

	If !HacerBkp("Z21", "ZBK_Z21_PRFL", ;
	             "R_E_C_N_O_, Z21_FILIAL, Z21_CODIGO, Z21_CAMION, Z21_RUTA, " + ;
	             "Z21_DISTAN, Z21_PRECO")
		Return .F.
	EndIf

	If !HacerBkp("SC5", "ZBK_SC5_PRFL", ;
	             "R_E_C_N_O_, C5_FILIAL, C5_NUM, C5_XCAMION, C5_XRUTAFL, C5_XDISTFL")
		Return .F.
	EndIf

Return .T.

//-----------------------------------------------------------------------------
// HacerBkp - Respaldo de los campos que una rutina va a reescribir.
//
// SELECT ... INTO y no INSERT INTO: crea la tabla con la estructura ya resuelta,
// sin tener que declarar tipos que despues se desfasan del diccionario.
//
// SE HACE UNA SOLA VEZ. Si la tabla de respaldo ya existe, se conserva: es la
// foto ANTERIOR a la primera corrida, que es la unica que sirve para volver al
// punto de partida. Respaldar de nuevo sobre datos ya migrados guardaria el
// resultado en lugar del original, y la reversion dejaria de existir sin que
// nadie se entere.
//
// EL INDICE NO ES UN LUJO. La reversion actualiza la tabla real haciendo JOIN
// contra el respaldo por R_E_C_N_O_. Sin indice eso recorre entero el respaldo
// por cada fila: en la SC5, con todos los pedidos historicos, es la diferencia
// entre minutos y horas. Si el CREATE INDEX falla igual se sigue -el respaldo
// ya esta, que es lo que importa- pero queda avisado en el log.
//-----------------------------------------------------------------------------
Static Function HacerBkp(cxOrigen, cxDestino, cxCampos)

	Local cxQry := ""

	If TCCanOpen(cxDestino)
		Loguear("HacerBkp: " + cxDestino + " ya existe. Se conserva la foto original.")
		Return .T.
	EndIf

	cxQry := " SELECT " + cxCampos + ", GETDATE() AS ZBK_FECHA "
	cxQry += "   INTO " + cxDestino
	cxQry += "   FROM " + RetSqlName(cxOrigen)
	cxQry += "  WHERE D_E_L_E_T_ = ' ' "

	If TCSQLExec(cxQry) < 0
		Aviso("Respaldo", "No se pudo respaldar la " + cxOrigen + " en " + cxDestino + ":" + ;
		      Chr(13) + Chr(10) + TCSQLError() + Chr(13) + Chr(10) + Chr(13) + Chr(10) + ;
		      "NO SE TOCO NINGUN DATO.", {"Ok"}, 3)
		Return .F.
	EndIf

	cxQry := " CREATE UNIQUE INDEX IX_" + cxDestino + " ON " + cxDestino + " (R_E_C_N_O_) "

	If TCSQLExec(cxQry) < 0
		Loguear("HacerBkp: " + cxDestino + " quedo SIN INDICE. La reversion va a ser " + ;
		       "lenta. " + TCSQLError())
	EndIf

	Loguear("HacerBkp: " + cxDestino + " creado desde " + cxOrigen + ".")

Return .T.

//-----------------------------------------------------------------------------
// TradLogis - Traduce en una tabla el codigo viejo por el rellenado con ceros.
//
// Recorre los valores distintos que el campo usa hoy y los reescribe. Se apoya
// en la misma regla que todo lo demas -CodNuevo- para que no haya dos criterios
// dando vueltas.
//
// Un valor que ya venga con el largo final no se toca: eso hace que la rutina
// se pueda repetir sin estropear lo ya traducido.
//-----------------------------------------------------------------------------
Static Function TradLogis(cxMaestro, cxTabla, cxCampo)

	Local axVal := {}
	Local cxQry := ""
	Local cxAls := "QRY_TRD"
	Local cxVal := ""
	Local cxNue := ""
	Local nxTam := TamCpo(cxMaestro + "_CODIGO", 0)
	Local nxTrad := 0
	Local nxI    := 0

	If nxTam <= 0
		Loguear("TradLogis: no existe " + cxMaestro + "_CODIGO en el diccionario.")
		Return 0
	EndIf

	If Select(cxAls) > 0
		(cxAls)->(dbCloseArea())
	EndIf

	cxQry := " SELECT DISTINCT " + cxCampo + " AS COD "
	cxQry += "   FROM " + RetSqlName(cxTabla)
	cxQry += "  WHERE D_E_L_E_T_ = ' ' AND " + cxCampo + " <> ' ' "

	cxQry := ChangeQuery(cxQry)

	TCQuery cxQry New Alias (cxAls)

	While !(cxAls)->(Eof())
		AAdd(axVal, AllTrim((cxAls)->COD))
		(cxAls)->(dbSkip())
	EndDo

	(cxAls)->(dbCloseArea())

	For nxI := 1 To Len(axVal)

		cxVal := axVal[nxI]
		cxNue := CodNuevo(cxVal, nxTam)

		// Ya esta traducido
		If cxNue == cxVal
			Loop
		EndIf

		cxQry := " UPDATE " + RetSqlName(cxTabla)
		cxQry += "    SET " + cxCampo + " = '" + cxNue + "' "
		cxQry += "  WHERE D_E_L_E_T_ = ' ' AND " + cxCampo + " = '" + cxVal + "' "

		If TCSQLExec(cxQry) < 0
			Loguear("TradLogis: FALLO " + cxTabla + "." + cxCampo + "  [" + ;
			       cxVal + "] -> [" + cxNue + "]  " + TCSQLError())
		Else
			Loguear("TradLogis: " + cxTabla + "." + cxCampo + "  [" + ;
			       cxVal + "] -> [" + cxNue + "]")
			nxTrad++
		EndIf

	Next nxI

Return nxTrad

//-----------------------------------------------------------------------------
// GrabMaest - Alta de un registro en un maestro, si no esta ya.
//
// El codigo se graba con PadR al tamano del campo: es lo que hace que el
// "01" de la Z21 -que al ampliar la columna quedo como "01    "- enganche
// contra este maestro sin tocar un solo dato.
//-----------------------------------------------------------------------------
Static Function GrabMaest(cxAlias, cxCod, cxDesc, nxDesde, nxHasta)

	Local cxCodPad := ""
	Local nxTam    := 0

	If Select(cxAlias) == 0
		dbSelectArea(cxAlias)
	EndIf

	If Select(cxAlias) == 0
		Loguear("CargPrFl: no existe la tabla " + cxAlias + ". Correr U_CriaTbPF().")
		Return 0
	EndIf

	nxTam := TamCpo(cxAlias + "_CODIGO", 0)

	If nxTam <= 0
		Loguear("CargPrFl: no existe " + cxAlias + "_CODIGO en el diccionario.")
		Return 0
	EndIf

	// La MISMA regla que usa la traduccion: ceros a la izquierda. Si el maestro
	// se cargara con PadR -"01    "- y los datos se tradujeran con PadL
	// -"000001"-, el seek no engancharia nunca.
	cxCodPad := CodNuevo(cxCod, nxTam)

	(cxAlias)->(dbSetOrder(1))

	If (cxAlias)->(dbSeek(xFilial(cxAlias) + cxCodPad))
		Return 0
	EndIf

	RecLock(cxAlias, .T.)
	PutCpo(cxAlias, cxAlias + "_FILIAL", xFilial(cxAlias))
	PutCpo(cxAlias, cxAlias + "_CODIGO", cxCodPad)
	PutCpo(cxAlias, cxAlias + "_DESC"  , cxDesc)

	// Los rangos solo existen en ZAD -peso- y ZAF -kilometros-. En ZAE los
	// campos no estan y PutCpo los ignora solo.
	PutCpo(cxAlias, "ZAD_PESOIN", nxDesde)
	PutCpo(cxAlias, "ZAD_PESOFI", nxHasta)
	PutCpo(cxAlias, "ZAF_KM1"   , nxDesde)
	PutCpo(cxAlias, "ZAF_KM2"   , nxHasta)

	(cxAlias)->(MsUnlock())

Return 1

//-----------------------------------------------------------------------------
// U_MigZ12Ge / U_MigZ12Ap - Jerarquia y categoria de credito: de la SX5 a maestro propio,
//              con codigo nuevo de SEIS posiciones.
//
// POR QUE ESTOS DOS SI SE RECODIFICAN Y LOS DE LOGISTICA NO
//
// ZAD, ZAE y ZAF conservan su codigo porque el suyo ya era un correlativo de
// dos posiciones que la Z21 y el combo de la SC5 compartian: cambiarlo seria
// romper algo que funciona, sin ganar nada.
//
// Jerarquia y categoria son otra cosa. Hoy viven en las tablas genericas Z2 y
// Z1 de la SX5 -una estructura de clave y descripcion, sin lugar para el
// porcentaje ni el tipo- y sus claves son de TRES y UNA posicion. Pasan a tener
// maestro propio, y el MIT044 define el codigo del maestro en SEIS. Se respeta
// la especificacion: codigo nuevo, correlativo limpio.
//
// Eso si obliga a tocar datos: la SA1 tiene los codigos viejos cargados y hay
// que traducirlos. Es la unica migracion de datos de todo el desarrollo.
//
// COMO ASIGNA LOS CODIGOS
//
// Recorre la tabla generica ordenada por su clave y numera 000001, 000002, ...
// Es determinista: correr la rutina dos veces sobre los mismos datos da el
// mismo mapeo. Los valores que algun cliente use y que NO esten en la SX5
// -huerfanos- se agregan al final con el mismo criterio, porque si no quedarian
// fuera del maestro y esos clientes no se podrian volver a grabar.
//
// SEGURIDAD
//
//   U_MigZ12Ge solo arma el mapeo y lo deja en el archivo y en el log. No escribe tablas.
//   Antes del UPDATE respalda la SA1 entera en ZBK_SA1_PRFL.
//   Aborta si ALGUN codigo del archivo ya existe en el maestro: no mezcla dos
//   cargas. Otros registros con codigos distintos (por ejemplo de prueba) no
//   molestan y se conservan.
//
// Para volver atras: restaurar desde ZBK_SA1_PRFL por R_E_C_N_O_.
//-----------------------------------------------------------------------------
// DOS MODOS, Y EL ORDEN ENTRE ELLOS ES LO QUE HACE QUE ESTO SE PUEDA REPLICAR
//
//   U_MigZ12Ge()   GENERAR   lee la SX5 y la SA1, arma el mapeo y lo graba en
//                            un archivo. No toca ninguna tabla.
//   U_MigZ12Ap()   APLICAR   lee ese archivo y lo ejecuta.
//
// Son dos User Function SIN parametros a proposito: asi se pueden correr desde
// ejecfonte, que arma U_<nombre>() y no deja pasar argumentos. La logica esta
// una sola vez, en la Static MigraZ12(nxModo).
//
// Por que separado y no todo junto: el correlativo se calcula a partir de lo
// que la SX5 tenga EN ESE AMBIENTE. Si se generara de nuevo en produccion, y
// alli la tabla generica tiene una clave mas o una menos que en pruebas, el
// mismo codigo viejo terminaria en un codigo nuevo distinto, y los clientes
// quedarian apuntando a la jerarquia equivocada. Sin ruido, sin error.
//
// El mapeo se genera UNA VEZ, se revisa, y el MISMO ARCHIVO viaja a produccion.
// Eso es lo que garantiza que los dos ambientes queden iguales.
//
// El archivo es un CSV con punto y coma, editable a mano:
//
//   TABGEN;VIEJO;NUEVO;DESCRIPCION;HUERFANO
//   Z2;001;000001;GANADERO;N
//   Z2;XX;000007;;S
//
// Se puede corregir antes de aplicarlo: cambiar una descripcion, sacar una
// linea de un codigo que no se quiere migrar, o reordenar. Lo unico que no hay
// que hacer es repetir un NUEVO, porque dos jerarquias distintas terminarian
// en el mismo codigo.
//-----------------------------------------------------------------------------
User Function MigZ12Ge()

	MigraZ12(1)

Return

//-----------------------------------------------------------------------------
// U_MigZ12Ap - Modo APLICAR: lee el archivo de homologacion revisado, carga
//              ZAB/ZAC y traduce la SA1 (respaldo previo en ZBK_SA1_PRFL).
//-----------------------------------------------------------------------------
User Function MigZ12Ap()

	MigraZ12(2)

Return

//-----------------------------------------------------------------------------
// MigraZ12 - Logica comun de los dos modos. 1 = generar, 2 = aplicar.
//-----------------------------------------------------------------------------
Static Function MigraZ12(nxModo)

	Local cxArq := ArqMapa()

	If !AbreDic("SX5")
		Return
	EndIf

	AbreLog(If(nxModo == 1, "U_MigZ12Ge (generar mapeo)", "U_MigZ12Ap (aplicar mapeo)"))

	If nxModo == 1
		GeneraMap(cxArq)
	Else
		AplicaMap(cxArq)
	EndIf

Return

//-----------------------------------------------------------------------------
// ArqMapa - Donde vive el archivo de homologacion.
//           En \system\ del server, que es lo que viaja entre ambientes.
//-----------------------------------------------------------------------------
Static Function ArqMapa()
Return "\system\PRFL_HOMOLOGACION.csv"

//-----------------------------------------------------------------------------
// GeneraMap - Modo 1. Arma el mapeo y lo deja en el archivo. No escribe tablas.
//-----------------------------------------------------------------------------
Static Function GeneraMap(cxArq)

	Local axJuegos := {}
	Local axMapa   := {}
	Local cxEnter  := Chr(13) + Chr(10)
	Local cxSalida := ""
	Local cxResum  := ""
	Local nxHandle := 0
	Local nxHuerf  := 0
	Local nxI      := 0
	Local nxJ      := 0

	AAdd(axJuegos, {"Z2", "ZAB", "A1_XJERARQ", "Jerarquia de cliente"})
	AAdd(axJuegos, {"Z1", "ZAC", "A1_XCATCR" , "Categoria de credito"})

	cxSalida := "TABGEN;VIEJO;NUEVO;DESCRIPCION;HUERFANO" + cxEnter

	For nxI := 1 To Len(axJuegos)

		axMapa := {}
		ArmaMapa(axJuegos[nxI][1], axJuegos[nxI][2], axJuegos[nxI][3], @axMapa)

		For nxJ := 1 To Len(axMapa)
			cxSalida += axJuegos[nxI][1] + ";" + ;
			            AllTrim(axMapa[nxJ][1]) + ";" + ;
			            axMapa[nxJ][2] + ";" + ;
			            AllTrim(axMapa[nxJ][3]) + ";" + ;
			            IIf(axMapa[nxJ][4], "S", "N") + cxEnter

			If axMapa[nxJ][4]
				nxHuerf++
			EndIf

			Loguear("MigZ12Ge: " + axJuegos[nxI][3] + "  [" + AllTrim(axMapa[nxJ][1]) + ;
			       "] -> [" + axMapa[nxJ][2] + "]  " + AllTrim(axMapa[nxJ][3]))
		Next nxJ

		cxResum += "   " + axJuegos[nxI][4] + ": " + cValToChar(Len(axMapa)) + " codigos" + cxEnter

	Next nxI

	nxHandle := FCreate(cxArq)

	If nxHandle < 0
		Aviso("Homologacion", "No se pudo crear " + cxArq + cxEnter + ;
		      "Error " + cValToChar(FError()), {"Ok"}, 3)
		Return
	EndIf

	FWrite(nxHandle, cxSalida)
	FClose(nxHandle)

	Aviso("Homologacion generada", ;
	      "Archivo: " + cxArq + cxEnter + cxEnter + ;
	      cxResum + ;
	      "   Huerfanos: " + cValToChar(nxHuerf) + cxEnter + cxEnter + ;
	      IIf(nxHuerf > 0, ;
	          "Los huerfanos son valores que algun cliente tiene cargados y" + cxEnter + ;
	          "que la tabla generica no conoce. Van sin descripcion: revisar" + cxEnter + ;
	          "el archivo antes de aplicarlo." + cxEnter + cxEnter, "") + ;
	      "REVISAR EL ARCHIVO y recien despues U_MigZ12Ap()." + cxEnter + ;
	      "El MISMO archivo es el que hay que llevar a produccion.", {"Ok"}, 3)

Return

//-----------------------------------------------------------------------------
// AplicaMap - Modo 2. Ejecuta el mapeo que dice el archivo.
//
// No recalcula nada: lo que esta en el archivo es lo que se aplica. Asi el
// resultado es identico en todos los ambientes donde se corra con el mismo
// archivo.
//-----------------------------------------------------------------------------
Static Function AplicaMap(cxArq)

	Local axLineas := {}
	Local axCampos := {}
	Local axZAB    := {}
	Local axZAC    := {}
	Local cxTodo   := ""
	Local cxEnter  := Chr(13) + Chr(10)
	Local nxUpd    := 0
	Local nxI      := 0
	Local nxPrev   := 0
	Local axColis  := {}
	Local cxMsg    := ""

	If !File(cxArq)
		Aviso("Homologacion", "No existe " + cxArq + cxEnter + cxEnter + ;
		      "Correr primero U_MigZ12Ge() para generarlo, o copiar el" + cxEnter + ;
		      "archivo del ambiente donde ya se genero.", {"Ok"}, 3)
		Return
	EndIf

	cxTodo   := MemoRead(cxArq)
	axLineas := StrTokArr(StrTran(cxTodo, Chr(13), ""), Chr(10))

	For nxI := 1 To Len(axLineas)

		If Empty(AllTrim(axLineas[nxI])) .Or. "TABGEN;" $ axLineas[nxI]
			Loop
		EndIf

		axCampos := Separa(axLineas[nxI], ";", .T.)

		If Len(axCampos) < 4
			Loop
		EndIf

		// TABGEN, VIEJO, NUEVO, DESCRIPCION
		If AllTrim(axCampos[1]) == "Z2"
			AAdd(axZAB, {AllTrim(axCampos[2]), AllTrim(axCampos[3]), AllTrim(axCampos[4])})
		ElseIf AllTrim(axCampos[1]) == "Z1"
			AAdd(axZAC, {AllTrim(axCampos[2]), AllTrim(axCampos[3]), AllTrim(axCampos[4])})
		EndIf

	Next nxI

	If Empty(axZAB) .And. Empty(axZAC)
		Aviso("Homologacion", "El archivo no tiene ninguna linea util.", {"Ok"}, 3)
		Return
	EndIf

	// Choque de codigos: se controla en los DOS maestros antes de respaldar o
	// grabar nada, asi no queda una carga a medias. Que el maestro tenga otros
	// registros (de prueba, por ejemplo) no es problema mientras no repitan un
	// codigo del archivo. Correr esto dos veces tambien queda frenado aca: la
	// segunda vez todos los codigos ya existen.
	nxPrev := ColisMae("ZAB", axZAB, @axColis) + ColisMae("ZAC", axZAC, @axColis)

	If !Empty(axColis)
		cxMsg := "NO se cargo nada." + cxEnter + cxEnter + ;
		         "Estos codigos del archivo ya existen en el maestro:" + cxEnter + cxEnter
		For nxI := 1 To Len(axColis)
			cxMsg += "   " + axColis[nxI] + cxEnter
			Loguear("MigZ12Ap: choque " + axColis[nxI])
		Next nxI
		cxMsg += cxEnter + "Borrar o recodificar esos registros y volver a correr U_MigZ12Ap()." + cxEnter + ;
		         "Si la homologacion ya se aplico antes, no hace falta volver a correrla."
		Aviso("Homologacion", cxMsg, {"Ok"}, 3)
		Return
	EndIf

	If !MsgYesNo("Se va a aplicar el mapeo de " + cxArq + cxEnter + cxEnter + ;
	             "   ZAB - jerarquia    : " + cValToChar(Len(axZAB)) + " codigos" + cxEnter + ;
	             "   ZAC - cat. credito : " + cValToChar(Len(axZAC)) + " codigos" + cxEnter + ;
	             IIf(nxPrev > 0, "   Ya habia " + cValToChar(nxPrev) + " registros con otros codigos: se conservan." + cxEnter, "") + cxEnter + ;
	             "Carga los dos maestros y reescribe los dos campos de la SA1." + cxEnter + ;
	             "Antes se respalda la SA1 en ZBK_SA1_PRFL." + cxEnter + cxEnter + ;
	             "Confirma?", "Aplicar homologacion")
		Return
	EndIf

	If !RespSA1()
		Return
	EndIf

	If !Empty(axZAB)
		nxUpd += AplicMapa("ZAB", "A1_XJERARQ", axZAB)
	EndIf

	If !Empty(axZAC)
		nxUpd += AplicMapa("ZAC", "A1_XCATCR", axZAC)
	EndIf

	Aviso("Homologacion aplicada", ;
	      "Codigos traducidos en la SA1: " + cValToChar(nxUpd) + cxEnter + cxEnter + ;
	      "Respaldo de la SA1 en ZBK_SA1_PRFL." + cxEnter + ;
	      "Detalle completo en \system\PRFL_LOG.txt." + cxEnter + cxEnter + ;
	      "Siguiente paso: U_RevFKVer() para verificar.", {"Ok"}, 3)

Return

//-----------------------------------------------------------------------------
// ArmaMapa - Construye el mapeo codigo viejo -> codigo nuevo de seis.
//
// Primero lo que esta en la tabla generica, en orden de clave. Despues los
// huerfanos: valores que algun cliente tiene cargados y que la SX5 no conoce.
// Devuelve .F. si el maestro ya tiene datos, para no mezclar dos cargas.
//
// Cada elemento del mapa es  { viejo, nuevo, descripcion, es_huerfano }
//-----------------------------------------------------------------------------
Static Function ArmaMapa(cxTabGen, cxMaestro, cxCampoA1, axMapa)

	Local cxQry  := ""
	Local cxAls  := "QRY_MIG"
	Local cxVal  := ""
	Local nxTam  := 0

	If Select(cxMaestro) == 0
		dbSelectArea(cxMaestro)
	EndIf

	If Select(cxMaestro) == 0
		Aviso("Migracion", "No existe la tabla " + cxMaestro + ". Correr U_CriaTbPF().", {"Ok"}, 3)
		Return .F.
	EndIf

	nxTam := TamCpo(cxMaestro + "_CODIGO", 0)

	If nxTam <= 0
		Aviso("Migracion", "No existe " + cxMaestro + "_CODIGO en el diccionario.", {"Ok"}, 3)
		Return .F.
	EndIf

	// ---- 1) lo que esta en la tabla generica ----
	dbSelectArea("SX5")
	SX5->(dbSetOrder(1))   // X5_FILIAL + X5_TABELA + X5_CHAVE

	If SX5->(dbSeek(xFilial("SX5") + PadR(cxTabGen, TamCpo("X5_TABELA", 2))))
		While !SX5->(Eof()) .And. ;
		      SX5->X5_FILIAL == xFilial("SX5") .And. ;
		      AllTrim(SX5->X5_TABELA) == cxTabGen

			If !Empty(AllTrim(SX5->X5_CHAVE))
				AAdd(axMapa, {AllTrim(SX5->X5_CHAVE), ;
				              "", ;
				              AllTrim(X5Descri()), ;
				              .F.})
			EndIf

			SX5->(dbSkip())
		EndDo
	EndIf

	// ---- 2) los huerfanos que usan los clientes ----
	If Select(cxAls) > 0
		(cxAls)->(dbCloseArea())
	EndIf

	cxQry := " SELECT DISTINCT " + cxCampoA1 + " AS COD "
	cxQry += "   FROM " + RetSqlName("SA1")
	cxQry += "  WHERE D_E_L_E_T_ = ' ' "
	cxQry += "    AND " + cxCampoA1 + " <> ' ' "
	cxQry += "  ORDER BY 1 "

	cxQry := ChangeQuery(cxQry)

	TCQuery cxQry New Alias (cxAls)

	While !(cxAls)->(Eof())

		cxVal := AllTrim((cxAls)->COD)

		If aScan(axMapa, {|x| x[1] == cxVal}) == 0
			AAdd(axMapa, {cxVal, "", ;
			              "SIN DESCRIPCION - venia solo de la SA1", .T.})
		EndIf

		(cxAls)->(dbSkip())

	EndDo

	(cxAls)->(dbCloseArea())

	// ---- 3) recien ahora se asignan los codigos nuevos ----
	// Va en una pasada aparte a proposito: el criterio depende del CONJUNTO de
	// claves, no de cada una por separado, asi que hay que tenerlas todas.
	AsigCods(axMapa, cxMaestro, nxTam)

	// Control de colision. Rellenar con ceros conserva la identidad del codigo,
	// pero dos claves viejas distintas pueden caer en el mismo codigo nuevo:
	// "1" y "01" dan las dos "000001". Si eso pasa, dos jerarquias terminarian
	// siendo una sola y los clientes de la segunda quedarian mal clasificados,
	// sin ningun error a la vista.
	VerColis(axMapa, cxMaestro)

Return .T.

//-----------------------------------------------------------------------------
// AsigCods - Asigna el codigo nuevo a todo el mapa, con UN criterio para todo
//            el maestro.
//
// POR QUE EL CRITERIO ES POR MAESTRO Y NO POR CODIGO
//
// Si todas las claves son numericas, rellenar con ceros es lo mejor: conserva
// la identidad -el 001 se reconoce dentro del 000001- y no depende del orden.
//
// Pero cuando las claves son letras, rellenar da codigos como "00000A", que
// mezclan relleno con letra y no se parecen a un codigo de maestro. Ahi se
// numera de cero: A pasa a 000001, B a 000002.
//
// La decision se toma sobre el CONJUNTO, no valor por valor, y el motivo es
// evitar una colision que seria invisible: mezclando los dos criterios en un
// mismo maestro, una clave "1" daria "000001" por relleno y una clave "A"
// daria "000001" por correlativo. Dos registros distintos, el mismo codigo.
//
// Cuando se numera, el orden es el de la clave vieja -que es como viene de la
// SX5- y los huerfanos quedan al final. Es determinista, pero igual conviene
// mirar el mapeo antes de aplicarlo: es el archivo el que manda, no la rutina.
//-----------------------------------------------------------------------------
Static Function AsigCods(axMapa, cxMaestro, nxTam)

	Local lxTodoNum := .T.
	Local nxI       := 0

	For nxI := 1 To Len(axMapa)
		If !EsNumer(axMapa[nxI][1])
			lxTodoNum := .F.
			Exit
		EndIf
	Next nxI

	For nxI := 1 To Len(axMapa)
		If lxTodoNum
			axMapa[nxI][2] := CodNuevo(axMapa[nxI][1], nxTam)
		Else
			axMapa[nxI][2] := StrZero(nxI, nxTam)
		EndIf
	Next nxI

	Loguear("AsigCods: " + cxMaestro + " -> " + ;
	       IIf(lxTodoNum, "relleno con ceros (todas las claves son numericas)", ;
	                      "correlativo (hay claves no numericas)") + ;
	       "  " + cValToChar(Len(axMapa)) + " codigos")

Return

//-----------------------------------------------------------------------------
// EsNumer - .T. si el valor es solo digitos. Vacio no cuenta como numerico.
//-----------------------------------------------------------------------------
Static Function EsNumer(cxVal)

	Local cxTxt := AllTrim(cxVal)
	Local nxI   := 0

	If Empty(cxTxt)
		Return .F.
	EndIf

	For nxI := 1 To Len(cxTxt)
		If !(SubStr(cxTxt, nxI, 1) $ "0123456789")
			Return .F.
		EndIf
	Next nxI

Return .T.

//-----------------------------------------------------------------------------
// CodNuevo - LA REGLA DE CODIFICACION, una sola para todos los maestros.
//
// El codigo nuevo es el viejo rellenado con CEROS A LA IZQUIERDA hasta el
// tamano del campo:
//
//     01  ->  000001        001  ->  000001        A  ->  00000A
//
// No es un correlativo nuevo: conserva la identidad del codigo. Eso tiene tres
// consecuencias que importan:
//
//   1. Es mecanica. No depende de que haya en la SX5 de cada ambiente, asi que
//      pruebas y produccion dan lo mismo aunque sus datos difieran.
//   2. Es legible. El 01 sigue siendo reconocible dentro del 000001, y quien
//      conoce los codigos de hoy no tiene que aprender otros.
//   3. Es reversible sin tabla de equivalencias: alcanza con sacar los ceros.
//-----------------------------------------------------------------------------
Static Function CodNuevo(cxViejo, nxTam)

	Local cxVal := AllTrim(cxViejo)

	If nxTam <= 0 .Or. Len(cxVal) >= nxTam
		Return cxVal
	EndIf

Return PadL(cxVal, nxTam, "0")

//-----------------------------------------------------------------------------
// VerColis - Avisa si dos codigos viejos distintos dan el mismo codigo nuevo.
//-----------------------------------------------------------------------------
Static Function VerColis(axMapa, cxMaestro)

	Local cxMsg := ""
	Local nxI   := 0
	Local nxJ   := 0

	For nxI := 1 To Len(axMapa)
		For nxJ := nxI + 1 To Len(axMapa)
			If axMapa[nxI][2] == axMapa[nxJ][2]
				cxMsg += "   [" + axMapa[nxI][1] + "] y [" + axMapa[nxJ][1] + ;
				         "] dan los dos [" + axMapa[nxI][2] + "]" + Chr(13) + Chr(10)
			EndIf
		Next nxJ
	Next nxI

	If !Empty(cxMsg)
		Aviso("Colision de codigos - " + cxMaestro, ;
		      "Dos codigos viejos distintos caen en el mismo codigo nuevo:" + ;
		      Chr(13) + Chr(10) + Chr(13) + Chr(10) + cxMsg + Chr(13) + Chr(10) + ;
		      "Hay que corregirlo A MANO en el archivo de homologacion antes" + Chr(13) + Chr(10) + ;
		      "de aplicarlo, o los dos terminan siendo el mismo registro.", {"Ok"}, 3)
	EndIf

Return

//-----------------------------------------------------------------------------
// RespSA1 - Respaldo de la SA1 antes de traducir. Una sola vez.
//-----------------------------------------------------------------------------
Static Function RespSA1()

Return HacerBkp("SA1", "ZBK_SA1_PRFL", ;
                "R_E_C_N_O_, A1_FILIAL, A1_COD, A1_LOJA, A1_XJERARQ, A1_XCATCR")

//-----------------------------------------------------------------------------
// ColisMae - Busca en el maestro los codigos NUEVOS del mapa.
//
// Agrega a axColis una linea por cada codigo que ya existe (con la descripcion
// que tiene hoy, para que se reconozca el registro de prueba) y devuelve cuantos
// registros tenia el maestro antes de empezar, solo para informarlo.
//-----------------------------------------------------------------------------
Static Function ColisMae(cxMaestro, axMapa, axColis)

	Local nxPrev := 0
	Local nxTam  := 0
	Local nxI    := 0
	Local nxPos  := 0

	If Empty(axMapa)
		Return 0
	EndIf

	If Select(cxMaestro) == 0
		dbSelectArea(cxMaestro)
	EndIf

	nxTam := TamCpo(cxMaestro + "_CODIGO", 6)

	// cuantos habia (solo informativo)
	(cxMaestro)->(dbSetOrder(1))   // FILIAL + CODIGO
	(cxMaestro)->(dbSeek(xFilial(cxMaestro)))
	While !(cxMaestro)->(Eof()) .And. (cxMaestro)->(FieldGet(FieldPos(cxMaestro + "_FILIAL"))) == xFilial(cxMaestro)
		nxPrev++
		(cxMaestro)->(dbSkip())
	EndDo

	// choque codigo por codigo
	For nxI := 1 To Len(axMapa)
		If (cxMaestro)->(dbSeek(xFilial(cxMaestro) + PadR(axMapa[nxI][2], nxTam)))
			AAdd(axColis, cxMaestro + " " + axMapa[nxI][2] + " (hoy: " + ;
			     AllTrim((cxMaestro)->(FieldGet(FieldPos(cxMaestro + "_DESC")))) + ")" + ;
			     " <- viejo " + axMapa[nxI][1])
		EndIf
	Next nxI

	// Traduccion en cadena. Si un cliente de prueba quedo con un codigo de seis
	// en la SA1 (ej. 000001), la generacion lo toma como huerfano y el archivo
	// trae 000001 como VIEJO y tambien como NUEVO de otra linea. El UPDATE de la
	// primera linea pasa clientes a 000001 y el de la otra los vuelve a mover,
	// mezclando dos jerarquias sin ningun error. Se frena aca.
	For nxI := 1 To Len(axMapa)
		nxPos := aScan(axMapa, {|x| AllTrim(x[1]) == AllTrim(axMapa[nxI][2])})
		// la misma linea (viejo = nuevo) no es cadena: no mueve a nadie dos veces
		If nxPos > 0 .And. nxPos <> nxI
			AAdd(axColis, cxMaestro + " " + axMapa[nxI][2] + " es codigo NUEVO y tambien VIEJO en el archivo" + ;
			     " (algun cliente de la SA1 ya tiene ese codigo cargado)")
		EndIf
	Next nxI

Return nxPrev

//-----------------------------------------------------------------------------
// AplicMapa - Carga el maestro y traduce el campo de la SA1.
//
// El UPDATE compara contra el codigo viejo sin rellenar: la base ignora los
// espacios finales al comparar CHAR, y el valor viejo quedo alineado a la
// izquierda cuando se amplio la columna.
//
// Pisar dos veces el mismo cliente solo podria pasar si un codigo NUEVO
// tambien figura como VIEJO en el archivo (un cliente de prueba con codigo de
// seis). ColisMae lo detecta antes de empezar y no deja aplicar.
//-----------------------------------------------------------------------------
Static Function AplicMapa(cxMaestro, cxCampoA1, axMapa)

	Local cxQry  := ""
	Local nxUpd  := 0
	Local nxI    := 0
	Local nxTam  := 0

	If Select(cxMaestro) == 0
		dbSelectArea(cxMaestro)
	EndIf

	// El choque de codigos ya lo controlo AplicaMap antes de empezar (ColisMae).
	// Aca se vuelve a mirar codigo por codigo como resguardo: si alguno aparecio
	// en el medio, no se duplica, se deja constancia y se sigue con la traduccion.
	(cxMaestro)->(dbSetOrder(1))   // FILIAL + CODIGO
	nxTam := TamCpo(cxMaestro + "_CODIGO", 6)

	For nxI := 1 To Len(axMapa)

		// alta en el maestro (salvo que el codigo ya exista: ver arriba)
		If (cxMaestro)->(dbSeek(xFilial(cxMaestro) + PadR(axMapa[nxI][2], nxTam)))
			Loguear("MigZ12Ap: " + cxMaestro + " " + axMapa[nxI][2] + " ya existia, no se duplica.")
		Else
			RecLock(cxMaestro, .T.)
			PutCpo(cxMaestro, cxMaestro + "_FILIAL", xFilial(cxMaestro))
			PutCpo(cxMaestro, cxMaestro + "_CODIGO", axMapa[nxI][2])
			PutCpo(cxMaestro, cxMaestro + "_DESC"  , axMapa[nxI][3])
			// Porcentaje en cero = el maestro se ignora y no altera ningun precio.
			// Se carga asi a proposito: el valor comercial lo define despues quien
			// corresponda, sin que la migracion invente numeros.
			PutCpo(cxMaestro, cxMaestro + "_PERC"  , 0)
			PutCpo(cxMaestro, cxMaestro + "_TIPO"  , "1")
			(cxMaestro)->(MsUnlock())
		EndIf

		// traduccion en la SA1
		cxQry := " UPDATE " + RetSqlName("SA1")
		cxQry += "    SET " + cxCampoA1 + " = '" + axMapa[nxI][2] + "' "
		cxQry += "  WHERE D_E_L_E_T_ = ' ' "
		cxQry += "    AND " + cxCampoA1 + " = '" + axMapa[nxI][1] + "' "

		If TCSQLExec(cxQry) < 0
			Loguear("MigZ12Ap: FALLO el update de " + cxCampoA1 + " [" + ;
			       axMapa[nxI][1] + "] -> [" + axMapa[nxI][2] + "]  " + TCSQLError())
		Else
			nxUpd++
		EndIf

	Next nxI

Return nxUpd

//-----------------------------------------------------------------------------
// AmplCpo - Amplia a C,6 los campos que ya existen mas chicos.
//
// Los codigos de los maestros son C,6 -lo que dice el MIT044-, asi que todo
// campo que los referencie tiene que entrar en 6. Hoy no entran:
//
//   A1_XJERARQ  C,3    A1_XCATCR   C,1
//   C5_XCAMION  C,2    C5_XRUTAFL  C,2    C5_XDISTFL  C,2
//   Z21_CAMION  C,2    Z21_RUTA    C,2    Z21_DISTAN  C,2
//
// AMPLIAR NUNCA PIERDE DATOS: el valor viejo queda alineado a la izquierda y
// rellenado con espacios. "01" pasa a "01    ". Achicar si perderia, por eso
// la rutina solo agranda y deja como esta cualquier campo que ya sea >= 6.
//
// Lo que esto NO hace es traducir: "01    " no tiene por que ser el codigo del
// maestro nuevo. Eso es la HOMOLOGACION, va despues de cargar los maestros y
// su mapeo esta en el documento, no aca.
//
// Ademas se VACIA el X3_CBOX. Varios de estos campos hoy resuelven con un
// combo de valores fijos; desde que pasan a tener maestro, el combo compite
// con el F3 y muestra opciones que ya no son las validas.
//
// Y se VACIA el X3_WHEN. Los tres campos de la SC5 tenian
// M->C5_XRECALM == "1", y C5_XRECALM se inicializa en "2": con esa condicion
// puesta nunca se habilitan en pantalla, por mas que tengan el F3 enganchado.
// Quien decide si el camion se eligio a mano es C5_XCAMMAN, que lo escribe el
// proceso, asi que la condicion vieja sale.
//
// El tamano y el vaciado son INDEPENDIENTES: un campo que ya este en C,6 -por
// una corrida anterior- igual pasa por la limpieza del combo y del when. Por
// eso la rutina no corta con Loop cuando el tamano ya alcanza.
//-----------------------------------------------------------------------------
Static Function AmplCpo()

	Local axCpos  := {}
	Local cxAntWh := ""
	Local lxTam   := .F.
	Local lxLimp  := .F.
	Local nxNuevo := 6
	Local nxCamb  := 0
	Local nxI     := 0
	Local nxTam   := 0

	AAdd(axCpos, "A1_XJERARQ")
	AAdd(axCpos, "A1_XCATCR")
	AAdd(axCpos, "C5_XCAMION")
	AAdd(axCpos, "C5_XRUTAFL")
	AAdd(axCpos, "C5_XDISTFL")
	AAdd(axCpos, "Z21_CAMION")
	AAdd(axCpos, "Z21_RUTA")
	AAdd(axCpos, "Z21_DISTAN")

	dbSelectArea("SX3")

	For nxI := 1 To Len(axCpos)

		SX3->(dbSetOrder(2))

		If !SX3->(dbSeek(PadR(axCpos[nxI], 10)))
			Loguear("AmplCpo: no existe " + axCpos[nxI] + ", se saltea.")
			Loop
		EndIf

		nxTam   := SX3->X3_TAMANHO
		cxAntWh := AllTrim(SX3->X3_WHEN)

		lxTam  := nxTam < nxNuevo
		lxLimp := !Empty(AllTrim(SX3->X3_CBOX)) .Or. !Empty(cxAntWh)

		If !lxTam .And. !lxLimp
			Loop
		EndIf

		Loguear("AmplCpo: " + axCpos[nxI] + ;
		       "   C," + cValToChar(nxTam) + " -> C," + ;
		       cValToChar(If(lxTam, nxNuevo, nxTam)) + ;
		       "   combo anterior [" + AllTrim(SX3->X3_CBOX) + "]" + ;
		       "   when anterior [" + cxAntWh + "]")

		RecLock("SX3", .F.)
		If lxTam
			PutCpo("SX3", "X3_TAMANHO", nxNuevo)
		EndIf
		PutCpo("SX3", "X3_CBOX"   , "")
		PutCpo("SX3", "X3_CBOXSPA", "")
		PutCpo("SX3", "X3_CBOXENG", "")
		PutCpo("SX3", "X3_WHEN"   , "")
		SX3->(MsUnlock())

		nxCamb++

	Next nxI

Return nxCamb

//-----------------------------------------------------------------------------
// U_RevFKVer / U_RevFKApl - Engancha al maestro nuevo los campos que YA EXISTEN.
//
// POR QUE VA APARTE Y NO DENTRO DE U_InsPrFl()
//
// Los ocho campos de esta lista ya estan en el diccionario y TIENEN DATOS
// CARGADOS. No se crean: se les cambia el X3_F3 y el X3_VALID. Y en el momento
// en que un campo pasa a validar ExistCpo, todo valor que no este en el maestro
// nuevo queda invalido: la fila no se puede volver a grabar hasta corregirla.
//
// HASTA DONDE LLEGA ESTA VALIDACION
//
// No es una clave foranea. Protheus no crea constraints en la base: X3_VALID
// se evalua en la APLICACION, cuando el dato pasa por la pantalla o por un
// modelo que valide. Un UPDATE por SQL, una importacion o un RecLock en codigo
// escriben lo que sea, sin enterarse.
//
// Se ve en este mismo fuente: TradLogis y AplicMapa traducen con TCSQLExec y
// esquivan la validacion por completo, que es justo lo que necesitan para poder
// reescribir esos codigos.
//
// La consecuencia practica: la verificacion previa NO es una formalidad. No hay
// nada en la base que atrape despues un codigo huerfano; lo unico que hay es
// este control, antes de enganchar.
//
// La Z21 tiene hoy 161 tarifas cargadas con los camiones 01 a 04, las rutas
// 01 a 06 y las distancias 01 a 07. Si se revincula con los maestros vacios,
// esas 161 tarifas quedan trabadas.
//
// Por eso la rutina hace primero una VERIFICACION y no toca nada si algun
// codigo en uso falta en su maestro. El orden correcto es:
//   1) U_InsPrFl()  -> crea el diccionario
//   2) U_CriaTbPF() -> crea las tablas
//   3) cargar ZAA a ZAF, con los MISMOS codigos que ya estan en uso
//   4) U_RevFKApl()  -> recien aca se engancha la validacion
//
// U_RevFKVer() verifica y no escribe nada: sirve para ver que falta cargar.
//-----------------------------------------------------------------------------
User Function RevFKVer()

	RevincFK(.T.)

Return

//-----------------------------------------------------------------------------
// U_RevFKApl - Verifica y, si no falta ningun codigo, engancha F3 y validaciones.
//              Correr antes U_RevFKVer() para ver que falta.
//
// Son dos User Function SIN parametros a proposito: asi se pueden correr desde
// ejecfonte, que arma U_<nombre>() y no deja pasar argumentos. La logica esta
// una sola vez, en la Static RevincFK(lxSoloVer).
//-----------------------------------------------------------------------------
User Function RevFKApl()

	RevincFK(.F.)

Return

//-----------------------------------------------------------------------------
// RevincFK - Logica comun. lxSoloVer .T. = solo verifica; .F. = verifica y engancha.
//-----------------------------------------------------------------------------
Static Function RevincFK(lxSoloVer)

	Local axCpos  := {}
	Local axFalta := {}
	Local cxEnter := Chr(13) + Chr(10)
	Local cxMsg   := ""
	Local nxCamb  := 0
	Local nxI     := 0

	Default lxSoloVer := .F.

	// tabla de datos | campo | maestro | permite vacio | descripcion
	AAdd(axCpos, {"Z21", "Z21_CAMION", "ZAD", .F., "Camion de la tarifa"})
	AAdd(axCpos, {"Z21", "Z21_RUTA"  , "ZAE", .F., "Ruta de la tarifa"})
	AAdd(axCpos, {"Z21", "Z21_DISTAN", "ZAF", .F., "Distancia de la tarifa"})

	AAdd(axCpos, {"SC5", "C5_XCAMION", "ZAD", .T., "Camion del pedido"})
	AAdd(axCpos, {"SC5", "C5_XRUTAFL", "ZAE", .T., "Ruta del pedido"})
	AAdd(axCpos, {"SC5", "C5_XDISTFL", "ZAF", .T., "Distancia del pedido"})

	// Estos dos hoy apuntan a las tablas genericas Z1 y Z2 de la SX5. Pasan a
	// un maestro propio porque la SX5 guarda clave y descripcion, y nada mas:
	// el porcentaje y el tipo de afectacion no entran ahi.
	AAdd(axCpos, {"SA1", "A1_XJERARQ", "ZAB", .T., "Jerarquia del cliente"})
	AAdd(axCpos, {"SA1", "A1_XCATCR" , "ZAC", .T., "Categoria de credito"})

	If !AbreDic("SX3")
		Return
	EndIf

	AbreLog(IIf(lxSoloVer, "U_RevFKVer (solo verificar)", "U_RevFKApl (enganchar)"))

	// ---- VERIFICACION: que todo codigo en uso exista en su maestro ----
	For nxI := 1 To Len(axCpos)
		VerifFK(axCpos[nxI][1], axCpos[nxI][2], axCpos[nxI][3], @axFalta)
	Next nxI

	If !Empty(axFalta)
		cxMsg := "NO se revinculo nada." + cxEnter + cxEnter + ;
		         "Hay codigos EN USO que todavia no existen en su maestro." + cxEnter + ;
		         "Cargarlos primero, o las filas que los usan quedan trabadas:" + cxEnter + cxEnter
		For nxI := 1 To Len(axFalta)
			cxMsg += "   " + axFalta[nxI] + cxEnter
		Next nxI
		Aviso("Revinculacion", cxMsg, {"Ok"}, 3)
		Return
	EndIf

	If lxSoloVer
		Aviso("Revinculacion", ;
		      "Verificacion OK: todos los codigos en uso existen en su maestro." + cxEnter + ;
		      "No se escribio nada porque se pidio solo verificar.", {"Ok"}, 3)
		Return
	EndIf

	If !MsgYesNo("La verificacion paso: todos los codigos en uso existen." + cxEnter + cxEnter + ;
	             "Se van a enganchar la consulta F3 y la validacion de los ocho" + cxEnter + ;
	             "campos contra los maestros ZAB a ZAF." + cxEnter + cxEnter + ;
	             "Confirma?", "Revinculacion")
		Return
	EndIf

	// ---- APLICACION ----
	dbSelectArea("SX3")

	For nxI := 1 To Len(axCpos)
		nxCamb += PoneFK(axCpos[nxI][2], axCpos[nxI][3], axCpos[nxI][4])
	Next nxI

	Aviso("Revinculacion", ;
	      "Campos revinculados: " + cValToChar(nxCamb) + cxEnter + cxEnter + ;
	      "El valor anterior de cada X3_F3 y X3_VALID quedo en" + cxEnter + ;
	      "\system\PRFL_LOG.txt, por si hay que volver atras." + cxEnter + cxEnter + ;
	      "Salga y vuelva a entrar para que tome el diccionario.", {"Ok"}, 3)

Return

//-----------------------------------------------------------------------------
// VerifFK - Junta en axFalta los codigos que un campo usa hoy y que NO existen
//           en el maestro al que se lo quiere enganchar.
//
// Se resuelve por SQL y no recorriendo la tabla: la SC5 puede tener cientos de
// miles de pedidos y lo unico que interesa son los valores DISTINTOS.
//-----------------------------------------------------------------------------
Static Function VerifFK(cxTabla, cxCampo, cxMaestro, axFalta)

	Local cxQry := ""
	Local cxAls := "QRY_FK"
	Local cxVal := ""
	Local nxTam := 0

	If Select(cxMaestro) == 0
		AAdd(axFalta, cxMaestro + " - la tabla no existe todavia. Correr U_CriaTbPF().")
		Return
	EndIf

	nxTam := TamCpo(cxMaestro + "_CODIGO", 0)

	If nxTam <= 0
		AAdd(axFalta, cxMaestro + "_CODIGO no esta en el diccionario. Correr U_InsPrFl().")
		Return
	EndIf

	If Select(cxAls) > 0
		(cxAls)->(dbCloseArea())
	EndIf

	cxQry := " SELECT DISTINCT " + cxCampo + " AS COD "
	cxQry += "   FROM " + RetSqlName(cxTabla)
	cxQry += "  WHERE D_E_L_E_T_ = ' ' "
	cxQry += "    AND " + cxCampo + " <> ' ' "

	cxQry := ChangeQuery(cxQry)

	TCQuery cxQry New Alias (cxAls)

	dbSelectArea(cxMaestro)
	(cxMaestro)->(dbSetOrder(1))

	While !(cxAls)->(Eof())

		cxVal := AllTrim((cxAls)->COD)

		If !(cxMaestro)->(dbSeek(xFilial(cxMaestro) + PadR(cxVal, nxTam)))
			AAdd(axFalta, cxCampo + " usa [" + cxVal + "] y no esta en " + cxMaestro)
		EndIf

		(cxAls)->(dbSkip())

	EndDo

	(cxAls)->(dbCloseArea())

Return

//-----------------------------------------------------------------------------
// PoneFK - Escribe X3_F3, X3_VALID y X3_RELACAO en un campo que ya existe.
//          Devuelve 1 si lo cambio, 0 si no lo encontro.
//
// El X3_RELACAO se BLANQUEA a proposito. Estos campos venian con un
// inicializador fijo -A1_XJERARQ tenia "004", que es Bronce- y eso hacia
// nacer a todo cliente nuevo con ese codigo sin que nadie lo eligiera.
// Contra el maestro nuevo un valor fijo no sirve: el codigo lo elige el
// usuario con el F3, o lo deja vacio. El valor anterior queda en el log.
//-----------------------------------------------------------------------------
Static Function PoneFK(cxCampo, cxMaestro, lxVazio)

	Local cxValid := ""
	Local cxAntF3 := ""
	Local cxAntVl := ""
	Local cxAntRl := ""

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If !SX3->(dbSeek(PadR(cxCampo, 10)))
		Loguear("RevincFK: no existe el campo " + cxCampo + ", se saltea.")
		Return 0
	EndIf

	cxAntF3 := AllTrim(SX3->X3_F3)
	cxAntVl := AllTrim(SX3->X3_VALID)
	cxAntRl := AllTrim(SX3->X3_RELACAO)

	If lxVazio
		cxValid := "Vazio() .Or. ExistCpo('" + cxMaestro + "')"
	Else
		cxValid := "ExistCpo('" + cxMaestro + "')"
	EndIf

	// Queda en el archivo de log para poder revertir a mano si hiciera falta.
	Loguear("RevincFK: " + cxCampo + ;
	       "  F3 [" + cxAntF3 + "] -> [" + cxMaestro + "]" + ;
	       "  VALID [" + cxAntVl + "] -> [" + cxValid + "]" + ;
	       "  RELACAO [" + cxAntRl + "] -> []")

	RecLock("SX3", .F.)
	PutCpo("SX3", "X3_F3"     , cxMaestro)
	PutCpo("SX3", "X3_VALID"  , cxValid)
	PutCpo("SX3", "X3_RELACAO", "")
	SX3->(MsUnlock())

Return 1

//-----------------------------------------------------------------------------
// CriaCpoX - Alta de un campo propio en una tabla estandar, clonando una
//            plantilla del propio diccionario.
//
// Se clona un campo existente del mismo tipo para heredar picture, X3_USADO y
// X3_RESERV validos. Un campo armado desde cero con esos dos en blanco no se
// muestra en pantalla, que es la falla mas comun al crear campos por programa.
//
// cxPict, si viene informado, pisa la picture heredada.
// cxF3, si viene informado, engancha la consulta estandar al maestro nuevo.
//
// Devuelve 1 si lo creo, 0 si ya existia o no encontro plantilla.
//-----------------------------------------------------------------------------
Static Function CriaCpoX(cxAlias, cxCampo, cxTipo, nxTam, nxDec, cxTitulo, cxTitEng, ;
                         cxDesc, cxDesEng, cxValid, cxCbox, cxPict, cxPlant, cxVisual, cxF3)

	Local axTempl := {}
	Local cxTempl := ""
	Local cxOrdem := ""
	Local nxJ     := 0

	Default cxPict   := ""
	Default cxVisual := "A"   // A = alterable   V = solo visualizar
	Default cxF3     := ""

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If SX3->(dbSeek(PadR(cxCampo, 10)))
		Return 0
	EndIf

	cxTempl := BuscPlant(cxPlant)

	If Empty(cxTempl)
		Aviso("Diccionario " + cxAlias, "No se encontro plantilla para " + cxCampo + ".", {"Ok"}, 3)
		Return 0
	EndIf

	cxOrdem := ProxOrdem(cxAlias)

	// ProxOrdem devuelve vacio cuando la tabla no tiene lugar para un orden
	// mas alto. Crear el campo igual lo pondria al principio de la grilla.
	If Empty(cxOrdem)
		Return 0
	EndIf

	SX3->(dbSetOrder(2))
	SX3->(dbSeek(cxTempl))

	axTempl := {}
	For nxJ := 1 To SX3->(FCount())
		AAdd(axTempl, SX3->(FieldGet(nxJ)))
	Next nxJ

	RecLock("SX3", .T.)

	For nxJ := 1 To Len(axTempl)
		SX3->(FieldPut(nxJ, axTempl[nxJ]))
	Next nxJ

	PutCpo("SX3", "X3_ARQUIVO", cxAlias)
	PutCpo("SX3", "X3_ORDEM"  , cxOrdem)
	PutCpo("SX3", "X3_CAMPO"  , PadR(cxCampo, 10))
	PutCpo("SX3", "X3_TIPO"   , cxTipo)
	PutCpo("SX3", "X3_TAMANHO", nxTam)
	PutCpo("SX3", "X3_DECIMAL", nxDec)
	PutCpo("SX3", "X3_TITULO" , cxTitulo)
	PutCpo("SX3", "X3_TITSPA" , cxTitulo)
	PutCpo("SX3", "X3_TITENG" , cxTitEng)
	PutCpo("SX3", "X3_DESCRIC", cxDesc)
	PutCpo("SX3", "X3_DESCSPA", cxDesc)
	PutCpo("SX3", "X3_DESCENG", cxDesEng)
	// Ninguno de estos campos es obligatorio, y obligatorio se marca con el
	// campo NO VACIO: grabar "N" los dejaba pidiendo dato en pantalla.
	PutCpo("SX3", "X3_OBRIGAT", "")
	PutCpo("SX3", "X3_BROWSE" , IIf(cxVisual == "V", "N", "S"))
	PutCpo("SX3", "X3_VALID"  , cxValid)
	PutCpo("SX3", "X3_WHEN"   , "")
	PutCpo("SX3", "X3_F3"     , cxF3)
	PutCpo("SX3", "X3_CBOX"   , cxCbox)
	PutCpo("SX3", "X3_CBOXSPA", cxCbox)
	PutCpo("SX3", "X3_CBOXENG", cxCbox)
	PutCpo("SX3", "X3_RELACAO", "")
	PutCpo("SX3", "X3_PICTVAR", "")
	PutCpo("SX3", "X3_VISUAL" , cxVisual)
	PutCpo("SX3", "X3_CONTEXT", "R")
	PutCpo("SX3", "X3_PROPRI" , "U")
	PutCpo("SX3", "X3_NIVEL"  , 1)
	// X3_RESERV NO se toca: se hereda de la plantilla. Vaciarlo deja el campo
	// marcado como incompleto en el Configurador -sale en rojo- y lo diferencia
	// de los campos creados a mano.
	PutCpo("SX3", "X3_GRPSXG" , "")
	PutCpo("SX3", "X3_TRIGGER", "")
	PutCpo("SX3", "X3_VLDUSER", "")
	PutCpo("SX3", "X3_CONDSQL", "")
	PutCpo("SX3", "X3_IDXSRV" , "")
	PutCpo("SX3", "X3_CHECK"  , "")
	PutCpo("SX3", "X3_INIBRW" , "")

	If !Empty(cxPict)
		PutCpo("SX3", "X3_PICTURE", cxPict)
	EndIf

	// UN MEMO NO HEREDA FORMATO. La plantilla aporta X3_USADO y X3_RESERV, que
	// es lo unico que se le pide, pero su picture y su consulta son de un campo
	// de texto corto y sobre un memo no significan nada: la picture lo recorta
	// al mostrarlo y el F3 abre una consulta que no viene al caso.
	// El tamano de un memo tampoco es el largo del texto -el contenido va
	// aparte-, son las 10 posiciones del puntero.
	If cxTipo == "M"
		PutCpo("SX3", "X3_PICTURE", "")
		PutCpo("SX3", "X3_F3"     , "")
		PutCpo("SX3", "X3_TAMANHO", 10)
		PutCpo("SX3", "X3_DECIMAL", 0)
	EndIf

	SX3->(MsUnlock())

Return 1

//-----------------------------------------------------------------------------
// CriaSX6 - Los tres parametros.
//
// MV_XPRCCOM se crea en N a proposito: el desarrollo queda instalado y sin
// efecto sobre ningun precio hasta que alguien decida encenderlo.
//
// MV_XMAXDES se crea en 99,99 y NO es un control comercial. Es un resguardo
// tecnico: evita el precio cero y la division por cero al convertir un importe
// a porcentaje. Con 99,99 practicamente no restringe ningun descuento de
// negocio. Si algun dia hace falta un limite comercial de verdad, va en otro
// parametro y no pisando este.
//-----------------------------------------------------------------------------
Static Function CriaSX6()

	Local axPar  := {}
	Local nxCria := 0
	Local nxI    := 0

	//           variable      tipo  contenido  descripcion espanol
	AAdd(axPar, {"MV_XPRCCOM", "C", "N", ;
	             "Aplica la composicion del precio en el Pedido de Venta (S/N)", ;
	             "Applies composed price on Sales Order (S/N)"})

	AAdd(axPar, {"MV_XCALPRC", "C", "1", ;
	             "Modelo de calculo del precio compuesto: 1=Multiplicativo (cascada) 2=Aditivo", ;
	             "Composed price model: 1=Multiplicative (cascade) 2=Additive"})

	AAdd(axPar, {"MV_XMAXDES", "N", "99.99", ;
	             "Tope maximo de descuento acumulado, en porcentaje", ;
	             "Maximum accumulated discount cap, percentage"})

	dbSelectArea("SX6")
	SX6->(dbSetOrder(1))

	For nxI := 1 To Len(axPar)

		If SX6->(dbSeek(PadR("", Len(SX6->X6_FIL)) + PadR(axPar[nxI][1], Len(SX6->X6_VAR))))
			Loop
		EndIf

		RecLock("SX6", .T.)
		PutCpo("SX6", "X6_FIL"    , "")
		PutCpo("SX6", "X6_VAR"    , axPar[nxI][1])
		PutCpo("SX6", "X6_TIPO"   , axPar[nxI][2])
		PutCpo("SX6", "X6_DESCRIC", axPar[nxI][4])
		PutCpo("SX6", "X6_DSCSPA" , axPar[nxI][4])
		PutCpo("SX6", "X6_DSCENG" , axPar[nxI][5])
		PutCpo("SX6", "X6_CONTEUD", axPar[nxI][3])
		PutCpo("SX6", "X6_CONTSPA", axPar[nxI][3])
		PutCpo("SX6", "X6_CONTENG", axPar[nxI][3])
		PutCpo("SX6", "X6_PROPRI" , "U")
		SX6->(MsUnlock())

		nxCria++

	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// Loguear - Deja constancia de todo lo que las rutinas hacen, en un archivo.
//
// POR QUE ARCHIVO Y NO ConOut
//
// El ConOut va a la consola del servidor: hay que estar mirandola en el momento,
// se mezcla con todo lo que escriben los demas procesos y se pierde cuando se
// reinicia el appserver. Estas rutinas se corren una vez, en exclusiva, y lo que
// dejan escrito es lo unico que despues permite reconstruir que paso: el valor
// anterior de cada X3_F3, cada traduccion de codigo, cada campo salteado.
//
// Con archivo eso queda disponible para mirarlo despues, con calma, y para
// adjuntarlo al registro de la instalacion.
//
// Abre y cierra en cada linea a proposito. Es mas lento que dejar el handle
// abierto, pero si la rutina cae a mitad -que es justo cuando el log importa-
// lo escrito hasta ese momento ya esta en disco.
//-----------------------------------------------------------------------------
Static Function Loguear(cxTexto)

	Local cxArq  := ArqLog()
	Local cxLin  := ""
	Local nxHdl  := 0

	cxLin := DToC(Date()) + " " + Time() + "  " + cxTexto + Chr(13) + Chr(10)

	If File(cxArq)
		nxHdl := FOpen(cxArq, FO_READWRITE)
		If nxHdl >= 0
			FSeek(nxHdl, 0, FS_END)
		EndIf
	Else
		nxHdl := FCreate(cxArq)
	EndIf

	If nxHdl < 0
		// Si no se puede escribir el log, el proceso NO se detiene: perder la
		// constancia es malo, pero abortar una migracion a medias es peor.
		Return
	EndIf

	FWrite(nxHdl, cxLin)
	FClose(nxHdl)

Return

//-----------------------------------------------------------------------------
// ArqLog - Donde se escribe el log.
//-----------------------------------------------------------------------------
Static Function ArqLog()
Return "\system\PRFL_LOG.txt"

//-----------------------------------------------------------------------------
// AbreLog - Marca el arranque de una rutina, para separar una corrida de otra
//           cuando se mira el archivo semanas despues.
//-----------------------------------------------------------------------------
Static Function AbreLog(cxRutina)

	Loguear(Replicate("=", 70))
	Loguear(cxRutina + "   empresa " + IIf(Type("cEmpAnt") == "C", cEmpAnt, "?") + ;
	        "   sucursal " + IIf(Type("cFilAnt") == "C", cFilAnt, "?") + ;
	        "   usuario " + RetCodUsr())

Return

//-----------------------------------------------------------------------------
// BuscPlant - Devuelve el primer campo plantilla que exista en el diccionario.
//             Recibe una lista separada por "|".
//-----------------------------------------------------------------------------
Static Function BuscPlant(cxLista)

	Local axOpc := StrTokArr(cxLista, "|")
	Local cxRet := ""
	Local cxCpo := ""
	Local nxI   := 0
	Local nxOrd := SX3->(IndexOrd())

	SX3->(dbSetOrder(2))

	For nxI := 1 To Len(axOpc)
		cxCpo := PadR(AllTrim(axOpc[nxI]), 10)
		If SX3->(dbSeek(cxCpo))
			cxRet := cxCpo
			Exit
		EndIf
	Next nxI

	SX3->(dbSetOrder(nxOrd))

Return cxRet

//-----------------------------------------------------------------------------
// ProxOrdem - Siguiente X3_ORDEM libre de una tabla, para que el campo nuevo
//             quede AL FINAL y no se meta entre los campos estandar.
//
// El maximo se busca comparando como TEXTO y el siguiente sale de Soma1, no de
// Val() + 1. El motivo: X3_ORDEM tiene dos caracteres y tablas como la SC6
// pasan largamente los 99 campos, asi que su orden mas alto no es numerico.
// Calculandolo como numero, el resultado no entraba en dos posiciones y el
// campo terminaba con un orden bajo, o sea al PRINCIPIO de la grilla, delante
// de C6_PRODUTO. Soma1 es la funcion estandar para incrementar un codigo
// alfanumerico y respeta el tamano del campo.
//-----------------------------------------------------------------------------
Static Function ProxOrdem(cxAlias)

	Local cxMax := ""
	Local cxRet := ""

	// POR QUE TamCpo Y NO TamSX3 DIRECTO
	//
	// TamSX3 resuelve el tamano buscando en el SX3 la FILA QUE DESCRIBE ese
	// campo. Y el diccionario no se describe a si mismo: no hay ninguna fila
	// con X3_CAMPO = 'X3_ORDEM'. La columna existe -en este ambiente es
	// VARCHAR(2), verificado el 11/09/2026- pero su descriptor no, asi que
	// TamSX3("X3_ORDEM") no devuelve nada util y el [1] de siempre podia
	// reventar antes de llegar a ningun control.
	//
	// TamCpo protege con ValType y cae al default. El 2 no es un numero
	// elegido de memoria: es el largo real de la columna.
	Local nxTam := TamCpo("X3_ORDEM", 2)
	Local nxOrd := SX3->(IndexOrd())
	Local nxRec := SX3->(Recno())

	If nxTam <= 0
		nxTam := 2
	EndIf

	SX3->(dbSetOrder(1))   // X3_ARQUIVO + X3_ORDEM

	If SX3->(dbSeek(PadR(cxAlias, Len(SX3->X3_ARQUIVO))))
		While !SX3->(Eof()) .And. AllTrim(SX3->X3_ARQUIVO) == AllTrim(cxAlias)
			If SX3->X3_ORDEM > cxMax
				cxMax := SX3->X3_ORDEM
			EndIf
			SX3->(dbSkip())
		EndDo
	EndIf

	SX3->(dbSetOrder(nxOrd))
	SX3->(dbGoTo(nxRec))

	If Empty(AllTrim(cxMax))
		Return StrZero(1, nxTam)
	EndIf

	cxRet := Soma1(PadR(cxMax, nxTam))

	// RED DE SEGURIDAD. Soma1 respeta el tamano del campo, asi que si la tabla
	// ya agoto el espacio de X3_ORDEM el resultado da la vuelta y sale MENOR
	// que el maximo. Con ese valor el campo nuevo no quedaria al final sino
	// DELANTE de campos estandar, que es exactamente la falla que Soma1 vino a
	// resolver, reaparecida por otro camino.
	//
	// Aca no se adivina: se corta y se avisa, porque la salida es una decision
	// -liberar ordenes, o ampliar X3_ORDEM en el diccionario- y no algo que la
	// rutina pueda tomar sola.
	If cxRet <= cxMax
		Aviso("Diccionario", ;
		      "La tabla " + AllTrim(cxAlias) + " agoto el espacio de X3_ORDEM." + Chr(13) + Chr(10) + ;
		      "Ultimo orden en uso: [" + AllTrim(cxMax) + "]  de " + ;
		      cValToChar(nxTam) + " posiciones." + Chr(13) + Chr(10) + Chr(13) + Chr(10) + ;
		      "No se crea el campo: con un orden mas bajo quedaria DELANTE de" + Chr(13) + Chr(10) + ;
		      "los campos estandar, no al final.", {"Ok"}, 3)
		Return ""
	EndIf

Return cxRet

//-----------------------------------------------------------------------------
// AbreDic - Abre un alias del diccionario si no esta abierto.
//
// Con el diccionario en base de datos, los SX* no estan disponibles como
// workarea en cualquier contexto. OpenSxs los abre por nombre; es el mismo
// criterio que usa el estandar en GPEM036A.prw:7952:
//
//     OpenSxs(,,,,cEmp,"SX2","SX2",,.F.)
//     lOk := If(Select("SX2") == 0, .F., .T.)
//
// Si no se puede abrir, es que el ambiente no esta en exclusiva o la empresa
// no es la correcta: se avisa y se corta, en vez de fallar adentro.
//-----------------------------------------------------------------------------
Static Function AbreDic(cxAlias)

	Local lxRet := .T.
	Local cxEmp := IIf(Type("cEmpAnt") == "C", cEmpAnt, "")

	// OpenSxs usa cEmpAnt POR DENTRO para armar la clave del LockByName. Si la
	// rutina se lanza sin sesion iniciada, esa variable no existe y el error
	// sale desde las entranas del framework, con un stack que no dice nada:
	//
	//   variable does not exist CEMPANT on PREPAREKEY(APLIB050.PRW)
	//   ... LOCKBYNAME > CREATEDICONDB > OPENTABLE > MPDICOPEN > OPENSXS
	//
	// Se corta antes, con un mensaje que dice lo que realmente falta.
	If Empty(cxEmp)
		Aviso("Diccionario", ;
		      "No hay empresa activa: la rutina se esta ejecutando sin sesion." + Chr(13) + Chr(10) + ;
		      "Entrar al sistema normalmente, elegir empresa y sucursal, y correrla" + Chr(13) + Chr(10) + ;
		      "desde el menu. No sirve lanzarla como funcion suelta.", {"Ok"}, 3)
		Return .F.
	EndIf

	If Select(cxAlias) == 0
		OpenSxs(,,,,cxEmp, cxAlias, cxAlias,, .F.)
		lxRet := (Select(cxAlias) > 0)
	EndIf

	If !lxRet
		Aviso("Diccionario", "No se pudo abrir el alias " + cxAlias + Chr(13) + Chr(10) + ;
		      "Ejecutar con el ambiente EN EXCLUSIVA y con la empresa correcta.", {"Ok"}, 3)
	EndIf

Return lxRet

//-----------------------------------------------------------------------------
// PutCpo - Graba el campo solo si existe en el diccionario del ambiente, y
//          ADAPTANDO el valor al TIPO del campo.
//
// Por que la conversion: los diccionarios mezclan tipos y no son iguales en
// todas las versiones. Pasar "" a un campo NUMERICO aborta el thread con
// "expected numeric expression in FieldPut". Paso el 04/08/2026 con X7_ORDEM,
// que es numerico. Convertir aca protege a las tablas SX2/SX3/SIX/SX6 de una
// vez, en lugar de ir corrigiendo campo por campo.
//-----------------------------------------------------------------------------
Static Function PutCpo(cxAlias, cxCampo, xxValor)

	Local nxPos  := (cxAlias)->(FieldPos(cxCampo))
	Local cxTipo := ""

	If nxPos <= 0
		Return
	EndIf

	cxTipo := ValType( (cxAlias)->(FieldGet(nxPos)) )

	If cxTipo == "N" .And. ValType(xxValor) != "N"
		xxValor := Val( cValToChar(xxValor) )
	ElseIf cxTipo == "C" .And. ValType(xxValor) != "C"
		xxValor := cValToChar(xxValor)
	ElseIf cxTipo == "D" .And. ValType(xxValor) != "D"
		xxValor := CToD("")
	ElseIf cxTipo == "L" .And. ValType(xxValor) != "L"
		xxValor := ( Upper(AllTrim(cValToChar(xxValor))) $ "S|T|.T.|1" )
	EndIf

	(cxAlias)->(FieldPut(nxPos, xxValor))

Return

//-----------------------------------------------------------------------------
// PutOpc - Igual que PutCpo, pero el valor "=" significa NO TOCAR: deja lo que
//          el campo ya trae heredado de la plantilla.
//-----------------------------------------------------------------------------
Static Function PutOpc(cxAlias, cxCampo, xxValor)

	If ValType(xxValor) == "C" .And. AllTrim(xxValor) == "="
		Return
	EndIf

	PutCpo(cxAlias, cxCampo, xxValor)

Return

//-----------------------------------------------------------------------------
// TamCpo - Tamanho de un campo del diccionario con valor por omision
//-----------------------------------------------------------------------------
Static Function TamCpo(cxCampo, nxDef)

	Local axTam := TamSX3(cxCampo)
	Local nxRet := nxDef

	If ValType(axTam) == "A" .And. Len(axTam) > 0 .And. ValType(axTam[1]) == "N" .And. axTam[1] > 0
		nxRet := axTam[1]
	EndIf

Return nxRet
