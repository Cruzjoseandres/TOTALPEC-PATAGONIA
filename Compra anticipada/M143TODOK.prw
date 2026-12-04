#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} M143TODOK
Punto de entrada de MATA143 que se ejecuta justo antes de generar el documento
de entrada, con la cabecera y los items ya armados. Si devuelve .F., el
documento no se genera.

Hace tres controles:

  1  No deja generar si la invoice NO TIENE SERIE.
  2  En un despacho PREVISTO, no deja generar si alguna TES MUEVE STOCK.
  3  En un despacho REAL, no deja generar la FOB si alguna TES NO MUEVE STOCK.

CONTROL 1 - LA SERIE
El estandar no exige la serie en ningun lado. No esta en los campos obligatorios
que pide al grabar la invoice -M143TudOk pide DBB_DOC, DBB_EMISSA, DBB_TIPO,
DBB_FORNEC y DBB_LOJA, MATA143.PRW:1167- y al generar tampoco la controla: cuando
la invoice no es de formulario propio, el numero y la serie salen tal cual de
DBB_DOC y DBB_SERIE (MATA143.PRW:4691). Con la serie en blanco el documento se
genera igual, en blanco.

El numero de documento vacio NO hace falta controlarlo: el estandar ya descarta
esa invoice antes de llegar aca (MATA143.PRW:4700, la rama Else hace nContDBB--
y Loop). La serie es la unica que se escapa.

Alcance: aplica a TODOS los despachos. Un documento de entrada sin serie esta mal
lo genere quien lo genere.

CONTROL 2 - LA TES DEL PREVISTO
La TES es responsabilidad del cliente, pero el circuito se apoya en una premisa
que no es negociable: el despacho previsto NO MUEVE STOCK. Si una TES del
previsto tuviera F4_ESTOQUE en "S", la importacion prevista empezaria a formar
inventario y costo real, y todo el circuito dejaria de tener sentido.

Se controla aca y no despues porque este es el ultimo momento en que todavia se
puede abortar. Una vez generado el documento, el stock ya se movio.

Alcance: solo los despachos previstos. Un despacho normal o real tiene que mover
stock, que es su trabajo.

CONTROL 3 - LA TES DE LA FOB DEL REAL (03/11/2026)
Es el espejo del control 2. El despacho real es la mercaderia que llega: su FOB
tiene que formar inventario y costo. Con una TES sin stock el documento se
genera igual, la mercaderia no entra al almacen y el remito no tiene que
entregar. Solo la FOB (tipo de invoice 5, que llega en PARAMIXB[3]): las
invoices de gastos del real quedan libres, porque algunas -DUA, impuestos-
pueden usar TES que no actualizan stock. La TES que propone el circuito para la
FOB del real es la de MV_XTESRE, que U_DESPREAL pone al copiar el previsto.

El estandar toma el retorno sin verificar el tipo -lContinua := ExecBlock(...)-
asi que esta funcion devuelve SIEMPRE un logico.

@type user function
@author Etcheverry
@since 11/10/2026
@param PARAMIXB[1], array, cabecera del documento (aCabs)
@param PARAMIXB[2], array, items del documento (aItens)
@param PARAMIXB[3], caracter, tipo de documento que se esta generando
@return logical, .T. para seguir generando, .F. para abortar
/*/
User Function M143TODOK()

	Local axCabs := Nil
	Local axItens := Nil

	If Type("PARAMIXB") <> "A" .Or. Len(PARAMIXB) < 1
		Return .T.
	EndIf

	axCabs := PARAMIXB[1]

	If !xVldSerie(axCabs)
		Return .F.
	EndIf

	If Len(PARAMIXB) >= 2
		axItens := PARAMIXB[2]
		If !xVldTes(axItens)
			Return .F.
		EndIf
		If Len(PARAMIXB) >= 3 .And. !xVldReal(axItens, PARAMIXB[3])
			Return .F.
		EndIf
	EndIf

Return .T.

/*/{Protheus.doc} xVldSerie
No deja generar un documento sin serie.

