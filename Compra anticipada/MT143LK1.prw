#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} MT143LK1
Carga sola la serie de las invoices del despacho previsto.

Punto de entrada de la validacion de linea de la GRILLA DE INVOICES del despacho
de importacion -MATA143.PRW:1541-. Es el hermano de MT143LK2, que hace lo mismo
con la grilla de ITEMS.

QUE RESUELVE
Las series del circuito se venian tipeando a mano en cada invoice y era el
pendiente mas molesto del desarrollo. La regla es simple y no necesitaba que
nadie la recordara:

   invoice FOB -DBB_TIPONF = '5'-  ->  serie de MV_XSERCF   (default CF)
   cualquier otra invoice          ->  serie de MV_XSERFP   (default FP)

"Cualquier otra" es a proposito: flete, seguro, CIF, gastos y DUA son todos
gastos del previsto y todos van a la misma serie. No hay motivo para separarlos
y separarlos obligaria a mantener una lista de tipos que se desactualiza.

SOLO EN EL PREVISTO
El despacho REAL no se toca. Sus invoices llevan la serie real del proveedor, y
ademas U_DESPREAL le copia la serie del previsto al generarlo justamente para
que nada quede vacio: si este punto de entrada tambien actuara sobre el real,
volveria a escribirle CF o FP encima cada vez que alguien entrara a corregirla.

SE SUGIERE, NO SE FUERZA
Si la linea ya tiene una serie cargada a mano se respeta. Solo se completa la
que esta vacia, y se avisa UNA sola vez por sesion. En un despacho previsto la
propuesta sale del tipo de invoice, pero el usuario puede poner otra.

Y queda la red de seguridad: M143TODOK no deja generar el documento de entrada
si la serie quedo vacia. Con las dos cosas, el caso normal no molesta a nadie y
el caso raro no pasa silencioso.

El estandar toma el retorno verificando el tipo -si no es logico asume .T.-,
pero esta funcion devuelve SIEMPRE un logico de todas formas.

@type user function
@author Etcheverry
@since 13/10/2026
@return logical, .T. para que la linea se acepte
/*/
User Function MT143LK1()

	Local cxSerie := ""
	Local nxPosSe := 0
	Local nxPosTp := 0

	If Type("aCols") <> "A" .Or. Type("aHeader") <> "A" .Or. Type("n") <> "N"
		Return .T.
	EndIf

	If !xEsPrev()
		Return .T.
	EndIf

	nxPosTp := xPosHdr("DBB_TIPONF")
	nxPosSe := xPosHdr("DBB_SERIE")

	//-- Sin uno de los dos campos en la grilla no hay nada que decidir ni donde
	//-- escribirlo.
	If nxPosTp == 0 .Or. nxPosSe == 0
		Return .T.
	EndIf

	If n > Len(aCols) .Or. ATail(aCols[n])
		Return .T.
	EndIf

	cxSerie := xSerieTp(aCols[n][nxPosTp])

	If Empty(cxSerie)
		Return .T.
	EndIf

	//-- Solo si esta VACIA. Si el usuario cargo una serie a mano se respeta: la
	//-- propuesta es una ayuda, no una imposicion. Cambiado el 20/10/2026.
	If Empty(aCols[n][nxPosSe])
		aCols[n][nxPosSe] := PadR(cxSerie, Len(aCols[n][nxPosSe]))
		xAvisAju()
	EndIf

Return .T.

/*/{Protheus.doc} xSerieTp
Devuelve la serie que le corresponde a un tipo de invoice.

@type static function
@param cxTipo, caracter, contenido de DBB_TIPONF
@return caracter, serie, o vacio si el tipo no vino
/*/
Static Function xSerieTp(cxTipo)

	Local cxRet := ""

	cxTipo := IIf(ValType(cxTipo) == "C", AllTrim(cxTipo), "")

	If Empty(cxTipo)
		Return ""
	EndIf

	If cxTipo == "5"
		cxRet := AllTrim(GetNewPar("MV_XSERCF", "CF"))
	Else
		cxRet := AllTrim(GetNewPar("MV_XSERFP", "FP"))
	EndIf

Return cxRet

/*/{Protheus.doc} xEsPrev
Indica si el despacho en proceso es el previsto.

Se mira primero la variable de memoria: en una INCLUSION el alias DBA sigue
apuntando al registro donde estaba el browse, no al que se esta creando. En
alteracion las dos fuentes coinciden, asi que mirar primero la memoria es
correcto en los dos momentos. Mismo criterio que MT143SD1 y MT143LK2.

@type static function
@return logical, .T. si el despacho es previsto
/*/
Static Function xEsPrev()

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

/*/{Protheus.doc} xAvisAju
Avisa que la serie se cargo sola, una sola vez por sesion.

Este punto de entrada corre en CADA linea de la grilla de invoices: repetir el
cartel en cada una seria insoportable. La variable estatica vive mientras dure
la sesion del usuario.

@type static function
@return nil
/*/
Static Function xAvisAju()

	Static lxAviso := .F.

	If lxAviso
		Return
	EndIf

	lxAviso := .T.

	Aviso("Compra anticipada", ;
	      "La serie de las invoices se carga sola en un despacho PREVISTO:" + ;
	      CRLF + CRLF + ;
	      "   FOB              serie " + AllTrim(GetNewPar("MV_XSERCF", "CF")) + CRLF + ;
	      "   gastos y demas   serie " + AllTrim(GetNewPar("MV_XSERFP", "FP")) + CRLF + CRLF + ;
	      "Puede poner otra a mano: la propuesta es solo una ayuda. Los valores salen de " + ;
	      "MV_XSERFP. En el despacho real la serie no se toca.", {"Ok"}, 2)

Return

/*/{Protheus.doc} xPosHdr
Devuelve la posicion de un campo en el aHeader de la grilla.

@type static function
@param cxCampo, caracter, nombre del campo
@return numeric, posicion, o cero si no esta
/*/
Static Function xPosHdr(cxCampo)
Return aScan(aHeader, {|x| AllTrim(x[2]) == cxCampo})
