#INCLUDE "PROTHEUS.CH"

/*
===============================================================================
 Programa : ATUCUSVF
            U_AtuCusVF  - job / menu, durante el mes abierto
            U_AtuCusCie - revalorizacion al cerrar el mes (PE MA330FIM)
 Autor    : Erick Etcheverry                              Fecha : 11/08/2026
 Desc.    : Actualiza el costo (D2_CUSTO1) de los items de factura generados
            por VENTA FUTURA.

            El problema: la factura de venta futura usa una TES que NO mueve
            stock (F4_ESTOQUE <> 'S'), y el estandar solo costea las lineas
            cuya TES si lo mueve. En sigacusa.prx:15106:

               If !(SF4->F4_ESTOQUE == "S")
                   lContinua := .F.      // sale sin escribir D2_CUSTO1
               EndIf

            Por eso la linea queda con D2_CUSTO1 en cero, y ese cero despues
            arrastra en cualquier informe de margen o de costo de ventas.
            El REMITO de esa misma venta futura usa OTRA TES, que si mueve
            stock, y por lo tanto el estandar lo costea normalmente: ese
            documento no es asunto de esta rutina.

            La rutina toma los items de las TES de venta futura del MES
            CORRIENTE y les carga el costo con la MISMA formula que usa el
            estandar al valorizar una salida:

               D2_CUSTO1 = D2_QUANT x B2_CM1

            Se usa B2_CM1 (costo medio actual) y NO B2_CMFIM1 (costo del
            cierre). Es lo que hace el estandar en el momento del movimiento
            -ver sigacusa.prx:

               linea  166   aCM[01]    := B2_CM1
               linea  897   aCusto[nX] := D2_QUANT * aCM[nX]
               linea  898   Replace D2_CUSTO1 With aCusto[01]

            Tomar el costo del cierre valorizaria las lineas del mes abierto
            con el costo del mes anterior, que es justo lo que NO hace el
            estandar con las lineas vecinas de la misma factura.

            No hace falta un caso especial para el primer dia del mes: el
            propio cierre graba B2_CM1 y B2_CMFIM1 con el mismo valor
            (sigacusa.prx:1484 y :2449), asi que recien cerrado coinciden.

            Si B2_CM1 esta en cero, la linea no se toca y se informa.

 Uso      : TOTALPEC - puede correr como JOB o desde el menu.

 Como job (Schedule / appserver.ini):
            U_AtuCusVF("01", "01")
            U_AtuCusVF(cEmpresa, cFilial, cEspecie, nModo, lTodos)

 Parametros de la llamada (todos opcionales):
            cEmpresa  Empresa para RpcSetEnv. Solo si corre sin ambiente.
            cFilial   Filial para RpcSetEnv. La rutina procesa SIEMPRE la
                      filial del ambiente: para varias sucursales se programa
                      un job por filial.
            cEspecie  Especie del documento. Vacio = MV_XESPVFU ("NF").
                      NO existe la opcion "todas": ver la nota de abajo.
            nModo     1 = solo simula (lista y no graba)
                      2 = actualiza (default)
            lTodos    .T. = actualiza tambien las lineas que YA tienen costo.
                      Default .F.: solo se completan las que estan en cero,
                      para no pisar el costo real de una linea ya salida.

 Parametros MV_:
            MV_XTESVFU  TES de venta futura, separadas por "|".
                        Default "530|536".

            MV_XESPVFU  Especie del documento a costear. Default "NF".

            La especie acota el alcance a la FACTURA. Es la misma separacion
            que usa U_UPRDEVFAT() en MA330FIM: 'NF' para la factura,
            distinto de 'NF' para el remito.

            La proteccion de fondo, sin embargo, NO es la especie sino el
            chequeo de F4_ESTOQUE que hace la consulta: solo se costea la
            linea cuya TES no mueve stock. Una linea con TES que SI mueve
            stock ya fue costeada por el estandar con el valor real, y
            pisarla seria arruinar un documento que estaba bien. Si alguien
            agregara por error a MV_XTESVFU una TES que mueve stock, ese
            chequeo lo frena; la especie sola no alcanzaria.

 Preguntas (grupo ATUCUSVF, SOLO en modo interactivo / menu):
            01 Fecha Digit. De      vacio = mes corriente
            02 Fecha Digit. Hasta   vacio = mes corriente
            03 Solo sin costo       1=Si (default)  2=No
            04 Procesamiento        1=Simula (default)  2=Actualiza

            La TES y la especie NO se preguntan: son condiciones de costeo,
            no opciones de la corrida. Salen de MV_XTESVFU y MV_XESPVFU.
            La numeracion DEBE ser contigua: ver CriaPerg.

            El JOB no pasa por las preguntas: Pergunte devolveria las ultimas
            respuestas que dejo guardadas un usuario en su perfil, y el
            proceso automatico terminaria corriendo con un periodo o un modo
            que nadie eligio para el. El job se configura por los parametros
            de la llamada, que quedan a la vista en el agendamiento.

            Dejando todas las preguntas en blanco, la pantalla hace
            exactamente lo mismo que el job.

 Notas    :
  - La grabacion va por RecLock sobre el Recno, no por UPDATE directo a la
    base. Un UPDATE por SQL saltea el control de concurrencia y deja el
    registro fuera de los logs del sistema.
  - Escribir D2_CUSTO1 NO regenera la contabilizacion del documento ni
    recalcula los saldos de la SB2: es una correccion del valor de la linea
    para costeo e informes.
  - B2_CM1 es el costo medio de HOY, no el del dia de la factura: se mueve con
    cada entrada. Cuanto mas cerca de la emision corra el job, mas parecido al
    valor que el estandar hubiera puesto. Conviene agendarlo DIARIO.
  - El cierre de costo medio (MATA330) recalcula el costo de los movimientos
    del periodo con su propio criterio (B2_VFIM1 / B2_QFIM, sigacusa.prx:530)
    y pisa lo que grabo esta rutina. Es lo esperado: el valor del cierre manda.
    Si el recalculo NO alcanza a las lineas de venta futura, la revalorizacion
    de esas lineas al cerrar el mes la hace U_AtuCusCie() colgada de MA330FIM
    -ver la cabecera de esa funcion, mas abajo en este mismo fuente.
===============================================================================
*/

#DEFINE ITM_REC      1
#DEFINE ITM_FILIAL   2
#DEFINE ITM_DOC      3
#DEFINE ITM_SERIE    4
#DEFINE ITM_ITEM     5
#DEFINE ITM_COD      6
#DEFINE ITM_LOCAL    7
#DEFINE ITM_QUANT    8
#DEFINE ITM_CUSATU   9
#DEFINE ITM_CUSUNI   10
#DEFINE ITM_CUSNOV   11
#DEFINE ITM_TES      12
#DEFINE ITM_ESPECIE  13
#DEFINE ITM_DTDIGIT  14
#DEFINE ITM_ORIGEN   15

// Origen del costo unitario
#DEFINE ORI_CM1      1     // B2_CM1    - costo medio actual (job diario)
#DEFINE ORI_FIM      2     // B2_CMFIM1 - costo del cierre recien procesado
#DEFINE ORI_SB9      3     // B9_CM1    - historico de la SB9 (reproceso)

