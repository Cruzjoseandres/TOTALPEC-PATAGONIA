#Include 'Protheus.ch'
#Include 'Parmtype.ch'
#Include 'FileIO.ch'
#Include 'TopConn.ch'

/*
=============================================================================
=== Programa = INSCANT  = Autor = ERICK ETCHEVERRY = Fecha = 09/10/2026  ===
=============================================================================
=== Desc.    = Crea el diccionario del desarrollo COMPRA ANTICIPADA      ===
===          =                                                           ===
===          = TABLA NUEVA (SX2 / SX3 / SIX)                             ===
===          =   ZY1 - movimientos y saldo de compra anticipada           ===
===          =         libro de movimientos: CF, FP, VF y CI              ===
===          = (MIT044 - TOTALPEC):                                      ===
===          =                                                           ===
===          = CAMPOS EN TABLAS ESTANDAR                                 ===
===          =   DBA  DBA_XTPDES  tipo despacho  N=Normal P=Previsto R=Real ===
===          =        DBA_XDESPV  despacho previsto de origen            ===
===          =                                                           ===
===          = PARAMETROS                                                ===
===          =   MV_XTESRE   TES del despacho real en U_DESPREAL         ===
===          =   MV_XCANTIC  S/N  enciende y apaga todo el circuito      ===
===          =   MV_XALMCA   almacen del circuito, previsto y real       ===
===          =                                                           ===
===          = Usa C5_XTPED = 2 (Venta con Entrega Futura). CboxTPED     ===
===          = deja el combo en 1=Normal;2=Venta con Entrega Futura      ===
===          = (hasta el 04/11/2026 el circuito era el 3). El retiro del ===
===          = circuito anterior esta en CPAN_RETIRO.md.                 ===
===          =                                                           ===
===          = Los campos se crean COPIANDO un campo plantilla del propio ==
===          = diccionario, para heredar picture, X3_USADO y X3_RESERV    ==
===          = validos del ambiente. Un campo armado desde cero con esos  ==
===          = dos en blanco NO SE MUESTRA en pantalla: es la falla mas   ==
===          = comun al crear campos por programa. Mismo criterio que     ==
===          = INSPRFL.prw de Precio y Flete.                             ==
===          =                                                           ===
=== Uso      = 1) U_INSCANT()  -> crea el diccionario                    ===
===          = 2) Salir y volver a entrar al sistema (recarga el dicc.)  ===
===          = 3) U_CRIATCA()  -> altera la tabla fisica DBA             ===
===          = 4) U_CRIALCA()  -> crea el almacen de MV_XALMCA, opcional ===
===          =                                                           ===
=== Requiere = Ambiente EN EXCLUSIVA y nadie operando el sistema.        ===
=============================================================================
*/

//-----------------------------------------------------------------------------
// U_INSCANT - Crea el diccionario de Compra Anticipada.
//-----------------------------------------------------------------------------
User Function INSCANT()

	Local axArea  := GetArea()
	Local cxEnter := Chr(13) + Chr(10)
	Local nxCpos  := 0
	Local nxTabs  := 0
	Local nxZY1   := 0
	Local nxIdx   := 0
	Local nxPar   := 0
	Local nxGat   := 0
	Local nxCbx   := 0

	If !MsgYesNo("Se va a crear el diccionario de Compra Anticipada: la tabla ZY1" + cxEnter + ;
	             "con sus campos e indices," + ;
	             "los campos DBA_XTPDES y DBA_XDESPV en la cabecera del" + cxEnter + ;
	             "despacho de importacion, y los parametros MV_XTESRE," + cxEnter + ;
	             "MV_XCANTIC y MV_XALMCA." + cxEnter + ;
	             "Tambien REEMPLAZA el disparador de C5_ULOCAL hacia" + cxEnter + ;
	             "C5_XTPED, que hoy tiene el almacen CA00 escrito a mano:" + cxEnter + ;
	             "pasa a leer MV_XALMCA. Lo anterior queda en el log." + cxEnter + cxEnter + ;
	             "Y deja el combo de C5_XTPED en 1=Normal y" + cxEnter + ;
	             "2=Venta con Entrega Futura." + cxEnter + cxEnter + ;
	             "El ambiente tiene que estar en EXCLUSIVA." + cxEnter + cxEnter + ;
	             "Confirma?", "Diccionario Compra Anticipada")
		RestArea(axArea)
		Return
	EndIf

	// Con el diccionario en base (StartSysInDB=1) los SX* NO vienen abiertos
	// como workarea. Se abren explicitamente antes de tocarlos.
	If !AbreDic("SX2") .Or. !AbreDic("SX3") .Or. !AbreDic("SIX") .Or. !AbreDic("SX6")
		RestArea(axArea)
		Return
	EndIf

	AbreLog("U_INSCANT")

	nxTabs := CriaSX2()
	nxCpos := CriaSX3()
	nxZY1  := CriaZY1()
	nxIdx  := CriaSIX()
	nxPar  := CriaSX6()
	nxGat  := CriaSX7()
	nxCbx  := CboxTPED()

	Aviso("Diccionario Compra Anticipada", ;
	      "Proceso finalizado." + cxEnter + ;
	      "Tabla ZY1         : " + cValToChar(nxTabs) + cxEnter + ;
	      "Campos DBA        : " + cValToChar(nxCpos) + cxEnter + ;
	      "Campos ZY1        : " + cValToChar(nxZY1)  + cxEnter + ;
	      "Indices ZY1       : " + cValToChar(nxIdx)  + cxEnter + ;
	      "Parametros creados: " + cValToChar(nxPar)  + cxEnter + ;
	      "Disparador SX7    : " + IIf(nxGat < 0, "NO SE PUDO", cValToChar(nxGat)) + cxEnter + ;
	      "Combo C5_XTPED    : " + IIf(nxCbx < 0, "NO SE ENCONTRO", IIf(nxCbx == 0, "ya estaba", "actualizado")) + cxEnter + cxEnter + ;
	      "Lo que ya existia no se toco, SALVO el disparador y el combo" + cxEnter + ;
	      "de C5_XTPED, que se reemplazan a proposito. Lo anterior quedo" + cxEnter + ;
	      "en el log." + cxEnter + cxEnter + ;
	      "1) Salga y vuelva a entrar al sistema para recargar el diccionario." + cxEnter + ;
	      "2) Ejecute U_CRIATCA() para alterar la tabla fisica DBA.", ;
	      {"Ok"}, 3)

	// El disparador es lo unico que puede fallar sin que falle el resto. Si no
	// se pudo tocar la SX7, todo lo demas quedo creado igual y el circuito
	// funciona: lo unico que no va a pasar es que el tipo de venta se marque
	// solo al elegir el almacen. Se explica como hacerlo a mano.
	If nxGat < 0
		Aviso("Diccionario Compra Anticipada", ;
		      "Todo lo demas se creo bien. Lo unico que falto es el disparador" + cxEnter + ;
		      "que marca el tipo de venta segun el almacen, porque no se pudo" + cxEnter + ;
		      "abrir la SX7 en este ambiente." + cxEnter + cxEnter + ;
		      "El circuito funciona igual: lo unico que no va a pasar solo es" + cxEnter + ;
		      "que el pedido se marque como Compra Anticipada al elegir el" + cxEnter + ;
		      "almacen. Hasta crearlo, hay que elegir el tipo de venta a mano." + cxEnter + cxEnter + ;
		      "Para crearlo desde el Configurador, en Gatillos de C5_ULOCAL" + cxEnter + ;
		      "hacia C5_XTPED, una sola entrada:" + cxEnter + cxEnter + ;
		      '  Regla  U_CATPED()     Condicion: vacia' + cxEnter + cxEnter + ;
		      "Y BORRAR los gatillos de C5_ULOCAL hacia C5_XTPED que ya existan" + cxEnter + ;
		      "con el almacen escrito a mano: si quedan, pisan al nuevo.", {"Ok"}, 2)
	EndIf

	RestArea(axArea)

