#INCLUDE "PROTHEUS.CH"

Static lxAvisado := .F.
Static lxAjuste  := .F.
Static lxAvTes   := .F.

/*/{Protheus.doc} MT143LK2
Punto de entrada de MATA143 en la validacion de linea de los items de la
invoice.

COMPRA ANTICIPADA: el almacen del circuito, el del parametro MV_XALMCA, es
EXCLUSIVO. Este punto de entrada hace cumplir las dos mitades de esa regla:

  despacho DEL circuito   -> se le fuerza el almacen del circuito
  despacho FUERA del circuito -> no puede usar el almacen del circuito

Del circuito son el PREVISTO y el REAL que salio de un previsto. Un despacho
Normal, o un Real sin vinculo, estan fuera.

Por que forzar y no solo validar: el estandar propone el almacen del producto
-A143Produto toma B1_LOCPAD cuando el campo viene vacio, MATA143.PRW:3709-, asi
que si no se lo pisa cada producto entra al almacen que tenga configurado y la
mercaderia anticipada queda repartida. Esta es la ultima validacion que corre
antes de que la linea quede aceptada, de modo que el valor llega al DBC.

Al confirmar el despacho el estandar recorre TODAS las lineas llamando a esta
validacion (M143TudOk, MATA143.PRW:1601), asi que tambien quedan alcanzadas las
que entraron de golpe desde la purchase order con F5 o F6.

@type user function
@author Etcheverry
@since 11/10/2026
@return logical, .T. si la linea se acepta
/*/
User Function MT143LK2()

	Local cxAlm := ""
	Local nxPos := 0

	cxAlm := AllTrim(GetNewPar("MV_XALMCA", ""))

	If Empty(cxAlm)
		Return .T.
	EndIf

	//-- Defensivo: el estandar llama este PE desde dentro de la GetDados, pero
	//-- si alguna vez cambiara el contexto, mejor no tocar nada que reventar.
	If Type("aHeader") <> "A" .Or. Type("aCols") <> "A" .Or. Type("n") <> "N"
		Return .T.
	EndIf

	nxPos := aScan(aHeader, {|x| AllTrim(x[2]) == "DBC_LOCAL"})

	If nxPos == 0 .Or. n <= 0 .Or. n > Len(aCols)
		Return .T.
	EndIf

	If xEnCirc()

		If xAlmOk(cxAlm) .And. AllTrim(aCols[n][nxPos]) <> cxAlm
			aCols[n][nxPos] := PadR(cxAlm, Len(aCols[n][nxPos]))
			xAvisAju(cxAlm)
		EndIf

	ElseIf AllTrim(aCols[n][nxPos]) == cxAlm

		Aviso("Compra anticipada", ;
		      "El almacen " + cxAlm + " es exclusivo de compra anticipada." + CRLF + CRLF + ;
		      "Este despacho no es un despacho previsto ni el real de uno, asi que sus " + ;
		      "items tienen que entrar a otro almacen.", {"Ok"}, 1)
		Return .F.

	EndIf

	If !xPonTes()
		Return .F.
	EndIf

Return .T.

/*/{Protheus.doc} xEnCirc
Indica si el despacho en proceso pertenece al circuito de compra anticipada.

Son del circuito el PREVISTO y el REAL que salio de un previsto. Un Real sin
vinculo no cuenta: o es un dato viejo, o alguien lo marco a mano.

POR QUE SE MIRA PRIMERO LA VARIABLE DE MEMORIA (11/10/2026)
Durante una INCLUSION el alias DBA sigue apuntando al registro donde estaba el
browse, no al que se esta creando: leer DBA->DBA_XTPDES devolveria el tipo de
OTRO despacho. El valor que el usuario esta cargando vive en M->DBA_XTPDES. En
alteracion y en la generacion de documentos las dos fuentes coinciden, asi que
mirar primero la memoria es correcto en los tres momentos.

@type static function
@return logical, .T. si el despacho es del circuito
/*/
Static Function xEnCirc()

	Local cxTip := ""
	Local cxVnc := ""

	If DBA->(FieldPos("DBA_XTPDES")) == 0
		Return .F.
	EndIf

	If Type("M->DBA_XTPDES") == "C"
		cxTip := AllTrim(M->DBA_XTPDES)
	Else
		cxTip := AllTrim(DBA->DBA_XTPDES)
	EndIf

	If cxTip == "P"
		Return .T.
	EndIf

	If cxTip == "R" .And. DBA->(FieldPos("DBA_XDESPV")) > 0

		If Type("M->DBA_XDESPV") == "C"
			cxVnc := AllTrim(M->DBA_XDESPV)
		Else
			cxVnc := AllTrim(DBA->DBA_XDESPV)
		EndIf

		Return !Empty(cxVnc)

	EndIf