User Function AtuCusVF(cEmpJob, cFilJob, cEspecie, nModo, lTodos)

	Local aItens   := {}
	Local aDesc    := {}
	Local aRet     := {}
	Local aLog     := {}
	Local cArqLog  := ""
	Local cTexto   := ""
	Local cTes     := ""
	Local cPerg    := "ATUCUSVF"
	Local dIni     := CtoD("")
	Local dFim     := CtoD("")
	Local dxHoy    := CtoD("")
	Local nAtu     := 0
	Local nErro    := 0
	Local nTotal   := 0
	Local nI       := 0
	Local lPrepEnv := .F.
	Local lBlind   := .F.

	Default cEmpJob  := "01"
	Default cFilJob  := "01"
	Default cEspecie := ""
	Default nModo    := 2
	Default lTodos   := .F.

	// Los agendadores mandan todo como caracter: se normaliza antes de usar.
	If ValType(nModo) == "C"
		nModo := Val(nModo)
	EndIf
	If ValType(lTodos) == "C"
		lTodos := (Upper(AllTrim(lTodos)) $ "S|T|.T.|SI|YES")
	EndIf
	If nModo != 1 .And. nModo != 2
		nModo := 2
	EndIf

	//---------------------------------------------------------------------
	// Ambiente. Si la rutina entra por el menu ya esta todo abierto; si
	// entra como job hay que prepararlo y despues cerrarlo.
	//
	// El centinela es la SX2 -diccionario de tablas- y NO la SD2. La SX2
	// esta abierta siempre que exista ambiente; la SD2, en cambio, puede
	// no estar entre las tablas del modulo desde el que se entra al menu,
	// y entonces la rutina creia que no habia ambiente y trataba de
	// prepararlo estando ya adentro. Es el mismo chequeo que hace el job
	// estandar ShpInt002.prw:32.
	//
	// Se usa RpcSetEnv y no PrepareEnv: PrepareEnv no existe en este build
	// -no aparece en ningun fuente del padrao- y daba Help NOFUNCW.
	// RpcSetEnv es la que usan los jobs del estandar (mata461.prx:12296,
	// fata600B.prw:48) y es la pareja de RpcClearEnv.
	//---------------------------------------------------------------------
	If Select("SX2") == 0
		RpcSetType(3)
		RpcSetEnv(cEmpJob, cFilJob)
		lPrepEnv := .T.
	EndIf

	// La SD2 se usa por workarea al grabar. Si el modulo no la abrio, se
	// abre aca con el helper estandar.
	If Select("SD2") == 0
		ChkFile("SD2")
	EndIf

	lBlind := (IsBlind() .Or. lPrepEnv)

	//---------------------------------------------------------------------
	// QUE FECHA ES HOY
	//
	// Como JOB se usa Date() -la fecha del SERVIDOR- y no dDataBase.
	// dDataBase es la fecha base del ambiente: la fija quien entra al
	// sistema y puede quedar en el pasado. Un job agendado no la elige
	// nadie, asi que si quedara desfasada el proceso trabajaria sobre el
	// mes equivocado todos los dias, sin que nada avise. Es el mismo
	// criterio del job estandar ShpInt002.prw:40, que arma su periodo con
	// Date() y no con dDataBase.
	//
	// Por pantalla se respeta dDataBase: ahi la fecha base la eligio el
	// usuario a proposito, y ademas puede acotar el periodo con las
	// preguntas.
	//---------------------------------------------------------------------
	dxHoy := IIf(lBlind, Date(), dDataBase)

	//---------------------------------------------------------------------
	// Preguntas: SOLO en modo interactivo.
	//
	// El job NO pasa por aca a proposito. Pergunte levanta las ultimas
	// respuestas guardadas en el perfil del usuario, con lo cual un proceso
	// automatico terminaria corriendo con el periodo o el modo que alguien
	// dejo cargado la ultima vez que abrio la pantalla. El job se configura
	// por los parametros de la llamada, que son explicitos y quedan a la
	// vista en el agendamiento.
	//---------------------------------------------------------------------
	If !lBlind

		CriaPerg(cPerg)

		If !Pergunte(cPerg, .T.)
			Return
		EndIf

		dIni   := MV_PAR01
		dFim   := MV_PAR02
		lTodos := (MV_PAR03 == 2)
		nModo  := MV_PAR04

		// La TES y la especie NO se preguntan: salen de MV_XTESVFU y de
		// MV_XESPVFU. Son condiciones de costeo, no opciones de la corrida:
		// una especie distinta de NF o una TES que mueva stock apuntarian a
		// documentos que el estandar ya costeo bien, y pisarlos los
		// arruinaria. Dejarlas editables en la pantalla era abrir esa puerta
		// sin necesidad.

	EndIf

	//---------------------------------------------------------------------
	// Periodo. Vacio, o llamada por job, es TODO el mes corriente.
	//---------------------------------------------------------------------
	If Empty(dIni) .Or. Empty(dFim)
		dIni := FirstDate(dxHoy)
		dFim := LastDate(dxHoy)
	EndIf

	If dFim < dIni
		cTexto := "La fecha final es anterior a la inicial."
		If lBlind
			ConOut("ATUCUSVF: " + cTexto)
		Else
			Aviso("Costo Venta Futura", cTexto, {"Ok"})
		EndIf
		If lPrepEnv
			RpcClearEnv()
		EndIf
		Return
	EndIf

	If Empty(cTes)
		cTes := AllTrim(SuperGetMV("MV_XTESVFU", .F., "530|536"))
	EndIf

	// La especie NUNCA queda vacia: sin ella entraria tambien el REMITO de
	// la venta futura, que lleva la misma TES pero SI movio stock y ya
	// tiene su costo real. Pisarlo seria romper documentos que estan bien.
	If Empty(cEspecie)
		cEspecie := AllTrim(SuperGetMV("MV_XESPVFU", .F., "NF"))
	EndIf

	AAdd(aLog, "ATUCUSVF - Costo de items de factura por Venta Futura")
	AAdd(aLog, "Fecha del servidor : " + DtoC(Date()) + " " + Time() + "   (Date)")
	AAdd(aLog, "Fecha base ambiente: " + DtoC(dDataBase) + "   (dDataBase)")
	AAdd(aLog, "Fecha de referencia: " + DtoC(dxHoy) + "   -> " + ;
	           IIf(lBlind, "JOB: manda la del servidor", "PANTALLA: manda la fecha base"))
	AAdd(aLog, "Empresa / Filial : " + cEmpAnt + " / " + cFilAnt)
	AAdd(aLog, "Usuario          : " + IIf(Type("cUserName") == "C", AllTrim(cUserName), "JOB"))
	AAdd(aLog, "Periodo          : " + DtoC(dIni) + " a " + DtoC(dFim) + " (D2_DTDIGIT)")
	AAdd(aLog, "TES (MV_XTESVFU) : " + cTes)
	AAdd(aLog, "Especie          : " + cEspecie + "   (solo este tipo de documento)")
	AAdd(aLog, "Origen del costo : B2_CM1 del almacen del item (igual que el estandar);")
	AAdd(aLog, "                   si esta en cero, promedio de la filial (ver columna Origen)")
	AAdd(aLog, "Alcance          : " + IIf(lTodos, "TODAS las lineas", "solo lineas con D2_CUSTO1 = 0"))
	AAdd(aLog, "Modo             : " + IIf(nModo == 1, "SIMULACION (no graba)", "ACTUALIZA"))
	AAdd(aLog, Replicate("-", 140))

	//---------------------------------------------------------------------
	// Muestreo
	//---------------------------------------------------------------------
	aRet   := Busca(dIni, dFim, cTes, cEspecie, lTodos, ORI_CM1, CtoD(""))
	aItens := aRet[1]
	aDesc  := aRet[2]

	If Len(aItens) == 0
		cTexto := "No hay items de venta futura para actualizar en el periodo." + CRLF + ;
		          "Lineas descartadas por falta de costo: " + cValToChar(Len(aDesc))
		AAdd(aLog, cTexto)
		cArqLog := GrvLog(aLog, aDesc)
		If lBlind
			ConOut("ATUCUSVF: " + StrTran(cTexto, CRLF, " "))
		Else
			Aviso("Costo Venta Futura", cTexto + CRLF + CRLF + "Log: " + cArqLog, {"Ok"})
		EndIf
		If lPrepEnv
			RpcClearEnv()
		EndIf
		Return
	EndIf

	For nI := 1 To Len(aItens)
		nTotal += aItens[nI][ITM_CUSNOV]
	Next nI

	//---------------------------------------------------------------------
	// En modo interactivo se muestra primero el muestreo y se pide confirmar.
	// En job va directo.
	//---------------------------------------------------------------------
	If !lBlind
		If !VerPrevio(aItens, aDesc, nTotal, nModo, dIni, dFim)
			AAdd(aLog, "Proceso CANCELADO por el usuario.")
			GrvLog(aLog, aDesc)
			Return
		EndIf
	EndIf

	//---------------------------------------------------------------------
	// Actualizacion
	//---------------------------------------------------------------------
	If nModo == 2
		For nI := 1 To Len(aItens)
			If Grava(aItens[nI])
				nAtu++
			Else
				nErro++
			EndIf
		Next nI
	EndIf

	For nI := 1 To Len(aItens)
		AAdd(aLog, IIf(nModo == 1, "SIMUL", "OK   ") + " | " + ;
		           aItens[nI][ITM_FILIAL] + " | " + ;
		           "Doc " + aItens[nI][ITM_DOC] + "/" + aItens[nI][ITM_SERIE] + ;
		           " It " + aItens[nI][ITM_ITEM] + ;
		           " | Esp " + PadR(aItens[nI][ITM_ESPECIE], 5) + ;
		           " | TES " + aItens[nI][ITM_TES] + ;
		           " | Prod " + PadR(AllTrim(aItens[nI][ITM_COD]), 20) + ;
		           " | Alm " + aItens[nI][ITM_LOCAL] + ;
		           " | Cant " + AllTrim(Transform(aItens[nI][ITM_QUANT] , "@E 999,999,999.9999")) + ;
		           " | CostoUni " + AllTrim(Transform(aItens[nI][ITM_CUSUNI], "@E 999,999,999.9999")) + ;
		           " (" + aItens[nI][ITM_ORIGEN] + ")" + ;
		           " | Antes " + AllTrim(Transform(aItens[nI][ITM_CUSATU], "@E 999,999,999.99")) + ;
		           " | Ahora " + AllTrim(Transform(aItens[nI][ITM_CUSNOV], "@E 999,999,999.99")))
	Next nI

	AAdd(aLog, Replicate("-", 140))
	AAdd(aLog, "Lineas alcanzadas   : " + cValToChar(Len(aItens)))
	AAdd(aLog, "Lineas actualizadas : " + cValToChar(nAtu))
	AAdd(aLog, "Lineas con error    : " + cValToChar(nErro))
	AAdd(aLog, "Descartadas s/costo : " + cValToChar(Len(aDesc)))
	AAdd(aLog, "Costo total cargado : " + AllTrim(Transform(nTotal, "@E 999,999,999.99")))

	cArqLog := GrvLog(aLog, aDesc)

	If lBlind
		ConOut("ATUCUSVF: alcanzadas " + cValToChar(Len(aItens)) + ;
		       " / actualizadas " + cValToChar(nAtu) + ;
		       " / error " + cValToChar(nErro) + ;
		       " / sin costo " + cValToChar(Len(aDesc)) + " - log: " + cArqLog)
	Else
		cTexto := ""
		For nI := 1 To Len(aLog)
			cTexto += aLog[nI] + CRLF
		Next nI
		cTexto += CRLF + "Log completo: " + cArqLog
		VerLog("Costo Venta Futura - Resultado", cTexto)
	EndIf

	If lPrepEnv
		RpcClearEnv()
	EndIf