Return

//-----------------------------------------------------------------------------
// U_CRIATCA - Altera la tabla fisica DBA para incorporarle las columnas nuevas.
//
// Usa la API X31, el mismo criterio de los updates de TOTVS: X31UpdTable()
// crea la tabla y tambien altera su estructura si ya existe.
//
// Requiere el ambiente en exclusividad y el diccionario YA RECARGADO: si se
// corre sin salir y volver a entrar despues de U_INSCANT(), la API no ve los
// campos nuevos y no altera nada.
//-----------------------------------------------------------------------------
User Function CRIATCA()

	Local axArea  := GetArea()
	Local axTabs  := {"DBA", "ZY1"}
	Local cxEnter := Chr(13) + Chr(10)
	Local cxErro  := ""
	Local nxI     := 0

	If !AbreDic("SX2") .Or. !AbreDic("SX3") .Or. !AbreDic("SIX")
		RestArea(axArea)
		Return
	EndIf

	If !MsgYesNo("Se va a CREAR la tabla fisica ZY1 y a ALTERAR la tabla DBA" + cxEnter + ;
	             "para agregarle las columnas DBA_XTPDES y DBA_XDESPV." + cxEnter + cxEnter + ;
	             "NADIE puede estar operando el sistema." + cxEnter + cxEnter + ;
	             "Confirma?", "Tabla fisica Compra Anticipada")
		RestArea(axArea)
		Return
	EndIf

	AbreLog("U_CRIATCA")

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
			Loguear("X31 ERROR en " + axTabs[nxI] + ": " + __GetX31Trace())
		Else
			Loguear("X31 ok en " + axTabs[nxI])
		EndIf

	Next nxI

	//-- X31UpdTable puede devolver OK y NO haber creado nada. Paso el 19/10/2026
	//-- con la ZY1: el log decia "X31 ok en ZY1" y la tabla fisica no existia
	//-- -el bloque 9 del .sql dio TABLA_FISICA = 0-. X31 lee el diccionario y
	//-- ALTERA lo que ya existe, pero materializar una tabla nueva no siempre
	//-- entra en lo que hace.
	//--
	//-- Lo que si la crea es el PRIMER ACCESO. Asi se crearon las seis tablas de
	//-- Precios y Flete: al abrir su AxCadastro por primera vez -ver AXPRFL.prw-.
	//-- ChkFile hace exactamente eso pero sin pantalla ni opcion de menu, que es
	//-- lo que corresponde en un instalador.
	For nxI := 1 To Len(axTabs)

		If Select(axTabs[nxI]) > 0
			dbSelectArea(axTabs[nxI])
			dbCloseArea()
		EndIf

		If ChkFile(axTabs[nxI], .F.)
			Loguear("acceso ok en " + axTabs[nxI] + ": la tabla existe y abre")
			If Select(axTabs[nxI]) > 0
				dbSelectArea(axTabs[nxI])
				dbCloseArea()
			EndIf
		Else
			cxErro += axTabs[nxI] + ": no se pudo abrir ni crear la tabla fisica" + cxEnter
			Loguear("acceso FALLO en " + axTabs[nxI])
		EndIf

	Next nxI

	If !Empty(cxErro)
		Aviso("Tabla fisica", "Hubo errores:" + cxEnter + cxErro, {"Ok"}, 3)
	Else
		Aviso("Tabla fisica", ;
		      "Tablas creadas y alteradas sin errores." + cxEnter + cxEnter + ;
		      "Verifique en el Configurador que exista la tabla ZY1 y que las" + cxEnter + ;
		      "columnas DBA_XTPDES y DBA_XDESPV aparezcan en la DBA.", {"Ok"}, 3)
	EndIf

	RestArea(axArea)

Return

//-----------------------------------------------------------------------------
// CriaSX3 - Los dos campos de la DBA.
//
// DBA_XTPDES tiene TRES valores. Normal es el despacho de importacion de
// siempre, el que no tiene nada que ver con este circuito. Previsto y Real son
// los del circuito, y Real significa "este es el real de un previsto", no "este
// es un despacho de verdad": por eso hace falta el tercer valor. En la etapa 2
// la fila de cierre de ZY1 se escribe al generar los documentos de un despacho
// Real, y si Real quisiera decir tambien "despacho normal" no habria forma de
// distinguirlos.
//
// Inicializador 'N': un despacho nuevo nace Normal y no hay que tocar nada para
// seguir operando como siempre. El campo vacio TAMBIEN vale Normal -asi lo leen
// los fuentes-, de modo que los despachos que ya existen no cambian.
//
// X3_WHEN: el tipo se puede cambiar mientras el despacho no haya generado
// ningun documento, y despues queda fijo. Dar vuelta el tipo de un despacho ya
// generado dejaria inconsistente el comparativo entre previsto y real. DBA_OK
// vacio o '1' es "ningun documento generado" (MATA143.PRW:143).
//
// DBA_XDESPV toma el TAMANO REAL de DBA_HAWB del ambiente, no un 20 fijo:
// guarda un numero de despacho y tiene que entrar sin truncarse.
//-----------------------------------------------------------------------------
Static Function CriaSX3()

	Local nxCria := 0
	Local nxTamH := TamCpo("DBA_HAWB", 20)

	//          tabla  campo         tipo tam     dec titulo       titulo ing
	nxCria += CriaCpoX("DBA", "DBA_XTPDES", "C", 1    , 0, "Tp.Despach", "Disp.type", ;
	                   "Tipo de despacho", "Dispatch type", ;
	                   ""                        , ;   // X3_VALID
	                   "N=Normal;P=Previsto;R=Real", ; // X3_CBOX
	                   ""                        , ;   // X3_PICTURE
	                   "DBA_OK|DBA_REGIMP|DBA_HAWB", ; // plantillas
	                   "A"                       , ;   // X3_VISUAL
	                   ""                        , ;   // X3_F3
	                   "'N'"                     , ;   // X3_RELACAO
	                   'Inclui .Or. Empty(DBA->DBA_OK) .Or. DBA->DBA_OK == "1"', ; // X3_WHEN
	                   "S")                            // X3_BROWSE

	nxCria += CriaCpoX("DBA", "DBA_XDESPV", "C", nxTamH, 0, "Desp.Prev.", "Fcst.disp.", ;
	                   "Despacho previsto", "Forecast dispatch", ;
	                   ""                        , ;
	                   ""                        , ;
	                   ""                        , ;
	                   "DBA_HAWB|DBA_NUMREF"     , ;
	                   "V"                       , ;   // solo visualizacion: lo llena U_DESPREAL
	                   ""                        , ;
	                   ""                        , ;
	                   ""                        , ;
	                   "S")