Return .F.

/*/{Protheus.doc} xAlmOk
Verifica que el almacen del parametro exista.

Avisa UNA sola vez por sesion: este PE corre por cada linea del grid, y repetir
el mismo cartel en cada item seria insoportable. Si el almacen no existe no se
fuerza nada, para no dejar los items con un codigo invalido que recien fallaria
al generar los documentos, lejos de la causa.

@type static function
@param cxAlm, caracter, almacen a verificar
@return logical, .T. si existe y se puede usar
/*/
Static Function xAlmOk(cxAlm)

	Local axArea := GetArea()
	Local lxRet  := .T.

	//-- Si la NNR no esta en el ambiente, no hay contra que validar.
	If Select("NNR") == 0 .And. !ChkFile("NNR", .F.)
		Return .T.
	EndIf

	NNR->(dbSetOrder(1)) //-- NNR_FILIAL + NNR_CODIGO

	If !NNR->(MsSeek(xFilial("NNR") + PadR(cxAlm, TamSX3("NNR_CODIGO")[1])))
		lxRet := .F.
		If !lxAvisado
			lxAvisado := .T.
			Aviso("Compra anticipada", ;
			      "El almacen " + cxAlm + " del parametro MV_XALMCA no existe." + CRLF + CRLF + ;
			      "Los items van a quedar con el almacen que proponga el producto. " + ;
			      "Corrija el parametro antes de seguir.", {"Ok"}, 2)
		EndIf
	EndIf

	RestArea(axArea)

Return lxRet

/*/{Protheus.doc} xAvisAju
Avisa, una sola vez por sesion, que el almacen de los items se ajusta solo.

Por que hace falta: el ajuste se hace sobre aCols en la validacion de linea y la
grilla no se repinta, asi que el usuario sigue viendo en pantalla el valor que
tipeo aunque lo que se grabe sea el del parametro. Sin este aviso parece que el
control no actuo.

Una sola vez por sesion y no por linea: al traer los items desde la purchase
order se ajustan todos de golpe, y un cartel por item seria insoportable.

@type static function
@param cxAlm, caracter, almacen del circuito
@return nil
/*/
Static Function xAvisAju(cxAlm)

	If !lxAjuste
		lxAjuste := .T.
		Aviso("Compra anticipada", ;
		      "En un despacho de compra anticipada los items van siempre al almacen " + ;
		      cxAlm + "." + CRLF + CRLF + ;
		      "El almacen se ajusta solo al salir de cada linea, aunque la grilla siga " + ;
		      "mostrando lo que se tipeo. Este aviso aparece una sola vez.", {"Ok"}, 2)
	EndIf

Return