Return

/*
-------------------------------------------------------------------------------
 U_AtuCusCie - Revalorizacion de las lineas de venta futura AL CERRAR EL MES.

               Es la hermana de U_AtuCusVF. Mismo calculo, tres diferencias:

                  1. El costo sale del CIERRE (B2_CMFIM1, con la SB9 como
                     respaldo) y no del costo medio actual.
                  2. El periodo sale de las preguntas del propio cierre.
                  3. SOBRESCRIBE todas las lineas del periodo, no solo las
                     que estan en cero: es una revalorizacion, no un relleno.

               Pensada para colgar de MA330FIM, que se ejecuta al terminar el
               recalculo de costo medio:

                  user function MA330FIM()
                      ...
                      U_AtuCusCie()
                      ...
                  return

               Ahi no recibe parametros: revaloriza UN SOLO MES, el que se
               acaba de cerrar. La fecha limite sale de a330ParamZX[01] y
               el inicio es el primer dia de ESE MISMO MES. Con fecha
               limite 31/07 el periodo es 01/07 a 31/07. Ver el comentario
               del bloque de fechas, mas abajo.

 Parametros (todos opcionales, para poder correrla a mano):
               dDtIni    Inicio del periodo. Vacio = primer dia del mes de
                         dDtFim.
               dDtFim    Fin del periodo y FECHA DEL CIERRE.
                         Vacio = a330ParamZX[01], con MV_PAR01 de respaldo.
               cEspecie  Especie del documento. Vacio = MV_XESPVFU ("NF").
               nModo     1 = simula   2 = actualiza (default)
               lVisual   .T. = muestra el muestreo en pantalla. Default .F.:
                         corriendo dentro del cierre no debe abrir ventanas.
               nOrigen   2 = B2_CMFIM1 con respaldo en SB9 (default)
                         3 = SB9 primero, para REPROCESAR un mes pasado, donde
                             B2_CMFIM1 ya fue sobrescrito por cierres
                             posteriores y no sirve.

 IMPORTANTE  : esta funcion NO llama a Pergunte. Corriendo dentro de MA330FIM,
               pedir preguntas pisaria las variables MV_PAR del propio cierre.
-------------------------------------------------------------------------------
*/
User Function AtuCusCie(dDtIni, dDtFim, cEspecie, nModo, lVisual, nOrigen)

	Local aItens   := {}
	Local aDesc    := {}
	Local aRet     := {}
	Local aLog     := {}
	Local cArqLog  := ""
	Local cTexto   := ""
	Local cTes     := ""
	Local nAtu     := 0
	Local nErro    := 0
	Local nTotal   := 0
	Local nI       := 0
	Local lBlind   := IsBlind()

	Default cEspecie := ""
	Default nModo    := 2
	Default lVisual  := .F.
	Default nOrigen  := ORI_FIM

	//---------------------------------------------------------------------
	// Periodo. Corriendo dentro de MA330FIM las dos fechas estan a mano.
	//
	// FECHA HASTA (limite del cierre): se toma de a330ParamZX[01] y NO de
	// MV_PAR01. MATA330 declara PRIVATE a330ParamZX en su funcion principal
	// (MATA330.PRX:237) y ahi copia las 21 respuestas del grupo MTA330
	// (MTA330Perg, linea 8814). Por ser PRIVATE de MATA330, el array sigue
	// visible cuando se ejecuta MA330FIM, que corre varios niveles mas abajo
	// -dentro de MA330Process-. Las MV_PARxx, en cambio, las crea Pergunte()
	// dentro de MTA330Perg: no hay garantia de que sigan vivas ahi. De hecho
	// el propio estandar usa a330ParamZX[01] y no mv_par01 en todo el
	// proceso (lineas 800, 813, 876, 910), justamente por eso.
	//
	// MV_PAR01 queda como respaldo por si la rutina se llama desde otro
	// contexto donde las preguntas si esten cargadas.
	//---------------------------------------------------------------------
	If ValType(dDtFim) != "D" .Or. Empty(dDtFim)

		If Type("a330ParamZX") == "A" .And. Len(a330ParamZX) >= 1 .And. ;
		   ValType(a330ParamZX[01]) == "D" .And. !Empty(a330ParamZX[01])

			dDtFim := a330ParamZX[01]
			ConOut("ATUCUSVF/CIE: fecha de cierre tomada de a330ParamZX[01] = " + DtoC(dDtFim))

		ElseIf Type("MV_PAR01") == "D" .And. !Empty(MV_PAR01)

			dDtFim := MV_PAR01
			ConOut("ATUCUSVF/CIE: fecha de cierre tomada de MV_PAR01 = " + DtoC(dDtFim))

		EndIf

	EndIf

	If ValType(dDtFim) != "D" .Or. Empty(dDtFim)
		ConOut("ATUCUSVF/CIE: no se pudo determinar la fecha de cierre " + ;
		       "(ni a330ParamZX[01] ni MV_PAR01 disponibles). " + ;
		       "Llamar U_AtuCusCie(dIni, dFim) indicandola.")
		Return .F.
	EndIf

	//---------------------------------------------------------------------
	// FECHA DESDE: el PRIMER DIA DEL MES de la fecha limite del cierre.
	//
	// O sea que se revaloriza UN SOLO MES: el que se acaba de cerrar. Con
	// fecha limite 31/07 el periodo es 01/07 a 31/07.
	//
	// NO se usa MV_ULMES + 1, que seria "desde el ultimo cierre". Ese
	// parametro lo mueve el cierre de saldos y no MATA330 (que solo escribe
	// MV_DBLQMOV, MATA330.PRX:813). Si en el ambiente la virada no se corre
	// al dia, MV_ULMES puede estar congelado hace meses y el periodo
	// crecerian sin control, revalorizando mucho mas de lo que se cerro.
	// Acotarlo al mes de la fecha limite lo vuelve predecible: lo que se
	// revaloriza es exactamente lo que se cerro.
	//---------------------------------------------------------------------
	If ValType(dDtIni) != "D" .Or. Empty(dDtIni)
		dDtIni := FirstDate(dDtFim)
	EndIf

	If dDtFim < dDtIni
		ConOut("ATUCUSVF/CIE: periodo invalido " + DtoC(dDtIni) + " a " + DtoC(dDtFim))
		Return .F.
	EndIf

	cTes := AllTrim(SuperGetMV("MV_XTESVFU", .F., "530|536"))

	// Ver la nota de la cabecera: la especie es obligatoria, no opcional.
	If Empty(cEspecie)
		cEspecie := AllTrim(SuperGetMV("MV_XESPVFU", .F., "NF"))
	EndIf

	// Igual que en el job: la SD2 se graba por workarea.
	If Select("SD2") == 0
		ChkFile("SD2")
	EndIf

	AAdd(aLog, "ATUCUSVF/CIE - Revalorizacion de venta futura al cierre")
	AAdd(aLog, "Fecha del servidor : " + DtoC(Date()) + " " + Time())
	AAdd(aLog, "Fecha base ambiente: " + DtoC(dDataBase))
	AAdd(aLog, "Empresa / Filial : " + cEmpAnt + " / " + cFilAnt)
	AAdd(aLog, "Usuario          : " + IIf(Type("cUserName") == "C", AllTrim(cUserName), "JOB"))
	AAdd(aLog, "Periodo cerrado  : " + DtoC(dDtIni) + " a " + DtoC(dDtFim) + " (D2_DTDIGIT)")
	AAdd(aLog, "Fecha de cierre  : " + DtoC(dDtFim))
	AAdd(aLog, "TES (MV_XTESVFU) : " + cTes)
	AAdd(aLog, "Especie          : " + cEspecie + "   (solo este tipo de documento)")
	AAdd(aLog, "Origen del costo : " + IIf(nOrigen == ORI_SB9, ;
	                                       "SB9 B9_CM1, con respaldo en B2_CMFIM1 (reproceso)", ;
	                                       "B2_CMFIM1, con respaldo en SB9 B9_CM1"))
	AAdd(aLog, "                   Si el almacen del item queda en cero, promedio de la filial.")
	AAdd(aLog, "Alcance          : TODAS las lineas del periodo (revalorizacion)")
	AAdd(aLog, "Modo             : " + IIf(nModo == 1, "SIMULACION (no graba)", "ACTUALIZA"))
	AAdd(aLog, Replicate("-", 140))

	//---------------------------------------------------------------------
	// Muestreo. lTodos siempre .T.: el cierre revaloriza, no rellena.
	//---------------------------------------------------------------------
	aRet   := Busca(dDtIni, dDtFim, cTes, cEspecie, .T., nOrigen, dDtFim)
	aItens := aRet[1]
	aDesc  := aRet[2]

	If Len(aItens) == 0
		AAdd(aLog, "No hay lineas para revalorizar en el periodo.")
		cArqLog := GrvLog(aLog, aDesc)
		ConOut("ATUCUSVF/CIE: nada para revalorizar - log: " + cArqLog)
		Return .T.
	EndIf

	For nI := 1 To Len(aItens)
		nTotal += aItens[nI][ITM_CUSNOV]
	Next nI

	If lVisual .And. !lBlind
		If !VerPrevio(aItens, aDesc, nTotal, nModo, dDtIni, dDtFim)
			AAdd(aLog, "Proceso CANCELADO por el usuario.")
			GrvLog(aLog, aDesc)
			Return .F.
		EndIf
	EndIf

	//---------------------------------------------------------------------
	// Revalorizacion
	//---------------------------------------------------------------------
	If nModo == 2
		For nI := 1 To Len(aItens)
			If Grava(aItens[nI])
				nAtu++
			Else
				nErro++
			EndIf
		Next nI
	EndIf

	For nI := 1 To Len(aItens)
		AAdd(aLog, IIf(nModo == 1, "SIMUL", "OK   ") + " | " + ;
		           aItens[nI][ITM_FILIAL] + " | " + ;
		           "Doc " + aItens[nI][ITM_DOC] + "/" + aItens[nI][ITM_SERIE] + ;
		           " It " + aItens[nI][ITM_ITEM] + ;
		           " | Esp " + PadR(aItens[nI][ITM_ESPECIE], 5) + ;
		           " | TES " + aItens[nI][ITM_TES] + ;
		           " | Prod " + PadR(AllTrim(aItens[nI][ITM_COD]), 20) + ;
		           " | Alm " + aItens[nI][ITM_LOCAL] + ;
		           " | Cant " + AllTrim(Transform(aItens[nI][ITM_QUANT] , "@E 999,999,999.9999")) + ;
		           " | CostoUni " + AllTrim(Transform(aItens[nI][ITM_CUSUNI], "@E 999,999,999.9999")) + ;
		           " (" + aItens[nI][ITM_ORIGEN] + ")" + ;
		           " | Antes " + AllTrim(Transform(aItens[nI][ITM_CUSATU], "@E 999,999,999.99")) + ;
		           " | Ahora " + AllTrim(Transform(aItens[nI][ITM_CUSNOV], "@E 999,999,999.99")))
	Next nI

	AAdd(aLog, Replicate("-", 140))
	AAdd(aLog, "Lineas alcanzadas   : " + cValToChar(Len(aItens)))
	AAdd(aLog, "Lineas revalorizadas: " + cValToChar(nAtu))
	AAdd(aLog, "Lineas con error    : " + cValToChar(nErro))
	AAdd(aLog, "Descartadas s/costo : " + cValToChar(Len(aDesc)))
	AAdd(aLog, "Costo total cargado : " + AllTrim(Transform(nTotal, "@E 999,999,999.99")))

	cArqLog := GrvLog(aLog, aDesc)

	ConOut("ATUCUSVF/CIE: alcanzadas " + cValToChar(Len(aItens)) + ;
	       " / revalorizadas " + cValToChar(nAtu) + ;
	       " / error " + cValToChar(nErro) + ;
	       " / sin costo " + cValToChar(Len(aDesc)) + " - log: " + cArqLog)

	If lVisual .And. !lBlind
		cTexto := ""
		For nI := 1 To Len(aLog)
			cTexto += aLog[nI] + CRLF
		Next nI
		cTexto += CRLF + "Log completo: " + cArqLog
		VerLog("Revalorizacion al cierre - Resultado", cTexto)
	EndIf