Return nxCria
//-----------------------------------------------------------------------------
// AbreSX7 - Abre la SX7, probando las vias que existen, sin morir en el intento.
//
// La SX7 no se abre como las demas tablas del diccionario y por eso tiene su
// propia funcion en vez de pasar por AbreDic.
//
// En una sesion normal la SX2, la SX3, la SIX y la SX6 YA vienen abiertas, asi
// que AbreDic no llega nunca a usar OpenSxs con ellas. La SX7 es la primera que
// de verdad ejercita ese camino, y OpenSxs no siempre la abre: el estandar
// mismo nunca la abre asi, la toma con dbSelectArea a secas
// -atfa290.prw:773, RUPMAT.PRW:299-, lo que indica que normalmente ya esta
// disponible. Cuando no lo esta, hay que probar.
//
// CADA INTENTO VA PROTEGIDO, y eso es lo importante. Abrir la SX7 es lo unico
// opcional de todo el instalador: si no se puede, el resto se crea igual y el
// gatillo se carga despues a mano. Un intento que MATA la ejecucion convierte
// algo opcional en algo que rompe todo, que es justo lo contrario.
//
// POR QUE NO SE USA MPSysSqlName (19/10/2026)
// Era la tercera via y hubo que sacarla. En este build devuelve
//    Help NOFUNCW - Funcion: FWSTRUSX7 Called By MPDICSTRUCT
// o sea que por dentro pide una funcion que el Protheus de este ambiente no
// tiene, y el cartel que levanta termina la ejecucion. FindFunction no sirve
// para preverlo: MPSysSqlName SI existe, la que falta es una que usa adentro.
//
// Paso antes, el 19/10/2026: el instalador cortaba con "No se pudo abrir el
// alias SX7" y el mensaje mandaba a revisar la exclusividad del ambiente, que
// no tenia nada que ver.
//-----------------------------------------------------------------------------
Static Function AbreSX7()

	Local bxErro := Nil
	Local cxEmp  := IIf(Type("cEmpAnt") == "C", cEmpAnt, "")
	Local nxVia  := 0

	If Select("SX7") > 0
		Return .T.
	EndIf

	bxErro := ErrorBlock({|oxErr| Break(oxErr)})

	For nxVia := 1 To 2

		Begin Sequence

			If nxVia == 1
				//-- la via del diccionario, la misma que usan las demas tablas
				OpenSxs(,,,,cxEmp, "SX7", "SX7",, .F.)
			Else
				//-- la via del estandar: en la mayoria de los ambientes la SX7
				//-- ya esta disponible y alcanza con seleccionarla
				dbSelectArea("SX7")
			EndIf

		Recover

			Loguear("SX7 via " + cValToChar(nxVia) + ": el intento fallo")

		End Sequence

		If Select("SX7") > 0
			Loguear("SX7 abierta por la via " + cValToChar(nxVia))
			Exit
		EndIf

	Next nxVia

	ErrorBlock(bxErro)

	If Select("SX7") == 0
		Loguear("SX7 NO se pudo abrir: el gatillo queda para cargar a mano")
	EndIf

Return ( Select("SX7") > 0 )

