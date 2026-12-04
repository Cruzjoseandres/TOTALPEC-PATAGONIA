#INCLUDE "PROTHEUS.CH"
#INCLUDE "TOPCONN.CH"

/*/{Protheus.doc} DESPREAL
Genera el despacho REAL a partir de un despacho PREVISTO de compra anticipada,
copiando unicamente la invoice FOB (DBB_TIPONF == "5") y sus items.

NO se copian las invoices de flete, seguro, CIF, gastos ni DUA (tipos 6, 7, 8,
A, D): esas se cargan despues con los valores reales.

SIN PREGUNTAS (11/10/2026). Antes abria un ParamBox pidiendo cinco datos. Ahora
alcanza con pararse sobre el despacho previsto y elegir la opcion. Todo lo que
pedia sale solo:

  numero de despacho : el siguiente de la DBA
  fecha de emision   : la fecha base del sistema
  invoice y serie    : las del previsto, para que nada quede vacio
  TES                : la del parametro MV_XTESRE, y si esta vacio la del previsto

El numero y la serie de la invoice REAL, y la TES real si no hay parametro, se
completan entrando a modificar el despacho generado. El aviso del final lo
recuerda.

El despacho real nace con DBA_OK = "1" (ningun documento generado), sin fecha de
cierre, marcado con DBA_XTPDES = "R" y vinculado al previsto por DBA_XDESPV,
listo para "Gerar NFE FOB".

NO RESERVA LA PURCHASE ORDER: LA HEREDA (20/10/2026)
Un despacho cargado a mano reserva la PO al grabarse (A143Grava,
MATA143.PRW:2188: C7_QTDACLA += DBC_QUANT), y esta rutina hacia lo mismo. Pero
desde el 20/10/2026 el previsto NO suelta la reserva al generar su FOB
(MT143SD1), para que nadie mas tome la PO mientras la mercaderia viene en
camino. Si el real reservara otra vez, la PO quedaria reservada dos veces y su
saldo en negativo. La reserva del previsto pasa al real tal cual, y el estandar
la consume cuando se genera el documento del real (A143GeraNF,
MATA143.PRW:5085). Si el real se borra antes de generar, A143EXCLUI se la
devuelve al previsto.

Se invoca desde el browse de MATA143 con el despacho previsto posicionado
(opcion agregada al aRotina en el PE MTA143MNU).

Que hereda el real del previsto: producto, cantidad, precio, total, almacen,
unidades, pedido de compra + item, centro de costo, cuenta, lote, impuestos y
los gastos prorrateados del previsto como punto de partida. Al cargar las
invoices de gastos reales y confirmar, el estandar reprorratea (A143RatDesp) y
pisa esos valores. Si se prefiere que el real arranque con los gastos en cero,
alcanza con agregar los campos a xLimpia() mas abajo.

@type user function
@author Etcheverry
@since 06/10/2026
@return nil
/*/
User Function DESPREAL()

	Local axArea   := GetArea()
	Local cxHawbPv := ""
	Local cxHawbRe := ""
	Local cxAlm    := ""
	Local cxTes    := ""
	Local lxOk     := .F.
	Local nxFob    := 0
	Local nxSX8    := 0

	If Select("DBA") == 0 .Or. Empty(DBA->DBA_HAWB)
		Aviso("Compra anticipada", "No hay un despacho posicionado.", {"Ok"}, 1)
		RestArea(axArea)
		Return
	EndIf

	cxHawbPv := DBA->DBA_HAWB
	nxFob    := xCntFob(cxHawbPv)

	If !xVldPrv(cxHawbPv, nxFob)
		RestArea(axArea)
		Return
	EndIf

	cxTes := PadR(AllTrim(GetNewPar("MV_XTESRE", "")), TamSX3("DBC_TES")[1])
	cxAlm := PadR(AllTrim(GetNewPar("MV_XALMCA", "")), TamSX3("DBC_LOCAL")[1])

	If !xVldTes(cxTes)
		RestArea(axArea)
		Return
	EndIf

	//-- Cuantos numeros habia reservados ANTES de pedir el nuestro, para saber
	//-- cuantos hay que confirmar o devolver despues. Es el mismo criterio que
	//-- usa A143Despac del estandar (MATA143.PRW:243 y 793).
	nxSX8    := GetSX8Len()
	cxHawbRe := xProxHwb()

	If Empty(cxHawbRe)
		xSoltSX8(nxSX8)
		Aviso("Compra anticipada", ;
		      "No se pudo obtener el numero del despacho nuevo." + CRLF + CRLF + ;
		      "Revise el control de numeracion de la DBA.", {"Ok"}, 1)
		RestArea(axArea)
		Return
	EndIf

	Begin Transaction

		lxOk := xGrvRea(cxHawbPv, cxHawbRe, dDataBase, "", "", cxTes, cxAlm)

		If lxOk
			//-- El numero del contador se consume recien cuando el despacho ya
			//-- esta grabado, y dentro de la misma transaccion.
			While GetSX8Len() > nxSX8
				ConfirmSX8()
			EndDo
		Else
			DisarmTransaction()
		EndIf

	End Transaction

	If lxOk
		Aviso("Compra anticipada", ;
		      "Despacho real " + AllTrim(cxHawbRe) + " generado a partir del previsto " + ;
		      AllTrim(cxHawbPv) + "." + CRLF + CRLF + ;
		      "Antes de generar sus documentos hay que modificarlo y poner el numero y la " + ;
		      "serie de la invoice real" + IIf(Empty(cxTes), ", y la TES real en los items", "") + ".", ;
		      {"Ok"}, 2)
		DBA->(dbSetOrder(1))
		DBA->(MsSeek(xFilial("DBA") + cxHawbRe, .F.))
	Else
		//-- No se grabo nada: el numero se devuelve al contador para que no
		//-- quede un salto en la numeracion.
		xSoltSX8(nxSX8)
		Aviso("Compra anticipada", "No se genero el despacho real. No se modifico nada.", {"Ok"}, 1)
		RestArea(axArea)
	EndIf