Return (nErro == 0)

/*
-------------------------------------------------------------------------------
 Busca - Muestreo. Trae los items de venta futura del periodo junto con el
         costo medio actual del producto en el almacen (B2_CM1) y calcula el
         costo de cada linea.

 Retorno: { aItens, aDesc }
          aDesc -> { doc, serie, item, producto, almacen, motivo }
-------------------------------------------------------------------------------
*/
Static Function Busca(dIni, dFim, cTes, cEspecie, lTodos, nOrigen, dCierre)

	Local aItens  := {}
	Local aDesc   := {}
	Local cQry    := ""
	Local cAls    := GetNextAlias()
	Local cOrigen := ""
	Local axOtro  := {}
	Local nCusUni := 0
	Local nCusNov := 0
	Local nDecCus := TamSX3("D2_CUSTO1")[2]
	Local lCierre := .F.

	Default nOrigen := ORI_CM1
	Default dCierre := CtoD("")

	// Se calcula DESPUES de los Default: los Local se inicializan antes, y ahi
	// nOrigen todavia puede venir Nil.
	lCierre := (nOrigen != ORI_CM1)

	cQry := " SELECT SD2.R_E_C_N_O_ REC, SD2.D2_FILIAL, SD2.D2_DOC, SD2.D2_SERIE, SD2.D2_ITEM, "
	cQry += "        SD2.D2_COD, SD2.D2_LOCAL, SD2.D2_QUANT, SD2.D2_CUSTO1, SD2.D2_TES, "
	cQry += "        SD2.D2_DTDIGIT, SD2.D2_ESPECIE, "
	cQry += "        SB2.B2_CM1 "
	If lCierre
		cQry += "      , SB2.B2_CMFIM1, SB9.B9_CM1 "
	EndIf
	cQry += "   FROM " + RetSqlName("SD2") + " SD2 "

	// TES del item. Es la salvaguarda principal de toda la rutina.
	cQry += "   JOIN " + RetSqlName("SF4") + " SF4 "
	cQry += "     ON SF4.F4_FILIAL  = '" + xFilial("SF4") + "' "
	cQry += "    AND SF4.F4_CODIGO  = SD2.D2_TES "
	cQry += "    AND SF4.D_E_L_E_T_ = ' ' "

	// La especie sale de la propia SD2 (D2_ESPECIE): no hace falta salir a la
	// SF2 a buscarla. En Totalpec la factura es 'NF' y el remito lleva otra
	// especie, que es la separacion que interesa aca.

	// Saldo del producto en el almacen. La correlacion incluye la FILIAL: sin
	// ella, en base multi sucursal se toma el costo de la primera fila que
	// aparezca, que puede ser de otra sucursal.
	cQry += "   LEFT JOIN " + RetSqlName("SB2") + " SB2 "
	cQry += "     ON SB2.B2_FILIAL  = '" + xFilial("SB2") + "' "
	cQry += "    AND SB2.B2_COD     = SD2.D2_COD "
	cQry += "    AND SB2.B2_LOCAL   = SD2.D2_LOCAL "
	cQry += "    AND SB2.D_E_L_E_T_ = ' ' "

	If lCierre
		// Costo historico del cierre, por producto y almacen a esa fecha.
		// B2_CMFIM1 es un unico campo que el cierre SIGUIENTE sobrescribe;
		// la SB9 conserva el valor de cada cierre. Por eso, para reprocesar
		// un mes pasado, la SB9 es la unica fuente confiable.
		cQry += "   LEFT JOIN " + RetSqlName("SB9") + " SB9 "
		cQry += "     ON SB9.B9_FILIAL  = '" + xFilial("SB9") + "' "
		cQry += "    AND SB9.B9_COD     = SD2.D2_COD "
		cQry += "    AND SB9.B9_LOCAL   = SD2.D2_LOCAL "
		cQry += "    AND SB9.B9_DATA    = '" + DtoS(dCierre) + "' "
		cQry += "    AND SB9.D_E_L_E_T_ = ' ' "
	EndIf

	cQry += "  WHERE SD2.D_E_L_E_T_ = ' ' "
	cQry += "    AND SD2.D2_FILIAL  = '" + xFilial("SD2") + "' "
	cQry += "    AND SD2.D2_TES IN (" + ListaSql(cTes) + ") "

	// Solo salidas normales. La devolucion de venta entra con otro tipo y no
	// debe recibir el costo por esta via.
	cQry += "    AND SD2.D2_TIPO = 'N' "

	//---------------------------------------------------------------------
	// SALVAGUARDA: solo lineas cuya TES NO mueve stock.
	//
	// Es la razon por la que la linea puede estar legitimamente en cero:
	// el estandar no costea lo que no mueve stock (sigacusa.prx:15106).
	// Al reves, una linea con F4_ESTOQUE = 'S' YA fue costeada con el
	// valor real del movimiento, y pisarla seria arruinar un documento
	// que estaba bien -el remito de la propia venta futura es el caso
	// tipico-.
	//
	// Va aca y no en la lista de TES a proposito: si manana alguien suma
	// a MV_XTESVFU una TES que mueve stock, esta condicion lo frena.
	//---------------------------------------------------------------------
	cQry += "    AND SF4.F4_ESTOQUE <> 'S' "

	cQry += "    AND SD2.D2_DTDIGIT BETWEEN '" + DtoS(dIni) + "' AND '" + DtoS(dFim) + "' "

	// Sin especie no se consulta nada: es una condicion de seguridad, no un
	// filtro. Si por algun camino llegara vacia, se fuerza el default en vez
	// de armar una consulta que alcance al remito.
	If Empty(cEspecie)
		cEspecie := AllTrim(SuperGetMV("MV_XESPVFU", .F., "NF"))
	EndIf

	cQry += "    AND SD2.D2_ESPECIE = '" + PadR(cEspecie, TamSX3("D2_ESPECIE")[1]) + "' "

	// Para el job diario el caso a corregir es el costo en cero: actualizar
	// una linea que ya tiene costo pisaria un valor real. La correccion de
	// cierre, en cambio, revaloriza todo el periodo (lTodos).
	If !lTodos
		cQry += "    AND SD2.D2_CUSTO1 = 0 "
	EndIf

	cQry += "  ORDER BY SD2.D2_FILIAL, SD2.D2_DOC, SD2.D2_SERIE, SD2.D2_ITEM "

	DbUseArea(.T., "TOPCONN", TcGenQry(,, ChangeQuery(cQry)), cAls, .F., .T.)

	While (cAls)->(!Eof())

		cOrigen := ""
		nCusUni := 0

		Do Case

		Case nOrigen == ORI_CM1
			// Mismo costo que usa el estandar al valorizar la salida.
			nCusUni := (cAls)->B2_CM1
			cOrigen := "B2_CM1"

		Case nOrigen == ORI_FIM
			// Costo del cierre recien procesado. Cae a la SB9 si el campo no
			// quedo con valor para ese producto.
			If (cAls)->B2_CMFIM1 > 0
				nCusUni := (cAls)->B2_CMFIM1
				cOrigen := "B2_CMFIM1"
			ElseIf (cAls)->B9_CM1 > 0
				nCusUni := (cAls)->B9_CM1
				cOrigen := "B9_CM1"
			EndIf

		Case nOrigen == ORI_SB9
			// Reproceso de un mes pasado: manda el historico de la SB9,
			// porque B2_CMFIM1 ya fue sobrescrito por cierres posteriores.
			If (cAls)->B9_CM1 > 0
				nCusUni := (cAls)->B9_CM1
				cOrigen := "B9_CM1"
			ElseIf (cAls)->B2_CMFIM1 > 0
				nCusUni := (cAls)->B2_CMFIM1
				cOrigen := "B2_CMFIM1"
			EndIf

		EndCase

		//-------------------------------------------------------------
		// RED DE SEGURIDAD: si en EL ALMACEN DEL ITEM no hay costo, se
		// busca el del producto en CUALQUIER almacen de la filial.
		//
		// Pasa con productos que se facturan desde un deposito que nunca
		// recibio entradas -su SB2 existe pero sin valor- mientras el
		// mismo producto si tiene costo en otro deposito. Antes esas
		// lineas quedaban descartadas y en cero.
		//-------------------------------------------------------------
		If nCusUni <= 0
			axOtro := CustoOtro((cAls)->D2_COD, nOrigen)
			If axOtro[1] > 0
				nCusUni := axOtro[1]
				cOrigen := axOtro[2]
			EndIf
		EndIf

		If nCusUni <= 0
			// Producto sin costo, o sin SB2 en ese almacen. No se inventa un
			// valor: se informa para que alguien lo revise.
			AAdd(aDesc, { (cAls)->D2_DOC, (cAls)->D2_SERIE, (cAls)->D2_ITEM, ;
			              (cAls)->D2_COD, (cAls)->D2_LOCAL, ;
			              IIf(lCierre, "Sin costo de cierre a la fecha " + DtoC(dCierre) + ;
			                           " en ningun almacen (B2_CMFIM1 y B9_CM1 en cero)", ;
			                           "Sin costo medio en ningun almacen de la filial (B2_CM1 en cero)") })
			(cAls)->(DbSkip())
			Loop
		EndIf

		nCusNov := Round(nCusUni * (cAls)->D2_QUANT, nDecCus)

		// Nada que hacer: el valor ya es el correcto. Se descarta antes de
		// llegar a la grabacion, para no gastar un RecLock por linea en una
		// revalorizacion de cierre que puede tocar miles de registros.
		If nCusNov == Round((cAls)->D2_CUSTO1, nDecCus)
			(cAls)->(DbSkip())
			Loop
		EndIf

		AAdd(aItens, { (cAls)->REC        , ;
		               (cAls)->D2_FILIAL  , ;
		               (cAls)->D2_DOC     , ;
		               (cAls)->D2_SERIE   , ;
		               (cAls)->D2_ITEM    , ;
		               (cAls)->D2_COD     , ;
		               (cAls)->D2_LOCAL   , ;
		               (cAls)->D2_QUANT   , ;
		               (cAls)->D2_CUSTO1  , ;
		               nCusUni            , ;
		               nCusNov            , ;
		               (cAls)->D2_TES     , ;
		               (cAls)->D2_ESPECIE , ;
		               (cAls)->D2_DTDIGIT , ;
		               cOrigen            })

		(cAls)->(DbSkip())
	EndDo

	(cAls)->(DbCloseArea())

