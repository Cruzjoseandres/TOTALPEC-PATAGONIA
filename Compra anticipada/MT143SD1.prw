#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} MT143SD1
Punto de entrada de MATA143 que manipula el array de items de la SD1 antes de
generar el documento de entrada del despacho de importacion.

COMPRA ANTICIPADA: cuando el despacho esta marcado como PREVISTO
(DBA_XTPDES == "P") se QUITAN del array los campos D1_PEDIDO y D1_ITEMPC.

Por que: la actualizacion de la purchase order que hace el documento de entrada
esta condicionada a que el item de la SD1 lleve el pedido informado
(IF !Empty(D1_PEDIDO+D1_ITEMPC) en mata100.prw:2474, espejo de la exclusion; la
inclusion vive en mata103x.prx, protegido). Sin pedido en el item, el documento
del previsto no toca C7_QUJE ni C7_ENCER y la PO queda intacta para el despacho
real.

LA PO QUEDA RESERVADA HASTA QUE SE GENERA EL REAL (20/10/2026)
Sin pedido en el item el documento no consume la PO, pero el estandar igual le
LIBERA la reserva al generar (C7_QTDACLA -= DBC_QUANT, MATA143.PRW:5080-5086,
apenas vuelve este punto de entrada). La PO quedaba con saldo libre entre la
generacion del previsto y la creacion del real, y cualquier otro despacho o
documento de entrada la podia tomar. Por eso aca se compensa esa liberacion
(xRetPO): para la PO, el previsto y su real cuentan como UN SOLO despacho,
reservada desde que se incluye el previsto hasta que se genera el real.
DESPREAL hereda la reserva en vez de reservar de nuevo, y A143EXCLUI la pasa de
una mitad a la otra si se borra una de las dos.

Se compensa aca y no en SD1100I a proposito: este punto de entrada corre en la
misma vuelta del lazo de items que la liberacion (MATA143.PRW:5072 y 5085, con la
DBC parada en el mismo registro) y en el mismo nivel de transaccion. Si la
generacion falla, liberacion y compensacion quedan o se deshacen juntas. Desde
SD1100I, que corre dentro de la transaccion del documento, se desharia solo la
compensacion y la PO quedaria libre con el despacho abierto.

POR QUE SE QUITAN Y NO SE DEJAN EN BLANCO (09/10/2026)
La primera version los dejaba presentes con Space(). El MSExecAuto VALIDA todo
campo que viene en el array, con el X3_VALID del diccionario, asi que el
D1_ITEMPC vacio hacia fallar la validacion y la generacion cortaba con:

    AYUDA:REGNOIS  No hay registro relacionado a este codigo.
    Item Pedido  - D1_ITEMPC  :=        < -- Invalido

Un campo que NO viene en el array no se valida y se graba con su valor por
omision, que es justamente el blanco que se busca. De ahi el aDel.

El DBC del previsto SI conserva DBC_PEDIDO/DBC_ITEMPC: de ahi sale la
trazabilidad a la PO que usa U_DESPREAL para armar el despacho real.

Si el despacho no es previsto (DBA_XTPDES vacio o "R") el PE no toca nada y el
comportamiento es el del estandar.

@type user function
@author Etcheverry
@since 06/10/2026
@param PARAMIXB[1], array, items de la SD1 armados por A143GeraNF
@return array, los items de la SD1 (modificados o tal cual vinieron)
/*/
User Function MT143SD1()

	Local axItens := Nil
	Local axQuita := {"D1_PEDIDO", "D1_ITEMPC"}
	Local nxL     := 0
	Local nxQ     := 0
	Local nxPos   := 0

	If Type("PARAMIXB") <> "A" .Or. Len(PARAMIXB) < 1
		Return {}
	EndIf

	axItens := PARAMIXB[1]

	If ValType(axItens) <> "A" .Or. Len(axItens) == 0
		Return axItens
	EndIf

	If !xEsPrev()
		Return axItens
	EndIf

	//-- Una vez por item: el estandar libera la reserva de este mismo item de
	//-- DBC apenas vuelve este punto de entrada.
	xRetPO()

	//-- El estandar llama este PE una vez por item, pero se recorre todo el
	//-- array igual: quitar lo ya quitado no molesta, y queda a prueba de que
	//-- el estandar cambie y lo llame una sola vez con todo armado.
	For nxL := 1 To Len(axItens)

		If ValType(axItens[nxL]) <> "A"
			Loop
		EndIf

		For nxQ := 1 To Len(axQuita)

			//-- Se vuelve a buscar en cada vuelta: al borrar el primero, el
			//-- segundo cambia de posicion.
			nxPos := aScan(axItens[nxL], {|x| AllTrim(x[1]) == axQuita[nxQ]})

			If nxPos > 0
				aDel(axItens[nxL], nxPos)
				aSize(axItens[nxL], Len(axItens[nxL]) - 1)
			EndIf

		Next nxQ

	Next nxL

Return axItens

/*/{Protheus.doc} xEsPrev
Indica si el despacho en proceso esta marcado como previsto.

POR QUE SE MIRA PRIMERO LA VARIABLE DE MEMORIA (11/10/2026)
Durante una INCLUSION el alias DBA sigue apuntando al registro donde estaba el
browse, no al que se esta creando: leer DBA->DBA_XTPDES devolveria el tipo de
OTRO despacho. El valor que el usuario esta cargando vive en M->DBA_XTPDES. En
alteracion y en la generacion de documentos las dos fuentes coinciden, asi que
mirar primero la memoria es correcto en los tres momentos.

Fail-safe: si el campo no existe en el diccionario o esta vacio devuelve .F. y
el punto de entrada no interviene.

@type static function
@return logical, .T. si el despacho es previsto
/*/
Static Function xEsPrev()

	Local cxTip := ""

	If DBA->(FieldPos("DBA_XTPDES")) == 0
		Return .F.
	EndIf

	If Type("M->DBA_XTPDES") == "C"
		cxTip := AllTrim(M->DBA_XTPDES)
	Else
		cxTip := AllTrim(DBA->DBA_XTPDES)
	EndIf

Return ( cxTip == "P" )

/*/{Protheus.doc} xRetPO
Compensa la liberacion de la reserva de la PO que el estandar hace al generar el
documento, para el item de DBC en el que esta parado (MATA143.PRW:5080-5086).

Misma condicion y misma busqueda que el estandar: si el item del despacho tiene
pedido, C7_QTDACLA += DBC_QUANT. El estandar resta lo mismo enseguida y la
reserva queda como estaba. No mueve la DBC: el estandar la usa a continuacion.

@type static function
@return nil
/*/
Static Function xRetPO()

	Local axArea := GetArea()
	Local axArC7 := {}

	If Select("DBC") == 0 .Or. DBC->(Eof())
		RestArea(axArea)
		Return
	EndIf

	If Empty(DBC->(DBC_PEDIDO + DBC_ITEMPC))
		RestArea(axArea)
		Return
	EndIf

	If Select("SC7") == 0 .And. !ChkFile("SC7", .F.)
		RestArea(axArea)
		Return
	EndIf

	axArC7 := SC7->(GetArea())

	SC7->(dbSetOrder(1)) //-- C7_FILIAL + C7_NUM + C7_ITEM + C7_SEQUEN

	If SC7->(MsSeek(xFilial("SC7") + DBC->(DBC_PEDIDO + DBC_ITEMPC)))
		RecLock("SC7", .F.)
		SC7->C7_QTDACLA += DBC->DBC_QUANT
		SC7->(MsUnlock())
	EndIf

	RestArea(axArC7)
	RestArea(axArea)

Return