Return

/*/{Protheus.doc} xCntFob
Cuenta las invoices tipo 5 (FOB) de un despacho.

@type static function
@param cxHawb, caracter, HAWB del despacho
@return numeric, cantidad de invoices FOB
/*/
Static Function xCntFob(cxHawb)

	Local nxRet    := 0
	Local axAreaBB := DBB->(GetArea())
	Local cxFil    := xFilial("DBB")

	DBB->(dbSetOrder(2)) //-- DBB_FILIAL + DBB_HAWB + DBB_ITEM

	If DBB->(MsSeek(cxFil + cxHawb))
		While !DBB->(Eof()) .And. DBB->(DBB_FILIAL + DBB_HAWB) == cxFil + cxHawb
			If DBB->DBB_TIPONF == "5"
				nxRet++
			EndIf
			DBB->(dbSkip())
		EndDo
	EndIf

	RestArea(axAreaBB)

Return nxRet

/*/{Protheus.doc} xVldPrv
Valida que el despacho posicionado sirva como origen de la copia.

Los cuatro controles cortan sin tocar nada y sin preguntar: o se puede generar
el despacho real, o se dice por que no.

@type static function
@param cxHawb, caracter, HAWB del despacho previsto
@param nxFob, numeric, cantidad de invoices FOB que tiene
@return logical, .T. si se puede seguir
/*/
Static Function xVldPrv(cxHawb, nxFob)

	Local cxRealY := ""
	Local nxPend  := 0

	If DBA->(FieldPos("DBA_XTPDES")) == 0
		Aviso("Diccionario", ;
		      "Falta el campo DBA_XTPDES. Hay que crearlo en el Configurador antes de usar esta rutina " + ;
		      "(ver CPAN_DICCIONARIO.md).", {"Ok"}, 1)
		Return .F.
	EndIf

	If AllTrim(DBA->DBA_XTPDES) <> "P"
		Aviso("Compra anticipada", ;
		      "El despacho " + AllTrim(cxHawb) + " es de tipo " + xDesTipo(DBA->DBA_XTPDES) + "." + ;
		      CRLF + CRLF + ;
		      "El despacho real solo se genera a partir de un despacho Previsto.", {"Ok"}, 1)
		Return .F.
	EndIf

	If nxFob == 0
		Aviso("Compra anticipada", ;
		      "El despacho previsto no tiene ninguna invoice FOB (tipo 5) para copiar.", {"Ok"}, 1)
		Return .F.
	EndIf

	nxPend := xFobPend(cxHawb)

	If nxPend > 0
		Aviso("Compra anticipada", ;
		      "El despacho previsto " + AllTrim(cxHawb) + " todavia no genero la factura de su FOB." + ;
		      CRLF + CRLF + ;
		      "Primero hay que generar el documento de entrada de la FOB del previsto: es lo que " + ;
		      "deja registrado el costo previsto. Recien despues se genera el despacho real.", {"Ok"}, 1)
		Return .F.
	EndIf


	cxRealY := xBscRea(cxHawb)

	If !Empty(cxRealY)
		Aviso("Compra anticipada", ;
		      "El previsto " + AllTrim(cxHawb) + " ya tiene generado el despacho real " + ;
		      AllTrim(cxRealY) + "." + CRLF + CRLF + ;
		      "Si hay que rehacerlo, primero hay que borrar ese despacho.", {"Ok"}, 1)
		Return .F.
	EndIf