Return { aItens, aDesc }

/*
-------------------------------------------------------------------------------
 CustoOtro - Costo del producto en CUALQUIER almacen de la filial.

             Es la ultima carta antes de descartar la linea: se usa solo
             cuando el almacen propio del item no tiene costo.

             Prioridad:
               1. Promedio ponderado de toda la filial: SUM(valor)/SUM(cant).
                  Es la formula del propio estandar, que despues de tomar
                  B2_CM1 lo refina justamente asi cuando hay cantidad
                  (sigacusa.prx:184 -> aCM[nX] := aVatu[nX] / B2_QATU, y
                  :328 -> aVFim[nX] / B2_QFIM para el cierre).
               2. Si no hay cantidad en ningun almacen, el mayor costo
                  unitario cargado. Sin cantidades no hay promedio posible;
                  se toma el mayor y NO el menor para no subvaluar el costo
                  de ventas.

             Los campos dependen del origen: costo actual (VATU/QATU/CM1) o
             costo de cierre (VFIM/QFIM/CMFIM1).

 Retorno   : { nCusto, cOrigen }. nCusto = 0 si tampoco hay nada.
-------------------------------------------------------------------------------
*/
Static Function CustoOtro(cxProd, nxOrigen)

	Local axRet := { 0, "" }
	Local cxQry := ""
	Local cxAls := GetNextAlias()
	Local cxCmp := ""
	Local cxQtd := ""
	Local cxVal := ""

	If nxOrigen == ORI_CM1
		cxCmp := "B2_CM1"
		cxQtd := "B2_QATU"
		cxVal := "B2_VATU1"
	Else
		cxCmp := "B2_CMFIM1"
		cxQtd := "B2_QFIM"
		cxVal := "B2_VFIM1"
	EndIf

	// COALESCE y no ISNULL: sin filas, el SUM devuelve nulo, y COALESCE
	// es el que entienden tanto SQL Server como Oracle.
	cxQry := " SELECT COALESCE(SUM(" + cxQtd + "),0) QTD, "
	cxQry += "        COALESCE(SUM(" + cxVal + "),0) VAL, "
	cxQry += "        COALESCE(MAX(" + cxCmp + "),0) CMX "
	cxQry += "   FROM " + RetSqlName("SB2")
	cxQry += "  WHERE D_E_L_E_T_ = ' ' "
	cxQry += "    AND B2_FILIAL = '" + xFilial("SB2") + "' "
	cxQry += "    AND B2_COD    = '" + cxProd + "' "

	DbUseArea(.T., "TOPCONN", TcGenQry(,, ChangeQuery(cxQry)), cxAls, .F., .T.)

	If (cxAls)->QTD > 0 .And. (cxAls)->VAL > 0
		axRet := { (cxAls)->VAL / (cxAls)->QTD, "PROM.FILIAL" }
	ElseIf (cxAls)->CMX > 0
		axRet := { (cxAls)->CMX, cxCmp + " OTRO.ALM" }
	EndIf

	(cxAls)->(DbCloseArea())