//-----------------------------------------------------------------------------
// CriaSX7 - El disparador que marca el tipo de venta segun el almacen.
//
// Llena C5_XTPED cuando se carga C5_ULOCAL en la cabecera del pedido:
//    el almacen del circuito -> '3' Compra Anticipada
//    cualquier otro          -> '1' Normal
//
// ESTA FUNCION SI SOBREESCRIBE LO QUE ENCUENTRA, y es la unica de este
// instalador que lo hace. Hay que entender por que.
//
// El circuito ANTERIOR de compra anticipada dejo disparadores de C5_ULOCAL
// hacia C5_XTPED con el almacen "CA00" ESCRITO A MANO en la condicion. Mientras
// sigan asi, el almacen del circuito nuevo nunca va a marcar el tipo solo, y
// peor: la regla que pone '1' para todo lo que no sea CA00 le va a BORRAR el
// '3' al pedido cada vez que alguien toque el almacen de la cabecera. No se
// puede agregar un disparador nuevo al lado y dejar los viejos: se pisarian.
//
// Para poder volver atras, lo que habia se escribe COMPLETO en el log antes de
// reemplazarlo: secuencia, condicion y regla. Con eso se reconstruye a mano
// desde el Configurador si hiciera falta.
//
// La regla lee MV_XALMCA y no un codigo fijo: asi el dia que cambien el
// almacen del circuito alcanza con tocar el parametro. Y si el parametro esta
// VACIO, todo cae en '1': el circuito queda apagado y ningun pedido se marca
// como compra anticipada por accidente.
//
// UN SOLO DISPARADOR QUE LLAMA A U_CATPED (22/10/2026). La primera version
// escribia dos disparadores con la logica en la CONDICION, de unos 100
// caracteres. X7_CONDIC es mucho mas angosto: la condicion se guardaba
// cortada y el pedido fallaba al tocar el almacen con "invalid macro source".
// Ahora la logica vive en U_CATPED (CAVLDPV.prw), el disparador no lleva
// condicion y la regla es la llamada. Y antes de grabar se compara el largo de
// cada texto contra el ancho real del campo: si no entra, no se graba.
//
// SE RECORRE LA TABLA ENTERA, sin dbSetOrder ni MsSeek. Es a proposito: segun
// por que via se haya abierto la SX7 puede no tener sus indices disponibles, y
// un seek fallaria. La SX7 de un ambiente tiene a lo sumo unos miles de filas y
// esto corre una sola vez, asi que recorrerla entera no cuesta nada y funciona
// de las dos formas.
//
// Devuelve -1 si no pudo abrir la SX7, para que el instalador lo informe sin
// abortar el resto: el disparador se puede crear despues a mano.
//-----------------------------------------------------------------------------
Static Function CriaSX7()

	Local axGat  := {}
	Local cxCpo  := "C5_ULOCAL"
	Local cxDom  := "C5_XTPED"
	Local cxPar  := 'AllTrim(GetNewPar("MV_XALMCA",""))'
	Local cxSeq  := ""
	Local nxHizo := 0
	Local nxI    := 0
	Local nxTam  := 0

	//-- condicion    regla
	AAdd(axGat, {"", "U_CATPED()"})

	If !AbreSX7()
		Return -1
	EndIf

	//-- El ancho se lee de la SX7 YA ABIERTA y no con TamSX3: X7_CAMPO es una
	//-- columna de la tabla del diccionario, y el SX3 describe los campos de las
	//-- tablas de NEGOCIO, no los de las tablas del diccionario mismo. TamSX3
	//-- devolvia un array vacio y el [1] reventaba con array out of bounds.
	nxTam := TamSX7("X7_CAMPO", 10)

	//-- Que la condicion y la regla entren en sus campos. Un texto cortado no
	//-- da error al grabar: revienta despues, en el pedido.
	For nxI := 1 To Len(axGat)
		If Len(axGat[nxI][1]) > TamSX7("X7_CONDIC", 40) .Or. Len(axGat[nxI][2]) > TamSX7("X7_REGRA", 100)
			Loguear("SX7 NO SE TOCO: la condicion o la regla no entran en el campo -> " + ;
			        axGat[nxI][1] + " / " + axGat[nxI][2])
			Return -1
		EndIf
	Next nxI

	//-- Primero se anota y se borra TODO disparador de C5_ULOCAL que apunte a
	//-- C5_XTPED. Se borra y no se edita porque no sabemos cuantos hay ni con
	//-- que forma: dejar uno a medio corregir seria peor que no tocar nada.
	SX7->(dbGoTop())

	While !SX7->(Eof())

		If AllTrim(SX7->X7_CAMPO) == cxCpo .And. AllTrim(SX7->X7_CDOMIN) == cxDom
			Loguear("SX7 RETIRADO -> sec " + AllTrim(SX7->X7_SEQUENC) + ;
			        " | condic: " + AllTrim(SX7->X7_CONDIC) + ;
			        " | regla: "  + AllTrim(SX7->X7_REGRA))
			RecLock("SX7", .F.)
			SX7->(dbDelete())
			SX7->(MsUnlock())
		EndIf

		SX7->(dbSkip())

	EndDo

	//-- Y ahora se escriben los dos que corresponden.
	For nxI := 1 To Len(axGat)

		cxSeq := ProxSeq7(cxCpo)

		RecLock("SX7", .T.)
		PutCpo("SX7", "X7_CAMPO"  , PadR(cxCpo, nxTam))
		PutCpo("SX7", "X7_SEQUENC", cxSeq)
		PutCpo("SX7", "X7_CDOMIN" , cxDom)
		PutCpo("SX7", "X7_CONDIC" , axGat[nxI][1])
		PutCpo("SX7", "X7_REGRA"  , axGat[nxI][2])
		PutCpo("SX7", "X7_TIPO"   , "P")
		PutCpo("SX7", "X7_SEEK"   , "N")
		PutCpo("SX7", "X7_PROPRI" , "U")
		PutCpo("SX7", "X7_CHAVE"  , "")
		PutCpo("SX7", "X7_ALIAS"  , "")
		PutCpo("SX7", "X7_ORDEM"  , 0)
		SX7->(MsUnlock())

		Loguear("SX7 CREADO -> sec " + cxSeq + " | " + cxCpo + " -> " + cxDom + ;
		        " | regla: " + axGat[nxI][2])

		nxHizo++

	Next nxI

Return nxHizo

//-----------------------------------------------------------------------------
// ProxSeq7 - Devuelve la proxima secuencia libre de disparador para un campo.
//
// Recorre la tabla entera por el mismo motivo que CriaSX7: no se puede depender
// de que los indices esten disponibles.
//
// Se usa Soma1 y no Val()+1 por el mismo motivo que ProxOrdem con X3_ORDEM:
// X7_SEQUENC es CARACTER y una secuencia no tiene por que ser numerica.
//-----------------------------------------------------------------------------
Static Function ProxSeq7(cxCampo)

	Local axArea := SX7->(GetArea())
	Local cxUlt  := ""
	Local nxTamS := TamSX7("X7_SEQUENC", 3)

	SX7->(dbGoTop())

	While !SX7->(Eof())
		If AllTrim(SX7->X7_CAMPO) == cxCampo .And. SX7->X7_SEQUENC > cxUlt
			cxUlt := SX7->X7_SEQUENC
		EndIf
		SX7->(dbSkip())
	EndDo

	RestArea(axArea)

	If Empty(cxUlt)
		Return PadL("1", nxTamS, "0")
	EndIf

Return Soma1(PadR(cxUlt, nxTamS))

//-----------------------------------------------------------------------------
// TamSX7 - Ancho de una columna de la SX7, leido de la tabla ya abierta.
//
// NO se puede usar TamSX3 para esto. El SX3 describe los campos de las tablas
// de NEGOCIO -SA1, SC5, DBA, ZY1-, no las columnas de las tablas del propio
// diccionario. TamSX3("X7_CAMPO") devuelve un array VACIO y el [1] revienta con
// "array out of bounds [1] of [0]".
//
// Por eso CRIAZBQ.prw, el otro instalador que crea gatillos, lo tiene escrito a
// mano como PadR(..., 10). Aca se lee del propio registro para no depender de
// un numero fijo, con el valor de CRIAZBQ como respaldo.
//
// Requiere la SX7 ABIERTA: llamarla despues de AbreSX7().
//
// Paso el 19/10/2026.
//-----------------------------------------------------------------------------
Static Function TamSX7(cxCampo, nxDef)

	Local nxPos := 0
	Local nxRet := nxDef

	If Select("SX7") == 0
		Return nxDef
	EndIf

	nxPos := SX7->(FieldPos(cxCampo))

	If nxPos > 0
		nxRet := Len(SX7->(FieldGet(nxPos)))
	EndIf

	If nxRet <= 0
		nxRet := nxDef
	EndIf

Return nxRet