Return .T.

/*/{Protheus.doc} xDesTipo
Descripcion legible del tipo de despacho, para los avisos.

El vacio se describe como Normal, igual que lo lee el resto del desarrollo: los
despachos anteriores al campo tienen el contenido en blanco.

@type static function
@param cxTipo, caracter, contenido de DBA_XTPDES
@return caracter, Normal, Previsto o Real
/*/
Static Function xDesTipo(cxTipo)

	Local cxRet := ""

	Do Case
	Case Empty(cxTipo) .Or. AllTrim(cxTipo) == "N"
		cxRet := "Normal"
	Case AllTrim(cxTipo) == "P"
		cxRet := "Previsto"
	Case AllTrim(cxTipo) == "R"
		cxRet := "Real"
	Otherwise
		cxRet := AllTrim(cxTipo)
	EndCase

Return cxRet

/*/{Protheus.doc} xBscRea
Devuelve el HAWB del despacho real ya vinculado a un previsto, si existe.

@type static function
@param cxHawb, caracter, HAWB del despacho previsto
@return caracter, HAWB del real, o vacio
/*/
Static Function xBscRea(cxHawb)

	Local cxRet := ""
	Local cxAls := GetNextAlias()

	If DBA->(FieldPos("DBA_XDESPV")) == 0
		Return ""
	EndIf

	BeginSql Alias cxAls
		SELECT DBA_HAWB
		  FROM %Table:DBA% DBA
		 WHERE DBA.DBA_FILIAL = %xFilial:DBA%
		   AND DBA.DBA_XDESPV = %Exp:cxHawb%
		   AND DBA.%NotDel%
	EndSql

	If !(cxAls)->(Eof())
		cxRet := (cxAls)->DBA_HAWB
	EndIf

	(cxAls)->(dbCloseArea())

Return cxRet