Return axRet

/*
-------------------------------------------------------------------------------
 Grava - Escribe el costo en la linea. Se posiciona por Recno, que es lo que
         devolvio el muestreo, y graba por RecLock.
-------------------------------------------------------------------------------
*/
Static Function Grava(aItem)

	Local aArea := GetArea()
	Local lRet  := .T.

	SD2->(DbGoTo(aItem[ITM_REC]))

	If SD2->(Recno()) != aItem[ITM_REC] .Or. SD2->(Deleted())
		ConOut("ATUCUSVF - no se pudo posicionar la SD2 en el Recno " + cValToChar(aItem[ITM_REC]))
		RestArea(aArea)
		Return .F.
	EndIf

	// Chequeo de coherencia: el registro tiene que seguir siendo el mismo que
	// se leyo en el muestreo. Entre el muestreo y la grabacion pudo pasar un
	// proceso que reorganizo o facturo el documento.
	If SD2->D2_DOC != aItem[ITM_DOC] .Or. SD2->D2_ITEM != aItem[ITM_ITEM] .Or. ;
	   SD2->D2_COD != aItem[ITM_COD]
		ConOut("ATUCUSVF - el registro " + cValToChar(aItem[ITM_REC]) + " ya no coincide con el muestreo")
		RestArea(aArea)
		Return .F.
	EndIf

	If RecLock("SD2", .F.)
		SD2->D2_CUSTO1 := aItem[ITM_CUSNOV]
		SD2->(MsUnlock())
	Else
		ConOut("ATUCUSVF - registro en uso, no se pudo bloquear: Recno " + cValToChar(aItem[ITM_REC]))
		lRet := .F.
	EndIf

	RestArea(aArea)

Return lRet