//-----------------------------------------------------------------------------
// CriaSX6 - Los parametros.
//
// MV_XTESRE es el unico que hoy lee un fuente: U_DESPREAL lo usa como valor por
// omision de la TES del despacho real. Vacio significa "conservar la TES que
// traia el previsto", asi que el desarrollo funciona aunque el parametro no
// exista -GetNewPar devuelve el default-.
//
// Los otros dos son del circuito de venta: MV_XCANTIC lo leen SD1100I y
// CAVLDPV, y MV_XALMCA lo leen MT143LK2 y CAVLDPV.
//
// MV_XCANLOG es el interruptor del rastreo de SD1100I. Queda en N. Se prende
// solo para diagnosticar y se vuelve a apagar: no hace falta recompilar nada,
// alcanza con salir y volver a entrar al sistema para que lo relea.
// MV_XCANTIC se crea en N a proposito: cuando el circuito este construido, se
// enciende recien cuando las TES y el almacen esten cargados.
//-----------------------------------------------------------------------------
Static Function CriaSX6()

	Local axPar  := {}
	Local nxCria := 0
	Local nxI    := 0

	//           variable      tipo contenido  descripcion espanol / ingles
	AAdd(axPar, {"MV_XTESRE" , "C", "", ;
	             "TES del despacho real generado desde el previsto. Vacio conserva la del previsto", ;
	             "TES for the real dispatch generated from the forecast one"})

	AAdd(axPar, {"MV_XCANTIC", "C", "N", ;
	             "Habilita el circuito de compra anticipada (S/N)", ;
	             "Enables the advance purchase circuit (S/N)"})

	AAdd(axPar, {"MV_XALMCA" , "C", "", ;
	             "Almacen del circuito de compra anticipada. El mismo para el previsto y el real", ;
	             "Warehouse of the advance purchase circuit"})

	AAdd(axPar, {"MV_XSERCF" , "C", "CF", ;
	             "Serie de la invoice FOB en el despacho previsto", ;
	             "Series for the FOB invoice on the forecast dispatch"})

	AAdd(axPar, {"MV_XSERFP" , "C", "FP", ;
	             "Serie de las invoices de gastos en el despacho previsto", ;
	             "Series for the expense invoices on the forecast dispatch"})

	AAdd(axPar, {"MV_XTESCA" , "C", "025", ;
	             "TES de la invoice FOB en el despacho previsto. No debe mover stock ni financiero", ;
	             "TES for the FOB invoice on the forecast dispatch"})

	AAdd(axPar, {"MV_XTESGA" , "C", "026", ;
	             "TES de las invoices de gastos en el despacho previsto. No debe mover stock ni financiero", ;
	             "TES for the expense invoices on the forecast dispatch"})

	//-- Rastreo de SD1100I. Se crea en N y se deja en N: solo se prende para
	//-- diagnosticar por que un documento no escribe su fila en ZY1. Encendido
	//-- escribe una linea por cada item de cada documento de entrada del
	//-- sistema en \system\CANT_TRACE.txt, asi que no se olvida prendido.
	AAdd(axPar, {"MV_XCANLOG", "C", "N", ;
	             "Rastreo del circuito de compra anticipada en \system\CANT_TRACE.txt (S/N). Solo para diagnostico", ;
	             "Trace of the advance purchase circuit (S/N). Diagnostics only"})

	dbSelectArea("SX6")
	SX6->(dbSetOrder(1))

	For nxI := 1 To Len(axPar)

		If SX6->(dbSeek(PadR("", Len(SX6->X6_FIL)) + PadR(axPar[nxI][1], Len(SX6->X6_VAR))))
			Loguear("SX6 " + axPar[nxI][1] + " ya existia, no se toco")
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

		Loguear("SX6 " + axPar[nxI][1] + " creado")
		nxCria++

	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// CriaCpoX - Crea un campo copiando una plantilla del propio diccionario.
//
// La plantilla aporta X3_USADO y X3_RESERV validos del ambiente. Un campo
// armado desde cero con esos dos en blanco NO SE MUESTRA en pantalla.
//
// La plantilla se elige de una lista separada por "|" y gana la primera que
// exista, para que el fuente no dependa de que un campo puntual este en el
// diccionario de este cliente.
//-----------------------------------------------------------------------------
Static Function CriaCpoX(cxAlias, cxCampo, cxTipo, nxTam, nxDec, cxTitulo, cxTitEng, ;
                         cxDesc, cxDesEng, cxValid, cxCbox, cxPict, cxPlant, cxVisual, ;
                         cxF3, cxRelac, cxWhen, cxBrowse)

	Local axTempl := {}
	Local cxTempl := ""
	Local cxOrdem := ""
	Local nxJ     := 0

	Default cxPict   := ""
	Default cxVisual := "A"   // A = alterable   V = solo visualizar
	Default cxF3     := ""
	Default cxRelac  := ""
	Default cxWhen   := ""
	Default cxBrowse := ""

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If SX3->(dbSeek(PadR(cxCampo, 10)))
		Loguear("SX3 " + cxCampo + " ya existia, no se toco")
		Return 0
	EndIf

	cxTempl := BuscPlant(cxPlant)

	If Empty(cxTempl)
		Aviso("Diccionario " + cxAlias, "No se encontro plantilla para " + cxCampo + ".", {"Ok"}, 3)
		Loguear("SX3 " + cxCampo + " SIN PLANTILLA, no se creo")
		Return 0
	EndIf

	cxOrdem := ProxOrdem(cxAlias)

	// ProxOrdem devuelve vacio cuando la tabla no tiene lugar para un orden
	// mas alto. Crear el campo igual lo pondria al principio de la grilla.
	If Empty(cxOrdem)
		Loguear("SX3 " + cxCampo + " SIN ORDEN LIBRE, no se creo")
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
	// campo NO VACIO: grabar "N" los deja pidiendo dato en pantalla.
	PutCpo("SX3", "X3_OBRIGAT", "")
	PutCpo("SX3", "X3_BROWSE" , IIf(Empty(cxBrowse), IIf(cxVisual == "V", "N", "S"), cxBrowse))
	PutCpo("SX3", "X3_VALID"  , cxValid)
	PutCpo("SX3", "X3_WHEN"   , cxWhen)
	PutCpo("SX3", "X3_F3"     , cxF3)
	PutCpo("SX3", "X3_CBOX"   , cxCbox)
	PutCpo("SX3", "X3_CBOXSPA", cxCbox)
	PutCpo("SX3", "X3_CBOXENG", cxCbox)
	PutCpo("SX3", "X3_RELACAO", cxRelac)
	PutCpo("SX3", "X3_PICTVAR", "")
	PutCpo("SX3", "X3_VISUAL" , cxVisual)
	PutCpo("SX3", "X3_CONTEXT", "R")
	PutCpo("SX3", "X3_PROPRI" , "U")
	PutCpo("SX3", "X3_NIVEL"  , 1)
	// X3_RESERV NO se toca: se hereda de la plantilla. Vaciarlo deja el campo
	// marcado como incompleto en el Configurador -sale en rojo-.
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

	SX3->(MsUnlock())

	Loguear("SX3 " + cxCampo + " creado en " + cxAlias + " orden " + cxOrdem + ;
	        " plantilla " + AllTrim(cxTempl))