/*/{Protheus.doc} xProxHwb
Siguiente numero de despacho, tomado del CONTROL DE NUMERACION del sistema.

La DBA esta dada de alta en el control de numeracion, asi que el numero no se
calcula: se pide con GetSX8Num, que lo reserva. Reservar no es consumir: el
numero recien queda tomado cuando se llama a ConfirmSX8, y eso pasa en el
llamador, despues de que el despacho se grabo. Si la grabacion falla,
RollBackSX8 lo devuelve y no queda un salto en la numeracion. Es el mismo
mecanismo que usa A143Despac del estandar al incluir un despacho a mano.

Si el contador quedara atrasado y devolviera un numero que ya existe en la
tabla, se confirma ese numero vencido -para que no vuelva a salir- y se pide el
siguiente. El tope de 20 vueltas evita quedarse en un lazo si la tabla y el
contador estuvieran muy desfasados.

Si la DBA no estuviera en el control de numeracion, GetSX8Num devuelve vacio y
se cae al calculo por tabla, que es lo que hacia la version anterior. Es una red
de seguridad para no morir en un ambiente sin el contador configurado.

@type static function
@return caracter, numero reservado, o vacio si no se pudo obtener
/*/
Static Function xProxHwb()

	Local cxRet := ""
	Local nxVue := 0

	cxRet := GetSX8Num("DBA", "DBA_HAWB")

	If Empty(cxRet)
		Return xMaxHwb()
	EndIf

	While xHwbDup(cxRet) .And. nxVue < 20
		ConfirmSX8()
		cxRet := GetSX8Num("DBA", "DBA_HAWB")
		nxVue++
		If Empty(cxRet)
			Exit
		EndIf
	EndDo

	If Empty(cxRet) .Or. xHwbDup(cxRet)
		Return ""
	EndIf

Return cxRet

/*/{Protheus.doc} xMaxHwb
Siguiente numero calculado desde la tabla, para el caso en que la DBA no este
en el control de numeracion.

Se toma el mayor DBA_HAWB de la filial y se le suma uno con Soma1, que es la
funcion estandar para incrementar un codigo alfanumerico respetando el tamano
del campo. No se usa Val() + 1 porque el campo es caracter y el numero viene
con ceros a la izquierda.

@type static function
@return caracter, numero libre, o vacio si no se pudo resolver
/*/
Static Function xMaxHwb()

	Local cxAls := GetNextAlias()
	Local cxMax := ""
	Local cxRet := ""
	Local nxTam := TamSX3("DBA_HAWB")[1]
	Local nxVue := 0

	If nxTam <= 0
		nxTam := Len(DBA->DBA_HAWB)
	EndIf

	BeginSql Alias cxAls
		SELECT MAX(DBA.DBA_HAWB) AS MAXHWB
		  FROM %Table:DBA% DBA
		 WHERE DBA.DBA_FILIAL = %xFilial:DBA%
		   AND DBA.%NotDel%
	EndSql

	cxMax := (cxAls)->MAXHWB
	(cxAls)->(dbCloseArea())

	If Empty(cxMax)
		Return StrZero(1, nxTam)
	EndIf

	cxRet := Soma1(PadR(cxMax, nxTam))

	While xHwbDup(cxRet) .And. nxVue < 100
		cxRet := Soma1(cxRet)
		nxVue++
	EndDo

	If xHwbDup(cxRet)
		Return ""
	EndIf

Return cxRet

/*/{Protheus.doc} xSoltSX8
Devuelve al contador los numeros que se reservaron y no se usaron.

@type static function
@param nxDesde, numeric, cantidad de numeros reservados que habia antes
@return nil
/*/
Static Function xSoltSX8(nxDesde)

	While GetSX8Len() > nxDesde
		RollBackSX8()
	EndDo

Return

/*/{Protheus.doc} xHwbDup
Indica si ya existe un despacho con ese HAWB.

Se consulta por SQL y no por indice a proposito: si el orden 1 de la DBA no
fuera DBA_FILIAL+DBA_HAWB, un dbSeek daria "no existe" y se grabaria un
duplicado.

@type static function
@param cxHawb, caracter, HAWB a verificar
@return logical, .T. si ya existe
/*/
Static Function xHwbDup(cxHawb)

	Local lxRet := .F.
	Local cxAls := GetNextAlias()

	BeginSql Alias cxAls
		SELECT DBA_HAWB
		  FROM %Table:DBA% DBA
		 WHERE DBA.DBA_FILIAL = %xFilial:DBA%
		   AND DBA.DBA_HAWB = %Exp:cxHawb%
		   AND DBA.%NotDel%
	EndSql

	lxRet := !(cxAls)->(Eof())

	(cxAls)->(dbCloseArea())