@type static function
@param axCabs, array, cabecera armada del documento
@return logical, .T. si se puede generar
/*/
Static Function xVldSerie(axCabs)

	Local cxDoc := ""
	Local nxPos := 0

	If ValType(axCabs) <> "A" .Or. Len(axCabs) == 0
		Return .T.
	EndIf

	nxPos := aScan(axCabs, {|x| AllTrim(x[1]) == "F1_SERIE"})

	//-- Si la cabecera no trae el campo, no hay nada que controlar.
	If nxPos == 0
		Return .T.
	EndIf

	If !Empty(axCabs[nxPos][2])
		Return .T.
	EndIf

	cxDoc := xCpoArr(axCabs, "F1_DOC")

	Aviso("Despacho de importacion", ;
	      "La invoice " + IIf(Empty(cxDoc), "", AllTrim(cxDoc) + " ") + "no tiene serie." + ;
	      CRLF + CRLF + ;
	      "No se genera el documento de entrada sin serie. Modifique el despacho, cargue la " + ;
	      "serie de la invoice y vuelva a generar.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xVldTes
En un despacho previsto, no deja generar si alguna TES mueve stock o financiero.

LAS DOS CONDICIONES, NO UNA
El despacho previsto registra un costo estimado, no una compra. Si su TES moviera
stock, la importacion prevista empezaria a formar inventario y costo real; si
moviera financiero, quedaria una cuenta por pagar por una compra que todavia no
ocurrio. Las dos cosas rompen el circuito por motivos distintos, asi que se
controlan por separado y el mensaje dice cual es el problema de cada TES.

   F4_ESTOQUE = 'S'   la TES mueve inventario
   F4_DUPLIC  = 'S'   la TES genera duplicata, o sea cuenta por pagar

Una misma TES puede tener los dos problemas y aparece en las dos listas.

Se controla aca y no despues porque este es el ultimo momento en que todavia se
puede abortar. Una vez generado el documento, el stock y el titulo ya existen.

@type static function
@param axItens, array, items armados del documento
@return logical, .T. si se puede generar
/*/
Static Function xVldTes(axItens)

	Local axArea := GetArea()
	Local axVist := {}
	Local cxFin  := ""
	Local cxMsg  := ""
	Local cxStk  := ""
	Local cxTes  := ""
	Local lxRet  := .T.
	Local nxI    := 0
	Local nxPos  := 0

	If ValType(axItens) <> "A" .Or. Len(axItens) == 0
		Return .T.
	EndIf

	If !xDespPrev()
		Return .T.
	EndIf

	If Select("SF4") == 0 .And. !ChkFile("SF4", .F.)
		RestArea(axArea)
		Return .T.
	EndIf

	SF4->(dbSetOrder(1))

	For nxI := 1 To Len(axItens)

		If ValType(axItens[nxI]) <> "A"
			Loop
		EndIf

		nxPos := aScan(axItens[nxI], {|x| AllTrim(x[1]) == "D1_TES"})

		If nxPos == 0
			Loop
		EndIf

		cxTes := AllTrim(axItens[nxI][nxPos][2])

		//-- Cada TES se revisa UNA sola vez. Se lleva una lista aparte de las ya
		//-- vistas en lugar de preguntar si esta en los mensajes: una TES que
		//-- mueve stock pero no financiero tiene que poder revisarse igual para
		//-- el segundo control.
		If Empty(cxTes) .Or. aScan(axVist, {|x| x == cxTes}) > 0
			Loop
		EndIf

		AAdd(axVist, cxTes)

		If !SF4->(MsSeek(xFilial("SF4") + PadR(cxTes, TamSX3("F4_CODIGO")[1])))
			Loop
		EndIf

		If SF4->F4_ESTOQUE == "S"
			cxStk += IIf(Empty(cxStk), "", ", ") + cxTes
		EndIf

		If SF4->(FieldPos("F4_DUPLIC")) > 0 .And. SF4->F4_DUPLIC == "S"
			cxFin += IIf(Empty(cxFin), "", ", ") + cxTes
		EndIf

	Next nxI

	If !Empty(cxStk) .Or. !Empty(cxFin)

		lxRet := .F.

		cxMsg := "Este despacho es PREVISTO y hay TES que no corresponden:" + CRLF + CRLF

		If !Empty(cxStk)
			cxMsg += "   Mueve stock      : " + cxStk + CRLF
		EndIf

		If !Empty(cxFin)
			cxMsg += "   Genera financiero: " + cxFin + CRLF
		EndIf

		cxMsg += CRLF + ;
		         "Un despacho previsto registra el costo estimado, no la mercaderia. " + ;
		         "No puede formar inventario ni dejar una cuenta por pagar por una compra " + ;
		         "que todavia no ocurrio." + CRLF + CRLF + ;
		         "Corrija la TES de los items y vuelva a generar."

		Aviso("Compra anticipada", cxMsg, {"Ok"}, 1)

	EndIf

	RestArea(axArea)

Return lxRet