/*/{Protheus.doc} xPonTes
Propone la TES del item en el despacho PREVISTO, y rechaza la que no sirve.

SUGIERE, NO IMPONE (cambiado el 20/10/2026)
Antes forzaba la TES del parametro siempre, y eso estaba mal: el usuario no
podia elegir otra aunque la suya fuera valida. Ahora:

   campo VACIO   ->  se completa con la del parametro, como ayuda
   campo CARGADO ->  se respeta, sea cual sea

Lo que NO es negociable es la condicion. Elegir la TES es del usuario; que esa
TES no mueva stock ni financiero es del circuito.

   FOB -DBB_TIPONF = '5'-  ->  MV_XTESCA   (default 025)
   cualquier otra invoice  ->  MV_XTESGA   (default 026)

Y RECHAZA EN EL MOMENTO
Si la TES de la linea mueve stock o genera financiero, la linea no se acepta.
Antes esto solo lo veia M143TODOK, al generar: el usuario cargaba el despacho
entero y recien ahi se enteraba. Avisar en la linea convierte un viaje perdido
en una correccion de dos segundos.

M143TODOK sigue estando, y no es redundante: cubre las lineas que entraron de
golpe desde la purchase order y cualquier cambio posterior que no pase por esta
validacion.

EN EL REAL, SOLO SE VALIDA LA FOB (03/11/2026)
En el despacho REAL la TES es la de verdad: no se sugiere nada -la de la FOB sale
de MV_XTESRE al copiarlo- pero en la FOB se rechaza una TES que NO mueva stock
(xTesReal). Es el espejo de la regla del previsto. Las invoices de gastos del
real quedan libres, porque algunas -DUA, impuestos- pueden usar TES sin stock.
Por eso hay un xEsPrev() y un xEsReal() propios ademas de xEnCirc(), que da
verdadero para los dos.

COMO SE SABE A QUE INVOICE PERTENECE EL ITEM
En este punto de entrada conviven las dos grillas: aCols/aHeader son los ITEMS
-DBC- y aCols1/aHeader1 son las INVOICES -DBB-. El item apunta a su invoice por
DBC_ITDOC, que se compara contra DBB_ITEM. Es el mismo enlace que usa el
estandar unas lineas mas arriba, en MATA143.PRW:1657-1660.

@type static function
@return logical, .T. si la linea se acepta
/*/
Static Function xPonTes()

	Local cxTes  := ""
	Local nxIt   := 0
	Local nxItDo := 0
	Local nxItIn := 0
	Local nxPos  := 0
	Local nxTpNf := 0

	//-- Despacho REAL: solo se valida la FOB, que tiene que mover stock.
	If xEsReal()
		Return xTesReal()
	EndIf

	If !xEsPrev()
		Return .T.
	EndIf

	nxPos := aScan(aHeader, {|x| AllTrim(x[2]) == "DBC_TES"})

	If nxPos == 0
		Return .T.
	EndIf

	//-- Si el campo ya tiene algo, se respeta: solo hay que validarlo.
	If Empty(aCols[n][nxPos])

		//-- Sin las dos grillas no se puede saber de que invoice es el item.
		If Type("aCols1") <> "A" .Or. Type("aHeader1") <> "A"
			Return .T.
		EndIf

		nxItDo := aScan(aHeader , {|x| AllTrim(x[2]) == "DBC_ITDOC" })
		nxItIn := aScan(aHeader1, {|x| AllTrim(x[2]) == "DBB_ITEM"  })
		nxTpNf := aScan(aHeader1, {|x| AllTrim(x[2]) == "DBB_TIPONF"})

		If nxItDo > 0 .And. nxItIn > 0 .And. nxTpNf > 0

			nxIt := aScan(aCols1, {|x| AllTrim(x[nxItIn]) == AllTrim(aCols[n][nxItDo])})

			If nxIt > 0

				If AllTrim(aCols1[nxIt][nxTpNf]) == "5"
					cxTes := AllTrim(GetNewPar("MV_XTESCA", "025"))
				Else
					cxTes := AllTrim(GetNewPar("MV_XTESGA", "026"))
				EndIf

				If !Empty(cxTes)
					aCols[n][nxPos] := PadR(cxTes, Len(aCols[n][nxPos]))
					xAvisTes()
				EndIf

			EndIf

		EndIf

	EndIf

Return xTesOk(AllTrim(aCols[n][nxPos]))