Return lxRet

/*/{Protheus.doc} xVldTes
Valida la TES del parametro MV_XTESRE, si esta cargado.

Vacio es valido y significa conservar la TES del previsto. Lo que no se admite
es un codigo cargado que no exista: mejor cortar aca que generar el despacho
con una TES inexistente.

@type static function
@param cxTes, caracter, TES a forzar
@return logical, .T. si se puede seguir
/*/
Static Function xVldTes(cxTes)

	If Empty(cxTes)
		Return .T.
	EndIf

	SF4->(dbSetOrder(1))

	If !SF4->(MsSeek(xFilial("SF4") + PadR(cxTes, TamSX3("F4_CODIGO")[1])))
		Aviso("Compra anticipada", ;
		      "La TES " + AllTrim(cxTes) + " del parametro MV_XTESRE no existe en la SF4.", {"Ok"}, 1)
		Return .F.
	EndIf

Return .T.

/*/{Protheus.doc} xGrvRea
Graba el despacho real. Tiene que correr dentro de una transaccion.

Primero se arma el buffer completo del previsto (DBA, DBB tipo 5 y sus DBC) y
despues se graba: no se puede leer y escribir el mismo alias a la vez, porque el
RecLock(.T.) mueve el puntero al registro nuevo.

@type static function
@param cxHawbPv, caracter, HAWB del previsto
@param cxHawbRe, caracter, HAWB del real
@param dxEmiss, fecha, emision de la invoice del real
@param cxDoc, caracter, nro de invoice del real (vacio = la del previsto)
@param cxSerie, caracter, serie del real (vacio = la del previsto)
@param cxTes, caracter, TES a forzar en los items (vacio = la del previsto)
@param cxAlm, caracter, almacen del circuito a forzar (vacio = el del previsto)
@return logical, .T. si grabo
/*/
Static Function xGrvRea(cxHawbPv, cxHawbRe, dxEmiss, cxDoc, cxSerie, cxTes, cxAlm)

	Local axCpoBA := {}
	Local axInv   := {}
	Local axIts   := {}
	Local axLinBB := {}
	Local axLinBC := {}
	Local axQuita := xLimpia()
	Local cxCpo   := ""
	Local cxFilBA := xFilial("DBA")
	Local cxFilBB := xFilial("DBB")
	Local cxFilBC := xFilial("DBC")
	Local cxItBB  := ""
	Local nxI     := 0
	Local nxJ     := 0
	Local nxK     := 0
	Local nxItBB  := 0
	Local nxItBC  := 0
	Local nxPos   := 0
	Local nxTamBB := TamSX3("DBB_ITEM")[1]
	Local nxTamBC := TamSX3("DBC_ITEM")[1]

	//----------------------------------------------------------------
	// 1 - buffer del despacho previsto
	//----------------------------------------------------------------
	For nxI := 1 To DBA->(FCount())
		aAdd(axCpoBA, {DBA->(FieldName(nxI)), DBA->(FieldGet(nxI))})
	Next nxI

	DBB->(dbSetOrder(2))

	If DBB->(MsSeek(cxFilBB + cxHawbPv))

		While !DBB->(Eof()) .And. DBB->(DBB_FILIAL + DBB_HAWB) == cxFilBB + cxHawbPv

			If DBB->DBB_TIPONF == "5"

				axLinBB := {}
				For nxI := 1 To DBB->(FCount())
					aAdd(axLinBB, {DBB->(FieldName(nxI)), DBB->(FieldGet(nxI))})
				Next nxI

				axIts := {}
				DBC->(dbSetOrder(1)) //-- DBC_FILIAL + DBC_HAWB + DBC_ITDOC + DBC_ITEM

				If DBC->(MsSeek(cxFilBC + cxHawbPv + DBB->DBB_ITEM))
					While !DBC->(Eof()) .And. ;
					      DBC->(DBC_FILIAL + DBC_HAWB + DBC_ITDOC) == cxFilBC + cxHawbPv + DBB->DBB_ITEM

						axLinBC := {}
						For nxI := 1 To DBC->(FCount())
							aAdd(axLinBC, {DBC->(FieldName(nxI)), DBC->(FieldGet(nxI))})
						Next nxI

						aAdd(axIts, axLinBC)
						DBC->(dbSkip())
					EndDo
				EndIf

				aAdd(axInv, {axLinBB, axIts})

			EndIf

			DBB->(dbSkip())
		EndDo

	EndIf

	If Len(axInv) == 0
		Return .F.
	EndIf

	//----------------------------------------------------------------
	// 2 - cabecera del despacho real
	//----------------------------------------------------------------
	DBA->(RecLock("DBA", .T.))

	For nxI := 1 To Len(axCpoBA)

		cxCpo := axCpoBA[nxI][1]

		If cxCpo == "DBA_FILIAL" .Or. "D_E_L_E_T_" $ cxCpo .Or. "R_E_C_N_O_" $ cxCpo
			Loop
		EndIf

		nxPos := DBA->(FieldPos(cxCpo))
		If nxPos > 0
			DBA->(FieldPut(nxPos, axCpoBA[nxI][2]))
		EndIf

	Next nxI

	DBA->DBA_FILIAL  := cxFilBA
	DBA->DBA_HAWB    := cxHawbRe
	DBA->DBA_OK      := "1"
	DBA->DBA_DT_ENC  := CToD("  /  /  ")
	DBA->DBA_XTPDES  := "R"

	If DBA->(FieldPos("DBA_XDESPV")) > 0
		DBA->DBA_XDESPV := cxHawbPv
	EndIf

	DBA->(MsUnlock())

	//----------------------------------------------------------------
	// 3 - invoices FOB y sus items
	//----------------------------------------------------------------
	For nxI := 1 To Len(axInv)

		nxItBB++
		cxItBB := StrZero(nxItBB, nxTamBB)

		DBB->(RecLock("DBB", .T.))

		For nxJ := 1 To Len(axInv[nxI][1])

			cxCpo := axInv[nxI][1][nxJ][1]

			If cxCpo == "DBB_FILIAL" .Or. "D_E_L_E_T_" $ cxCpo .Or. "R_E_C_N_O_" $ cxCpo
				Loop
			EndIf

			nxPos := DBB->(FieldPos(cxCpo))
			If nxPos > 0
				DBB->(FieldPut(nxPos, axInv[nxI][1][nxJ][2]))
			EndIf

		Next nxJ

		DBB->DBB_FILIAL := cxFilBB
		DBB->DBB_HAWB   := cxHawbRe
		DBB->DBB_ITEM   := cxItBB
		DBB->DBB_OK     := " "

		If !Empty(dxEmiss)
			DBB->DBB_EMISSA := dxEmiss
		EndIf
		If !Empty(cxDoc)
			DBB->DBB_DOC := cxDoc
		EndIf
		If !Empty(cxSerie)
			DBB->DBB_SERIE := cxSerie
		EndIf

		DBB->(MsUnlock())

		nxItBC := 0

		For nxJ := 1 To Len(axInv[nxI][2])

			nxItBC++

			DBC->(RecLock("DBC", .T.))

			For nxK := 1 To Len(axInv[nxI][2][nxJ])

				cxCpo := axInv[nxI][2][nxJ][nxK][1]

				If cxCpo == "DBC_FILIAL" .Or. "D_E_L_E_T_" $ cxCpo .Or. "R_E_C_N_O_" $ cxCpo
					Loop
				EndIf

				nxPos := DBC->(FieldPos(cxCpo))
				If nxPos > 0
					If aScan(axQuita, {|x| x == cxCpo}) > 0
						DBC->(FieldPut(nxPos, xVazio(axInv[nxI][2][nxJ][nxK][2])))
					Else
						DBC->(FieldPut(nxPos, axInv[nxI][2][nxJ][nxK][2]))
					EndIf
				EndIf

			Next nxK

			DBC->DBC_FILIAL := cxFilBC
			DBC->DBC_HAWB   := cxHawbRe
			DBC->DBC_ITDOC  := cxItBB
			DBC->DBC_ITEM   := StrZero(nxItBC, nxTamBC)

			If !Empty(cxTes)
				DBC->DBC_TES := cxTes
			EndIf

			If !Empty(cxAlm)
				DBC->DBC_LOCAL := cxAlm
			EndIf

			DBC->(MsUnlock())

			//-- La reserva de la PO NO se toca: el real la hereda del previsto,
			//-- que la conserva desde que genero su FOB (MT143SD1). Reservar
			//-- aca la dejaria reservada dos veces. Ver la cabecera.

		Next nxJ

	Next nxI