Return 1

//-----------------------------------------------------------------------------
// BuscPlant - Primera plantilla de la lista que exista en el diccionario.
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
// Val() + 1: X3_ORDEM tiene dos caracteres y una tabla con mas de 99 campos
// tiene un orden mas alto que no es numerico.
//-----------------------------------------------------------------------------
Static Function ProxOrdem(cxAlias)

	Local cxMax := ""
	Local cxRet := ""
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

	// Si la tabla agoto el espacio de X3_ORDEM, Soma1 da la vuelta y devuelve un
	// valor MENOR que el maximo: con ese orden el campo quedaria DELANTE de los
	// campos estandar. Se corta y se avisa.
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
// Con el diccionario en base de datos los SX* no estan disponibles como
// workarea en cualquier contexto. OpenSxs los abre por nombre.
//-----------------------------------------------------------------------------
Static Function AbreDic(cxAlias)

	Local lxRet := .T.
	Local cxEmp := IIf(Type("cEmpAnt") == "C", cEmpAnt, "")

	// OpenSxs usa cEmpAnt por dentro para armar la clave del LockByName. Sin
	// sesion iniciada el error sale desde adentro del framework, con un stack
	// que no dice nada. Se corta antes.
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
// Pasar "" a un campo NUMERICO aborta el thread con "expected numeric
// expression in FieldPut". Convertir aca protege a SX3 y SX6 de una vez.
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
// TamCpo - Tamano de un campo del diccionario con valor por omision.
//
// TamSX3 resuelve el tamano buscando en el SX3 la fila que describe el campo, y
// el diccionario no se describe a si mismo: para X3_ORDEM no hay descriptor y
// el [1] de siempre puede reventar. TamCpo protege con ValType y cae al default.
//-----------------------------------------------------------------------------
Static Function TamCpo(cxCampo, nxDef)

	Local axTam := TamSX3(cxCampo)
	Local nxRet := nxDef

	If ValType(axTam) == "A" .And. Len(axTam) > 0 .And. ValType(axTam[1]) == "N" .And. axTam[1] > 0
		nxRet := axTam[1]
	EndIf

Return nxRet

//-----------------------------------------------------------------------------
// Loguear - Deja constancia en archivo de todo lo que la rutina hace.
//
// Abre y cierra en cada linea a proposito: si la rutina cae a mitad -que es
// justo cuando el log importa- lo escrito hasta ese momento ya esta en disco.
//-----------------------------------------------------------------------------
Static Function Loguear(cxTexto)

	Local cxArq := ArqLog()
	Local cxLin := ""
	Local nxHdl := 0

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
		// Si no se puede escribir el log el proceso NO se detiene.
		Return
	EndIf

	FWrite(nxHdl, cxLin)
	FClose(nxHdl)

Return

//-----------------------------------------------------------------------------
// ArqLog - Donde se escribe el log.
//-----------------------------------------------------------------------------
Static Function ArqLog()
Return "\system\CANT_LOG.txt"

//-----------------------------------------------------------------------------
// AbreLog - Marca el arranque de una rutina para separar una corrida de otra.
//-----------------------------------------------------------------------------
Static Function AbreLog(cxRutina)

	Loguear(Replicate("=", 70))
	Loguear(cxRutina + "   empresa " + IIf(Type("cEmpAnt") == "C", cEmpAnt, "?") + ;
	        "   sucursal " + IIf(Type("cFilAnt") == "C", cFilAnt, "?") + ;
	        "   usuario " + RetCodUsr())

Return

//-----------------------------------------------------------------------------
// U_CRIALCA - Crea el almacen del circuito, el del parametro MV_XALMCA.
//
// Es una comodidad para la instalacion y para el piloto: el almacen tambien se
// puede crear a mano por el mantenimiento estandar de almacenes. Si ya existe
// no se toca, asi que se puede correr dos veces sin romper nada.
//
// La descripcion se graba fija. Si el cliente la quiere distinta, se cambia por
// el mantenimiento estandar: este programa no pretende reemplazarlo, y por eso
// tampoco completa los campos propios que cada ambiente le haya agregado a la
// NNR. El aviso del final lo recuerda.
//
// NO se crean registros de saldo (SB2). El estandar los crea solo, con
// CriaSB2(), en el primer movimiento del producto en ese almacen: al generar el
// documento de entrada del despacho real, por ejemplo. Crearlos por adelantado
// solo dejaria filas en cero. Y para el despacho PREVISTO no tiene que haber
// SB2, porque justamente no mueve stock.
//-----------------------------------------------------------------------------
User Function CRIALCA()

	Local axArea  := GetArea()
	Local cxEnter := Chr(13) + Chr(10)
	Local cxAlm   := AllTrim(GetNewPar("MV_XALMCA", ""))
	Local cxDesc  := "COMPRA ANTICIPADA"

	If Empty(cxAlm)
		Aviso("Compra anticipada", ;
		      "El parametro MV_XALMCA esta vacio." + cxEnter + cxEnter + ;
		      "Cargue primero el codigo del almacen y vuelva a ejecutar.", {"Ok"}, 1)
		RestArea(axArea)
		Return
	EndIf

	If Select("NNR") == 0 .And. !ChkFile("NNR", .F.)
		Aviso("Compra anticipada", "No se pudo abrir la tabla de almacenes.", {"Ok"}, 1)
		RestArea(axArea)
		Return
	EndIf

	NNR->(dbSetOrder(1)) //-- NNR_FILIAL + NNR_CODIGO

	If NNR->(MsSeek(xFilial("NNR") + PadR(cxAlm, TamSX3("NNR_CODIGO")[1])))
		Aviso("Compra anticipada", ;
		      "El almacen " + cxAlm + " ya existe: " + AllTrim(NNR->NNR_DESCRI) + cxEnter + cxEnter + ;
		      "No se modifico nada.", {"Ok"}, 2)
		RestArea(axArea)
		Return
	EndIf

	If !MsgYesNo("Se va a crear el almacen " + cxAlm + " con la descripcion " + cxDesc + "." + ;
	             cxEnter + cxEnter + "Confirma?", "Almacen de compra anticipada")
		RestArea(axArea)
		Return
	EndIf

	AbreLog("U_CRIALCA")

	RecLock("NNR", .T.)
	PutCpo("NNR", "NNR_FILIAL", xFilial("NNR"))
	PutCpo("NNR", "NNR_CODIGO", PadR(cxAlm, TamSX3("NNR_CODIGO")[1]))
	PutCpo("NNR", "NNR_DESCRI", cxDesc)
	NNR->(MsUnlock())

	Loguear("NNR " + cxAlm + " creado con descripcion " + cxDesc)

	Aviso("Compra anticipada", ;
	      "Almacen " + cxAlm + " creado." + cxEnter + cxEnter + ;
	      "Revise en el mantenimiento de almacenes si el ambiente le pide completar " + ;
	      "algun dato mas en ese registro.", {"Ok"}, 3)

	RestArea(axArea)