/*/{Protheus.doc} xTesOk
Verifica que una TES sirva para un despacho previsto.

Las dos condiciones son por motivos distintos y por eso el mensaje las separa:
si moviera stock, la importacion prevista empezaria a formar inventario y costo
real; si generara duplicata, quedaria una cuenta por pagar por una compra que
todavia no ocurrio.

Una TES que no existe en la SF4 no se juzga aca: de eso se encarga el X3_VALID
del propio campo.

@type static function
@param cxTes, caracter, codigo de la TES
@return logical, .T. si la TES sirve
/*/
Static Function xTesOk(cxTes)

	Local axArea := GetArea()
	Local cxMal  := ""

	If Empty(cxTes)
		Return .T.
	EndIf

	If Select("SF4") == 0 .And. !ChkFile("SF4", .F.)
		RestArea(axArea)
		Return .T.
	EndIf

	SF4->(dbSetOrder(1))

	If !SF4->(MsSeek(xFilial("SF4") + PadR(cxTes, TamSX3("F4_CODIGO")[1])))
		RestArea(axArea)
		Return .T.
	EndIf

	If SF4->F4_ESTOQUE == "S"
		cxMal += "   - mueve STOCK" + CRLF
	EndIf

	If SF4->(FieldPos("F4_DUPLIC")) > 0 .And. SF4->F4_DUPLIC == "S"
		cxMal += "   - genera FINANCIERO (duplicata)" + CRLF
	EndIf

	RestArea(axArea)

	If Empty(cxMal)
		Return .T.
	EndIf

	Aviso("Compra anticipada", ;
	      "La TES " + cxTes + " no sirve para un despacho PREVISTO:" + CRLF + CRLF + ;
	      cxMal + CRLF + ;
	      "El previsto registra el costo estimado, no la mercaderia: no puede formar " + ;
	      "inventario ni dejar una cuenta por pagar por una compra que todavia no " + ;
	      "ocurrio." + CRLF + CRLF + ;
	      "Puede usar cualquier otra TES que no haga ninguna de las dos cosas. Si deja " + ;
	      "el campo vacio, el sistema propone la del parametro.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xEsPrev
Indica si el despacho en proceso es el PREVISTO.

No alcanza con xEnCirc(), que tambien da verdadero para el REAL vinculado: la
TES del real es la de verdad y tiene que mover stock.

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

/*/{Protheus.doc} xAvisTes
Avisa que la TES se propuso sola, una sola vez por sesion.

Este punto de entrada corre en cada linea del grid: repetir el cartel en cada
item seria insoportable.

@type static function
@return nil
/*/
Static Function xAvisTes()

	If lxAvTes
		Return
	EndIf

	lxAvTes := .T.

	Aviso("Compra anticipada", ;
	      "En un despacho PREVISTO, si deja la TES vacia el sistema propone:" + CRLF + CRLF + ;
	      "   FOB              TES " + AllTrim(GetNewPar("MV_XTESCA", "025")) + CRLF + ;
	      "   gastos y demas   TES " + AllTrim(GetNewPar("MV_XTESGA", "026")) + CRLF + CRLF + ;
	      "Puede poner otra a mano: la propuesta es solo una ayuda. Lo que si se " + ;
	      "controla, sea cual sea, es que no mueva stock ni genere financiero." + CRLF + CRLF + ;
	      "Los valores propuestos salen de MV_XTESCA y MV_XTESGA. En el despacho real " + ;
	      "la TES no se toca: sale de MV_XTESRE.", {"Ok"}, 2)

Return

/*/{Protheus.doc} xEsReal
Indica si el despacho en proceso es el REAL de un previsto. Mira primero la
variable de memoria, por la misma razon que xEsPrev.

@type static function
@return logical, .T. si el despacho es real
/*/
Static Function xEsReal()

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

/*/{Protheus.doc} xTesReal
En el despacho REAL, rechaza la linea si es de la FOB y su TES NO mueve stock.

El tipo de invoice del item se obtiene igual que en xPonTes: el item apunta a
su invoice por DBC_ITDOC contra DBB_ITEM. Una TES vacia o que no existe no se
juzga aca: la vacia la completa el usuario y la inexistente la rechaza el
X3_VALID del campo. M143TODOK lo vuelve a controlar al generar.

@type static function
@return logical, .T. si la linea se acepta
/*/
Static Function xTesReal()

	Local axArea := GetArea()
	Local cxTes  := ""
	Local lxRet  := .T.
	Local nxIt   := 0
	Local nxItDo := 0
	Local nxItIn := 0
	Local nxPos  := 0
	Local nxTpNf := 0

	nxPos := aScan(aHeader, {|x| AllTrim(x[2]) == "DBC_TES"})

	If nxPos == 0 .Or. Type("aCols1") <> "A" .Or. Type("aHeader1") <> "A"
		Return .T.
	EndIf

	cxTes := AllTrim(aCols[n][nxPos])

	If Empty(cxTes)
		Return .T.
	EndIf

	nxItDo := aScan(aHeader , {|x| AllTrim(x[2]) == "DBC_ITDOC" })
	nxItIn := aScan(aHeader1, {|x| AllTrim(x[2]) == "DBB_ITEM"  })
	nxTpNf := aScan(aHeader1, {|x| AllTrim(x[2]) == "DBB_TIPONF"})

	If nxItDo == 0 .Or. nxItIn == 0 .Or. nxTpNf == 0
		Return .T.
	EndIf

	nxIt := aScan(aCols1, {|x| AllTrim(x[nxItIn]) == AllTrim(aCols[n][nxItDo])})

	If nxIt == 0 .Or. AllTrim(aCols1[nxIt][nxTpNf]) <> "5"
		Return .T.
	EndIf

	If Select("SF4") == 0 .And. !ChkFile("SF4", .F.)
		RestArea(axArea)
		Return .T.
	EndIf

	SF4->(dbSetOrder(1))

	If SF4->(MsSeek(xFilial("SF4") + PadR(cxTes, TamSX3("F4_CODIGO")[1]))) .And. SF4->F4_ESTOQUE <> "S"
		lxRet := .F.
	EndIf

	RestArea(axArea)

	If !lxRet
		Aviso("Compra anticipada", ;
		      "La TES " + cxTes + " no sirve para la FOB de un despacho REAL: no mueve stock." + CRLF + CRLF + ;
		      "El despacho real es la mercaderia que llega: tiene que entrar al almacen " + ;
		      "y formar inventario y costo." + CRLF + CRLF + ;
		      "Use una TES que mueva stock. La que propone el circuito es la de " + ;
		      "MV_XTESRE.", {"Ok"}, 1)
	EndIf

Return lxRet