Return .T.

/*/{Protheus.doc} xLimpia
Campos de la DBC que NO se heredan del previsto y nacen en cero o vacio en el
despacho real.

Hoy esta vacio a proposito: el real arranca con los gastos del previsto como
punto de partida, y el estandar los pisa cuando se cargan las invoices de gastos
reales y se reprorratea (A143RatDesp). Si se decide que el real arranque limpio,
agregar aca los campos. Candidatos: DBC_VALFRE, DBC_DESPES, DBC_SEGURO,
DBC_VALEMB.

@type static function
@return array, nombres de campo a blanquear
/*/
Static Function xLimpia()
Return {}

/*/{Protheus.doc} xVazio
Devuelve el valor vacio del mismo tipo que el valor recibido.

@type static function
@param uxVal, indefinido, valor de referencia
@return indefinido, el vacio equivalente
/*/
Static Function xVazio(uxVal)

	Local uxRet := Nil

	Do Case
	Case ValType(uxVal) == "N"
		uxRet := 0
	Case ValType(uxVal) == "D"
		uxRet := CToD("  /  /  ")
	Case ValType(uxVal) == "L"
		uxRet := .F.
	Otherwise
		uxRet := Space(Len(uxVal))
	EndCase

Return uxRet

/*/{Protheus.doc} xFobPend
Cuenta las invoices FOB del despacho que todavia NO generaron su documento de
entrada.

El testigo es DBB_OK: el estandar lo deja en blanco al grabar el despacho
(MATA143.PRW:2159) y lo pone en "S" recien cuando genera el documento
(MATA143.PRW:6512), junto con el numero y la serie reales.

Para que sirve: un despacho previsto que nunca genero su factura no registro
nada. No hay costo previsto, y cuando este la tabla ZY1 tampoco va a haber
filas. Un despacho real salido de ahi deja la comparacion entre previsto y real
sin la mitad previsto, que es justamente la razon de ser del circuito.

@type static function
@param cxHawb, caracter, HAWB del despacho
@return numeric, cantidad de invoices FOB pendientes de generar
/*/
Static Function xFobPend(cxHawb)

	Local nxRet    := 0
	Local axAreaBB := DBB->(GetArea())
	Local cxFil    := xFilial("DBB")

	DBB->(dbSetOrder(2)) //-- DBB_FILIAL + DBB_HAWB + DBB_ITEM

	If DBB->(MsSeek(cxFil + cxHawb))
		While !DBB->(Eof()) .And. DBB->(DBB_FILIAL + DBB_HAWB) == cxFil + cxHawb
			If DBB->DBB_TIPONF == "5" .And. DBB->DBB_OK <> "S"
				nxRet++
			EndIf
			DBB->(dbSkip())
		EndDo
	EndIf

	RestArea(axAreaBB)

Return nxRet