Return

//-----------------------------------------------------------------------------
// CriaSX2 - Registra la tabla ZY1 en el diccionario de tablas.
//
// X2_MODO y los dos flags de comparticion van en "E" -exclusivo- en los tres
// segmentos: el saldo de compra anticipada es de una sucursal, igual que el
// stock y que la purchase order de la que sale. Compartirlo haria que una
// sucursal viera y consumiera el saldo de otra.
//
// X2_TTS en "S": todo lo que escribe en ZY1 corre dentro de la transaccion del
// documento o del pedido que lo origina. Si esa transaccion se cae, la fila se
// va con ella, que es la unica forma de que la tabla no quede descuadrada.
//-----------------------------------------------------------------------------
Static Function CriaSX2()

	Local nxCria := 0

	dbSelectArea("SX2")
	SX2->(dbSetOrder(1))

	If SX2->(dbSeek("ZY1"))
		Loguear("SX2 ZY1 ya existia, no se toco")
		Return 0
	EndIf

	RecLock("SX2", .T.)
	PutCpo("SX2", "X2_CHAVE"  , "ZY1")
	PutCpo("SX2", "X2_PATH"   , "")
	PutCpo("SX2", "X2_ARQUIVO", "ZY1010")
	PutCpo("SX2", "X2_NOME"   , "Compra Anticipada - Movimientos")
	PutCpo("SX2", "X2_NOMESPA", "Compra Anticipada - Movimientos")
	PutCpo("SX2", "X2_NOMEENG", "Advance Purchase - Movements")
	PutCpo("SX2", "X2_MODO"   , "E")
	PutCpo("SX2", "X2_MODOEMP", "E")
	PutCpo("SX2", "X2_MODOUN" , "E")
	PutCpo("SX2", "X2_TTS"    , "S")
	PutCpo("SX2", "X2_PYME"   , "S")
	PutCpo("SX2", "X2_UNICO"  , "ZY1_FILIAL+ZY1_PROD+ZY1_TIPO+ZY1_DOC+ZY1_SERIE+ZY1_ITEMDO")
	SX2->(MsUnlock())

	Loguear("SX2 ZY1 creada")
	nxCria++

Return nxCria

//-----------------------------------------------------------------------------
// CriaZY1 - Los campos de la tabla ZY1.
//
// TODOS en SOLO VISUALIZACION. ZY1 es un libro de movimientos que escriben los
// procesos, no un maestro que alguien mantenga a mano. Un campo editable aca
// seria un agujero: alguien podria corregir el saldo sin tocar el documento que
// lo origino, que es exactamente lo que la tabla tiene que impedir.
//
// Los tamanos salen de los campos de origen del ambiente -TamCpo- y no de
// numeros fijos: lo que entra en ZY1 son copias de SD1, SC6 y DBA, y si el
// tamano no coincide el dato se trunca y la fila deja de poder rastrearse.
//
// El saldo NO es un campo. Se calcula sumando ZY1_QUANT por producto. Guardarlo
// obligaria a mantenerlo sincronizado, que es justo el problema que se evita.
//
// axCpos: 1-campo  2-tipo  3-tamano  4-decimal  5-titulo  6-tit.ingles
//         7-descripcion  8-descr.ingles  9-combo  10-plantillas
//-----------------------------------------------------------------------------
Static Function CriaZY1()

	Local axCpos := {}
	Local nxCria := 0
	Local nxI    := 0

	AAdd(axCpos, {"ZY1_FILIAL", "C", TamCpo("D1_FILIAL" , 4), 0, "Filial"    , "Branch"    , ;
	              "Filial", "Branch", "", "D1_FILIAL|A1_FILIAL"})

	AAdd(axCpos, {"ZY1_PROD"  , "C", TamCpo("B1_COD"    ,15), 0, "Producto"  , "Product"   , ;
	              "Producto", "Product", "", "D1_COD|B1_COD"})

	AAdd(axCpos, {"ZY1_TIPO"  , "C", 2 , 0, "Tipo Mov." , "Mov. type" , ;
	              "Tipo de movimiento", "Movement type", ;
	              "CF=Compra prevista;FP=Gasto previsto;VF=Venta comprometida;CI=Cierre", ;
	              "D1_LOJA|A1_LOJA"})

	AAdd(axCpos, {"ZY1_DATA"  , "D", 8 , 0, "Fecha Mov.", "Mov. date" , ;
	              "Fecha del movimiento", "Movement date", "", "D1_EMISSAO|F1_EMISSAO"})

	AAdd(axCpos, {"ZY1_QUANT" , "N", 12, 4, "Cantidad"  , "Quantity"  , ;
	              "Cantidad. Suma en CF, resta en VF y CI, cero en FP", "Movement quantity", ;
	              "", "D1_QUANT"})

	AAdd(axCpos, {"ZY1_VALOR" , "N", 16, 2, "Valor"     , "Amount"    , ;
	              "Valor en la moneda del documento", "Amount in document currency", ;
	              "", "D1_TOTAL"})

	AAdd(axCpos, {"ZY1_MOEDA" , "N", 2 , 0, "Moneda"    , "Currency"  , ;
	              "Moneda del documento", "Document currency", "", "F1_MOEDA"})

	AAdd(axCpos, {"ZY1_TXMOED", "N", 12, 6, "Tasa Mon." , "Exch. rate", ;
	              "Cotizacion aplicada", "Exchange rate", "", "F1_TXMOEDA"})

	AAdd(axCpos, {"ZY1_VLMOE1", "N", 16, 2, "Val.Mon.1" , "Amt.curr.1", ;
	              "Valor convertido a la moneda 1", "Amount in currency 1", "", "D1_TOTAL"})

	AAdd(axCpos, {"ZY1_CUSTUN", "N", 16, 6, "Cto.Unit." , "Unit cost" , ;
	              "Costo previsto unitario al momento del movimiento", "Forecast unit cost", ;
	              "", "D1_CUSTO|D1_VUNIT|D1_TOTAL"})

	AAdd(axCpos, {"ZY1_LOCAL" , "C", TamCpo("D1_LOCAL"  , 4), 0, "Almacen"   , "Warehouse" , ;
	              "Almacen del circuito", "Circuit warehouse", "", "D1_LOCAL"})

	AAdd(axCpos, {"ZY1_DOC"   , "C", TamCpo("D1_DOC"    , 9), 0, "Documento" , "Document"  , ;
	              "Documento que origino el movimiento", "Source document", "", "D1_DOC"})

	AAdd(axCpos, {"ZY1_SERIE" , "C", TamCpo("D1_SERIE"  , 3), 0, "Serie"     , "Series"    , ;
	              "Serie del documento", "Document series", "", "D1_SERIE"})

	AAdd(axCpos, {"ZY1_CLIFOR", "C", TamCpo("D1_FORNECE", 6), 0, "Prov/Clie" , "Supp/Cust" , ;
	              "Proveedor o cliente del documento", "Supplier or customer", "", "D1_FORNECE"})

	AAdd(axCpos, {"ZY1_LOJA"  , "C", TamCpo("D1_LOJA"   , 2), 0, "Tienda"    , "Store"     , ;
	              "Tienda del proveedor o del cliente", "Store", "", "D1_LOJA"})

	AAdd(axCpos, {"ZY1_ITEMDO", "C", TamCpo("D1_ITEM"   , 4), 0, "Item Doc." , "Doc. item" , ;
	              "Item del documento", "Document item", "", "D1_ITEM"})

	AAdd(axCpos, {"ZY1_DOCORI", "C", TamCpo("DBA_HAWB"  ,20), 0, "Desp.Orig" , "Src.disp." , ;
	              "Despacho de importacion que origino el saldo", "Source dispatch", ;
	              "", "DBA_HAWB|D1_DOC"})

	AAdd(axCpos, {"ZY1_USER"  , "C", 17, 0, "Usuario"   , "User"      , ;
	              "Usuario que grabo el movimiento", "User", "", "D1_DOC|A1_COD"})

	AAdd(axCpos, {"ZY1_DTGRV" , "D", 8 , 0, "Fch.Grab." , "Rec.date"  , ;
	              "Fecha de grabacion", "Record date", "", "D1_EMISSAO|F1_EMISSAO"})

	For nxI := 1 To Len(axCpos)
		nxCria += CriaCpoX("ZY1", axCpos[nxI][1], axCpos[nxI][2], axCpos[nxI][3], axCpos[nxI][4], ;
		                   axCpos[nxI][5], axCpos[nxI][6], axCpos[nxI][7], axCpos[nxI][8], ;
		                   ""              , ;   // X3_VALID
		                   axCpos[nxI][9]  , ;   // X3_CBOX
		                   ""              , ;   // X3_PICTURE, se hereda de la plantilla
		                   axCpos[nxI][10] , ;   // plantillas
		                   "V"             , ;   // X3_VISUAL: solo visualizacion, siempre
		                   ""              , ;   // X3_F3
		                   ""              , ;   // X3_RELACAO
		                   ""              , ;   // X3_WHEN
		                   "S")                  // X3_BROWSE
	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// CriaSIX - Los indices de ZY1.