/*
-------------------------------------------------------------------------------
 VerPrevio - Muestreo en pantalla antes de grabar. Solo en modo interactivo.
-------------------------------------------------------------------------------
*/
Static Function VerPrevio(aItens, aDesc, nTotal, nModo, dIni, dFim)

	Local cResumo := ""
	Local lOk     := .F.
	Local oDlg
	Local oBrw

	// El periodo va PRIMERO y bien visible: con las preguntas de fecha en
	// blanco el mes sale de la fecha base del ambiente, y conviene verlo
	// antes de grabar y no despues, en el log.
	cResumo := "Periodo: " + DtoC(dIni) + " a " + DtoC(dFim) + ;
	           "   |   Lineas: " + cValToChar(Len(aItens)) + ;
	           "   |   Costo total a cargar: " + AllTrim(Transform(nTotal, "@E 999,999,999.99")) + ;
	           "   |   Sin costo medio: " + cValToChar(Len(aDesc))

	DEFINE MSDIALOG oDlg TITLE "Costo de Venta Futura - Muestreo" FROM 000, 000 TO 480, 1010 PIXEL

	@ 005, 005 SAY cResumo SIZE 490, 008 OF oDlg PIXEL

	@ 016, 005 SAY IIf(nModo == 1, ;
	               "MODO SIMULACION: no se graba nada.", ;
	               "Al confirmar se graba D2_CUSTO1 en cada linea listada.") ;
	           SIZE 490, 008 OF oDlg PIXEL

	@ 028, 005 LISTBOX oBrw FIELDS HEADER ;
	           "Suc.", "Documento", "Serie", "Item", "Esp.", "TES", "Producto", "Alm.", ;
	           "Cantidad", "Costo Unit.", "Origen", "Costo Actual", "Costo Nuevo" ;
	           SIZE 495, 172 OF oDlg PIXEL

	oBrw:SetArray(aItens)

	oBrw:bLine := {|| LinItm(aItens, oBrw:nAt) }

	TButton():New(208, 375, IIf(nModo == 1, "Ver log", "Actualizar"), oDlg, ;
	              {|| lOk := .T., oDlg:End() }, 060, 013, , , .F., .T., .F., , .F., , , .F.)

	TButton():New(208, 440, "Cancelar", oDlg, {|| lOk := .F., oDlg:End() }, ;
	              060, 013, , , .F., .T., .F., , .F., , , .F.)

	ACTIVATE MSDIALOG oDlg CENTERED

Return lOk

/*
-------------------------------------------------------------------------------
 LinItm - Arma la linea que pinta el browse del muestreo.

          Igual que LinPed en DELPEDPEN: se saca del bLine para no dejar una
          linea logica gigante una vez unidas las continuaciones.
-------------------------------------------------------------------------------
*/
Static Function LinItm(aItens, nAt)

	Local aIt  := aItens[nAt]
	Local aRet := {}

	AAdd(aRet, aIt[ITM_FILIAL])
	AAdd(aRet, aIt[ITM_DOC])
	AAdd(aRet, aIt[ITM_SERIE])
	AAdd(aRet, aIt[ITM_ITEM])
	AAdd(aRet, aIt[ITM_ESPECIE])
	AAdd(aRet, aIt[ITM_TES])
	AAdd(aRet, AllTrim(aIt[ITM_COD]))
	AAdd(aRet, aIt[ITM_LOCAL])
	AAdd(aRet, Transform(aIt[ITM_QUANT] , "@E 999,999,999.9999"))
	AAdd(aRet, Transform(aIt[ITM_CUSUNI], "@E 999,999,999.9999"))
	AAdd(aRet, aIt[ITM_ORIGEN])
	AAdd(aRet, Transform(aIt[ITM_CUSATU], "@E 999,999,999.99"))
	AAdd(aRet, Transform(aIt[ITM_CUSNOV], "@E 999,999,999.99"))

Return aRet

/*
-------------------------------------------------------------------------------
 ListaSql - Convierte "530|536" en "'530','536'" para el IN del WHERE.
            Acepta "|", "," y ";" como separador.
-------------------------------------------------------------------------------
*/
Static Function ListaSql(cLista)

	Local aItens := {}
	Local cRet   := ""
	Local cAux   := ""
	Local nI     := 0

	cAux := AllTrim(Upper(cLista))
	cAux := StrTran(StrTran(cAux, ";", "|"), ",", "|")
	cAux := StrTran(cAux, " ", "")

	aItens := StrTokArr(cAux, "|")

	For nI := 1 To Len(aItens)
		If !Empty(aItens[nI])
			cRet += IIf(Empty(cRet), "", ",") + "'" + AllTrim(aItens[nI]) + "'"
		EndIf
	Next nI

	If Empty(cRet)
		cRet := "'530','536'"
	EndIf

Return cRet

/*
-------------------------------------------------------------------------------
 CriaPerg - Grupo de preguntas de la pantalla. Solo se usa cuando la rutina
            entra por el menu; el job se configura por los parametros de la
            llamada.

            Todo lo que se puede dejar vacio cae al comportamiento del job:
            periodo vacio = mes corriente, TES vacia = MV_XTESVFU, especie
            vacia = todas. Asi la pantalla y el agendamiento hacen lo mismo
            mientras nadie toque nada.
-------------------------------------------------------------------------------
*/
Static Function CriaPerg(cPerg)

	//---------------------------------------------------------------------
	// La numeracion tiene que ser CONTIGUA. Pergunte llena las MV_PARxx por
	// POSICION, no por X1_ORDEM: con un hueco -por ejemplo 01,02,05,06- solo
	// carga MV_PAR01 a MV_PAR04, y MV_PAR05/06 quedan con lo que dejo el
	// ultimo grupo que se abrio en la sesion. Comparar eso contra un numero
	// revienta con "type mismatch on compare", que es lo que pasaba cuando
	// PEDFACT -que usa MV_PAR05 como FECHA- se habia ejecutado antes.
	//
	// Si aparece la pregunta 05, el grupo quedo con el layout viejo -el que
	// tenia Especie y TES-. Se borra entero y se rehace contiguo.
	//---------------------------------------------------------------------
	If ExistePerg(cPerg, "05")
		DelPerg(cPerg, "01")
		DelPerg(cPerg, "02")
		DelPerg(cPerg, "03")
		DelPerg(cPerg, "04")
		DelPerg(cPerg, "05")
		DelPerg(cPerg, "06")
	EndIf

	xPutSx1(cPerg, "01", "Dt.Digitacao De ?" , "Fecha Digit. De ?"   , "Entry Date From ?", "mv_ch1", "D", 08, 0, 0, "G", "", "", "", "", "mv_par01")
	xPutSx1(cPerg, "02", "Dt.Digitacao Ate ?", "Fecha Digit. Hasta ?", "Entry Date To ?"  , "mv_ch2", "D", 08, 0, 0, "G", "", "", "", "", "mv_par02")
	xPutSx1(cPerg, "03", "Somente s/custo ?" , "Solo sin costo ?"    , "Zero cost only ?" , "mv_ch3", "N", 01, 0, 1, "C", "", "", "", "", "mv_par03", ;
	        "Sim", "Si", "Yes", "", "Nao", "No", "No")
	xPutSx1(cPerg, "04", "Processamento ?"   , "Procesamiento ?"     , "Processing ?"     , "mv_ch4", "N", 01, 0, 1, "C", "", "", "", "", "mv_par04", ;
	        "Simula", "Simula", "Simulate", "", "Atualiza", "Actualiza", "Update")

Return

/*
-------------------------------------------------------------------------------
 ExistePerg - Existe esa pregunta en el grupo?
-------------------------------------------------------------------------------
*/
Static Function ExistePerg(cPerg, cOrdem)

	Local axArea := GetArea()
	Local lxRet  := .F.

	SX1->(DbSetOrder(1))
	lxRet := SX1->(DbSeek(PadR(cPerg, Len(SX1->X1_GRUPO)) + cOrdem))

	RestArea(axArea)

Return lxRet