/*/{Protheus.doc} xDespPrev
Indica si el despacho en proceso esta marcado como previsto.

Se mira primero la variable de memoria: en una inclusion el alias DBA sigue
apuntando al registro donde estaba el browse, no al que se esta cargando. En
alteracion y en la generacion las dos fuentes coinciden.

@type static function
@return logical, .T. si el despacho es previsto
/*/
Static Function xDespPrev()

	Local cxTip := ""

	If Select("DBA") == 0 .Or. DBA->(FieldPos("DBA_XTPDES")) == 0
		Return .F.
	EndIf

	If Type("M->DBA_XTPDES") == "C"
		cxTip := AllTrim(M->DBA_XTPDES)
	Else
		cxTip := AllTrim(DBA->DBA_XTPDES)
	EndIf

Return ( cxTip == "P" )

/*/{Protheus.doc} xCpoArr
Devuelve el contenido de un campo del array armado, o vacio si no viene.

@type static function
@param axArr, array, cabecera o items del documento
@param cxCampo, caracter, nombre del campo
@return caracter, contenido del campo
/*/
Static Function xCpoArr(axArr, cxCampo)

	Local cxRet := ""
	Local nxPos := aScan(axArr, {|x| AllTrim(x[1]) == cxCampo})

	If nxPos > 0 .And. ValType(axArr[nxPos][2]) == "C"
		cxRet := axArr[nxPos][2]
	EndIf

Return cxRet

/*/{Protheus.doc} xVldReal
Control 3: en la FOB de un despacho REAL toda TES tiene que mover stock.

@type static function
@param axItens, array, items del documento (aItens)
@param cxTpNf, caracter, tipo de invoice que se esta generando
@return logical, .T. si se puede generar
/*/
Static Function xVldReal(axItens, cxTpNf)

	Local axArea := GetArea()
	Local axVist := {}
	Local cxSin  := ""
	Local cxTes  := ""
	Local nxI    := 0
	Local nxPos  := 0

	If ValType(axItens) <> "A" .Or. Len(axItens) == 0
		Return .T.
	EndIf

	If AllTrim(cValToChar(cxTpNf)) <> "5" .Or. !xDespReal()
		Return .T.
	EndIf

	If Select("SF4") == 0 .And. !ChkFile("SF4", .F.)
		RestArea(axArea)
		Return .T.
	EndIf

	SF4->(dbSetOrder(1))

	For nxI := 1 To Len(axItens)

		If ValType(axItens[nxI]) <> "A"
			Loop
		EndIf

		nxPos := aScan(axItens[nxI], {|x| AllTrim(x[1]) == "D1_TES"})

		If nxPos == 0
			Loop
		EndIf

		cxTes := AllTrim(axItens[nxI][nxPos][2])

		If Empty(cxTes) .Or. aScan(axVist, {|x| x == cxTes}) > 0
			Loop
		EndIf

		AAdd(axVist, cxTes)

		If SF4->(MsSeek(xFilial("SF4") + PadR(cxTes, TamSX3("F4_CODIGO")[1]))) .And. SF4->F4_ESTOQUE <> "S"
			cxSin += IIf(Empty(cxSin), "", ", ") + cxTes
		EndIf

	Next nxI

	RestArea(axArea)

	If Empty(cxSin)
		Return .T.
	EndIf

	Aviso("Compra anticipada", ;
	      "Este despacho es REAL y en la FOB hay TES que NO mueven stock: " + cxSin + CRLF + CRLF + ;
	      "El despacho real es la mercaderia que llega: tiene que entrar al almacen " + ;
	      "y formar inventario y costo. Con esa TES el documento se generaria sin " + ;
	      "mover stock y el remito no tendria que entregar." + CRLF + CRLF + ;
	      "Corrija la TES de los items -la que propone el circuito es la de " + ;
	      "MV_XTESRE- y vuelva a generar.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xDespReal
Indica si el despacho en proceso es el REAL de un previsto. Mira primero la
variable de memoria, por la misma razon que xDespPrev.

@type static function
@return logical, .T. si el despacho es real
/*/
Static Function xDespReal()

	Local cxTip := ""

	If Select("DBA") == 0 .Or. DBA->(FieldPos("DBA_XTPDES")) == 0
		Return .F.
	EndIf

	If Type("M->DBA_XTPDES") == "C"
		cxTip := AllTrim(M->DBA_XTPDES)
	Else
		cxTip := AllTrim(DBA->DBA_XTPDES)
	EndIf

Return ( cxTip == "R" )