//
// Son tres y cada uno responde a una pregunta concreta:
//
//   1  producto + tipo   el saldo disponible de un producto. Es el que corre en
//                        cada linea del pedido de venta, asi que es el que no
//                        puede faltar.
//   2  despacho origen   todos los movimientos de una importacion, para el
//                        comparativo entre previsto y real.
//   3  documento         llegar desde un documento a sus filas. Lo usa la
//                        escritura para no duplicar: antes de insertar borra la
//                        fila de ese documento + item, si existiera.
//-----------------------------------------------------------------------------
Static Function CriaSIX()

	Local axIdx  := {}
	Local nxCria := 0
	Local nxI    := 0

	AAdd(axIdx, {"ZY1", "1", "ZY1_FILIAL+ZY1_PROD+ZY1_TIPO"                  , "Producto + Tipo"})
	AAdd(axIdx, {"ZY1", "2", "ZY1_FILIAL+ZY1_DOCORI"                         , "Despacho de origen"})
	AAdd(axIdx, {"ZY1", "3", "ZY1_FILIAL+ZY1_DOC+ZY1_SERIE+ZY1_ITEMDO"       , "Documento + Serie + Item"})

	dbSelectArea("SIX")
	SIX->(dbSetOrder(1))

	For nxI := 1 To Len(axIdx)

		If SIX->(dbSeek(axIdx[nxI][1] + axIdx[nxI][2]))
			Loguear("SIX " + axIdx[nxI][1] + axIdx[nxI][2] + " ya existia, no se toco")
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

		Loguear("SIX " + axIdx[nxI][1] + axIdx[nxI][2] + " creado: " + axIdx[nxI][3])
		nxCria++

	Next nxI

Return nxCria

//-----------------------------------------------------------------------------
// CboxTPED - Deja el combo de C5_XTPED en 1=Normal;2=Venta con Entrega Futura.
//
// (04/11/2026) El combo tenia tres opciones: 1=Normal, 2=Venta futura y
// 3=Compra Anticipada, la ultima heredada del circuito anterior. El 1 y el 2 se
// trataban igual en todo el sistema -ningun fuente de RESULTAR compara contra el
// 2-, asi que se unifican: el circuito pasa a ser el 2 y se llama "Venta con
// Entrega Futura".
//
// LOS PEDIDOS QUE YA EXISTEN NO SE TOCAN ACA. Antes de cambiar el combo hay que
// pasar los pedidos con 2 a 1 y los de 3 a 2: si no, los 2 viejos quedarian
// dentro del circuito (validaciones al modificarlos, filas VF en RECZY1).
//
// Como el disparador, es de lo poco que el instalador SOBREESCRIBE: lo que habia
// queda en el log. Devuelve 1 si lo cambio, 0 si ya estaba, -1 si no existe el
// campo.
//-----------------------------------------------------------------------------
Static Function CboxTPED()

	Local cxNuevo := "1=Normal;2=Venta con Entrega Futura"

	dbSelectArea("SX3")
	SX3->(dbSetOrder(2))

	If !SX3->(dbSeek(PadR("C5_XTPED", 10)))
		Loguear("SX3 C5_XTPED no existe: no se cambio el combo")
		Return -1
	EndIf

	If AllTrim(SX3->X3_CBOX) == cxNuevo
		Loguear("SX3 C5_XTPED: el combo ya estaba en " + cxNuevo)
		Return 0
	EndIf

	Loguear("SX3 C5_XTPED combo RETIRADO -> " + AllTrim(SX3->X3_CBOX))

	RecLock("SX3", .F.)
	PutCpo("SX3", "X3_CBOX"   , cxNuevo)
	PutCpo("SX3", "X3_CBOXSPA", cxNuevo)
	PutCpo("SX3", "X3_CBOXENG", cxNuevo)
	SX3->(MsUnlock())

	Loguear("SX3 C5_XTPED combo CREADO -> " + cxNuevo)

Return 1