/*
-------------------------------------------------------------------------------
 DelPerg - Saca del grupo una pregunta que ya no se usa.
-------------------------------------------------------------------------------
*/
Static Function DelPerg(cPerg, cOrdem)

	Local axArea := GetArea()

	SX1->(DbSetOrder(1))

	If SX1->(DbSeek(PadR(cPerg, Len(SX1->X1_GRUPO)) + cOrdem))
		RecLock("SX1", .F.)
		SX1->(DbDelete())
		SX1->(MsUnLock())
	EndIf

	RestArea(axArea)

Return

/*
-------------------------------------------------------------------------------
 xPutSx1 - Alta del grupo de preguntas (mismo helper que usa DELPEDPEN).
-------------------------------------------------------------------------------
*/
Static Function xPutSx1(cGrupo,cOrdem,cPergunt,cPerSpa,cPerEng,cVar,;
        cTipo ,nTamanho,nDecimal,nPresel,cGSC,cValid,;
        cF3, cGrpSxg,cPyme,;
        cVar01,cDef01,cDefSpa1,cDefEng1,cCnt01,;
        cDef02,cDefSpa2,cDefEng2,;
        cDef03,cDefSpa3,cDefEng3,;
        cDef04,cDefSpa4,cDefEng4,;
        cDef05,cDefSpa5,cDefEng5,;
        aHelpPor,aHelpEng,aHelpSpa,cHelp)

	Local aArea := GetArea()
	Local cKey
	Local lPort := .F.
	Local lSpa  := .F.
	Local lIngl := .F.

	cKey := "P." + AllTrim(cGrupo) + AllTrim(cOrdem) + "."

	cPyme   := IIf(cPyme   == Nil, " ", cPyme  )
	cF3     := IIf(cF3     == Nil, " ", cF3    )
	cGrpSxg := IIf(cGrpSxg == Nil, " ", cGrpSxg)
	cCnt01  := IIf(cCnt01  == Nil, "" , cCnt01 )
	cHelp   := IIf(cHelp   == Nil, "" , cHelp  )

	dbSelectArea("SX1")
	dbSetOrder(1)

	cGrupo := PadR(cGrupo, Len(SX1->X1_GRUPO), " ")

	If !(DbSeek(cGrupo + cOrdem))

		cPergunt := If(! "?" $ cPergunt .And. !Empty(cPergunt), AllTrim(cPergunt) + " ?", cPergunt)
		cPerSpa  := If(! "?" $ cPerSpa  .And. !Empty(cPerSpa) , AllTrim(cPerSpa)  + " ?", cPerSpa )
		cPerEng  := If(! "?" $ cPerEng  .And. !Empty(cPerEng) , AllTrim(cPerEng)  + " ?", cPerEng )

		RecLock("SX1", .T.)

		Replace X1_GRUPO   With cGrupo
		Replace X1_ORDEM   With cOrdem
		Replace X1_PERGUNT With cPergunt
		Replace X1_PERSPA  With cPerSpa
		Replace X1_PERENG  With cPerEng
		Replace X1_VARIAVL With cVar
		Replace X1_TIPO    With cTipo
		Replace X1_TAMANHO With nTamanho
		Replace X1_DECIMAL With nDecimal
		Replace X1_PRESEL  With nPresel
		Replace X1_GSC     With cGSC
		Replace X1_VALID   With cValid

		Replace X1_VAR01   With cVar01

		Replace X1_F3      With cF3
		Replace X1_GRPSXG  With cGrpSxg

		If FieldPos("X1_PYME") > 0
			If cPyme != Nil
				Replace X1_PYME With cPyme
			EndIf
		EndIf

		Replace X1_CNT01   With cCnt01
		If cGSC == "C"               // Mult Escolha
			Replace X1_DEF01   With cDef01
			Replace X1_DEFSPA1 With cDefSpa1
			Replace X1_DEFENG1 With cDefEng1

			Replace X1_DEF02   With cDef02
			Replace X1_DEFSPA2 With cDefSpa2
			Replace X1_DEFENG2 With cDefEng2

			Replace X1_DEF03   With cDef03
			Replace X1_DEFSPA3 With cDefSpa3
			Replace X1_DEFENG3 With cDefEng3

			Replace X1_DEF04   With cDef04
			Replace X1_DEFSPA4 With cDefSpa4
			Replace X1_DEFENG4 With cDefEng4

			Replace X1_DEF05   With cDef05
			Replace X1_DEFSPA5 With cDefSpa5
			Replace X1_DEFENG5 With cDefEng5
		EndIf

		Replace X1_HELP With cHelp

		PutSX1Help(cKey, aHelpPor, aHelpEng, aHelpSpa)

		MsUnlock()
	Else

		lPort := ! "?" $ X1_PERGUNT .And. !Empty(SX1->X1_PERGUNT)
		lSpa  := ! "?" $ X1_PERSPA  .And. !Empty(SX1->X1_PERSPA)
		lIngl := ! "?" $ X1_PERENG  .And. !Empty(SX1->X1_PERENG)

		If lPort .Or. lSpa .Or. lIngl
			RecLock("SX1", .F.)
			If lPort
				SX1->X1_PERGUNT := AllTrim(SX1->X1_PERGUNT) + " ?"
			EndIf
			If lSpa
				SX1->X1_PERSPA := AllTrim(SX1->X1_PERSPA) + " ?"
			EndIf
			If lIngl
				SX1->X1_PERENG := AllTrim(SX1->X1_PERENG) + " ?"
			EndIf
			SX1->(MsUnLock())
		EndIf
	EndIf

	RestArea(aArea)

Return

/*
-------------------------------------------------------------------------------
 GrvLog - Log de la corrida. Es la evidencia de que costo se le puso a cada
          linea y de donde salio.
-------------------------------------------------------------------------------
*/
Static Function GrvLog(aLog, aDesc)

	Local cDir    := "\log\"
	Local cArqLog := ""
	Local cTxt    := ""
	Local nI      := 0

	If !ExistDir(cDir)
		MakeDir(cDir)
	EndIf

	// La fecha del archivo es la de la corrida real (servidor), no la base
	// del ambiente: si estan desfasadas, los logs quedarian mal ordenados.
	cArqLog := cDir + "ATUCUSVF_" + DtoS(Date()) + "_" + StrTran(Time(), ":", "") + ".LOG"

	For nI := 1 To Len(aLog)
		cTxt += aLog[nI] + CRLF
	Next nI

	If Len(aDesc) > 0
		cTxt += CRLF + "LINEAS DESCARTADAS (no se les pudo calcular costo)" + CRLF
		cTxt += Replicate("-", 140) + CRLF
		For nI := 1 To Len(aDesc)
			cTxt += "DESCA | Doc " + aDesc[nI][1] + "/" + aDesc[nI][2] + ;
			        " It " + aDesc[nI][3] + ;
			        " | Prod " + PadR(AllTrim(aDesc[nI][4]), 20) + ;
			        " | Alm " + aDesc[nI][5] + ;
			        " | " + aDesc[nI][6] + CRLF
		Next nI
	EndIf

	MemoWrite(cArqLog, cTxt)

Return cArqLog

/*
-------------------------------------------------------------------------------
 VerLog - Muestra el resultado de la corrida en pantalla.
-------------------------------------------------------------------------------
*/
Static Function VerLog(cTitulo, cTexto)

	Local oDlg
	Local oMemo

	DEFINE MSDIALOG oDlg TITLE cTitulo FROM 000, 000 TO 400, 800 PIXEL

	@ 005, 005 GET oMemo VAR cTexto MEMO SIZE 390, 175 OF oDlg PIXEL
	oMemo:bWhen := {|| .F. }

	DEFINE SBUTTON FROM 185, 350 TYPE 1 ACTION (oDlg:End()) ENABLE OF oDlg

	ACTIVATE MSDIALOG oDlg CENTERED

Return
