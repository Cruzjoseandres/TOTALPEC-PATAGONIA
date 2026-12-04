#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} CAVLDPV
El control de compra anticipada en el pedido de venta.

Tres funciones, cada una para un punto de entrada del pedido. Ninguna es un
punto de entrada en si misma: los puntos de entrada del pedido de venta ya
estan ocupados en TOTALPEC, asi que estas funciones se llaman desde ellos. El
detalle de donde va cada llamada esta en CPAN_PEDIDO.md.

   U_CAVLDPV()   desde MTA410     valida antes de grabar
   U_CAGRVVF()   desde MTA410T    escribe las filas VF despues de grabar
   U_CABORVF()   desde MA410DEL   borra las filas VF al excluir el pedido

COMO SE RECONOCE UN PEDIDO DE COMPRA ANTICIPADA
Por **C5_XTPED == '2'**, el valor "Venta con Entrega Futura" del combo del campo.

HASTA EL 04/11/2026 ERA EL 3 ("Compra Anticipada"). El combo paso a tener dos
opciones, 1=Normal y 2=Venta con Entrega Futura (lo deja asi U_INSCANT): la
vieja "2=Venta futura" se trataba igual que Normal en todo el sistema. Los
fuentes del circuito anterior que todavia comparan contra el 3 quedan inertes.

Ese valor venia del circuito anterior de compra anticipada -el del almacen con
stock ficticio, lote en la SB8 y costo preliminar en B8_XCUSCOM-, que nunca se
llego a usar y se retira. El campo y su disparador se reusan; el combo se redefinio (ver arriba).
Lo que hay que retirar con el, porque esta escrito contra el mismo valor '3' y
bloquearia este circuito, esta listado en CPAN_RETIRO.md.

EL ALMACEN NO ES EL DISCRIMINADOR, ES UNA CONSECUENCIA
El tipo de pedido manda. El almacen de MV_XALMCA se **exige**: si el pedido es
de compra anticipada, TODOS sus items tienen que vender de ese almacen. Y al
revez, nadie que no sea de compra anticipada puede vender de ahi. Son las dos
mitades de la misma regla y las dos se validan.

No se permite mezclar. Un pedido es o no es de compra anticipada; media venta
anticipada y media venta comun en el mismo pedido no tiene sentido de negocio y
dejaria el saldo de ZY1 dependiendo de linea por linea.

EL SEGUNDO PEDIDO SOLO SE CONTROLA EL ALMACEN
La venta anticipada usa el flujo estandar de entrega futura, en dos pedidos: el
primero compromete la mercaderia y el segundo, el remito, la entrega cuando ya
llego. El saldo se consume al grabar el primero, asi que el segundo NO valida
saldo ni escribe filas.

Pero si se le controla el ALMACEN, porque es el pedido que saca el stock de
verdad. La regla de la MIT044 -"el segundo pedido hereda el almacen del primero
y ese almacen no se puede cambiar"- se cumple en dos mitades:

   que herede el correcto      xVldDepDes() sobre el primer pedido, porque de
                               C5_XDEPDES sale el almacen que A468RMFUT le pone
                               a los items del remito
   que no lo cambien despues   xVldAlm() aplicada al remito

Se reconoce por DOS vias, y las dos hacen falta -ver xEsRemit().

NO HAY FILA DE CIERRE, Y NO HACE FALTA
ZY1 y el stock real convergen solos, porque cuentan los mismos dos hechos en
momentos distintos:

   previsto genera CF   ZY1 +1000    stock     0   (TES sin stock)
   ventas VF            ZY1  -800    stock     0
   llega el real        ZY1   200    stock +1000
   remitos entregan     ZY1   200    stock   200

Y como el almacen de MV_XALMCA es exclusivo en las dos direcciones, nada entra
ni sale de ahi por fuera del circuito, asi que la igualdad se mantiene.

Una fila de cierre que consumiera el remanente seria danina: dejaria ZY1 en cero
con mercaderia real en el almacen que despues nadie podria vender, porque la
validacion pediria saldo y no habria.

El unico supuesto es que la cantidad del previsto sea la real -definicion del
usuario: en el previsto la cantidad es real y lo previsto son los costos-. Si un
despacho llegara de menos, ZY1 permitiria vender la diferencia; eso lo detecta el
reporte comparativo y lo corrige U_RECZY1, no una fila de cierre.

@type user function
@author Etcheverry
@since 12/10/2026
/*/

/*/{Protheus.doc} U_CAVLDPV
Valida el pedido de compra anticipada. Se llama desde MTA410.

Devuelve .F. para que el pedido no se grabe. Como MTA410 es el TudoOk del
pedido -MATV410A.prw:618 toma su retorno-, la llamada tiene que ir ANTES del
resto de las validaciones, para que el usuario reciba el mensaje que explica el
problema y no uno generico.

Valida, en este orden: que sea de entrega futura, que todos los items vendan del
almacen del circuito, y que la cantidad no supere el saldo previsto. Y a
cualquier pedido que NO sea de compra anticipada le prohibe el almacen.

@type user function
@return logical, .T. si el pedido se puede grabar
/*/
User Function CAVLDPV()

	Local axArea  := GetArea()
	Local axProd  := {}
	Local cxAlm   := ""
	Local cxMsg   := ""
	Local lxRet   := .T.
	Local nxI     := 0
	Local nxSaldo := 0

	If !xActivo()
		Return .T.
	EndIf

	cxAlm := xAlmCir()

	If Empty(cxAlm)
		Return .T.
	EndIf

	//-- El pedido que NO es de compra anticipada no puede tocar el almacen del
	//-- circuito. Es la mitad defensiva de la regla: sin esto, la mercaderia
	//-- anticipada podria salir por una via que no pasa por el control del saldo.
	If !xEsCAnt()
		If xUsaAlm(cxAlm)
			RestArea(axArea)
			Return xAvisAjen(cxAlm)
		EndIf
		RestArea(axArea)
		Return .T.
	EndIf

	//-- De aca para abajo el pedido ES de compra anticipada.

	//-- El remito NO valida saldo ni escribe filas: la mercaderia que entrega ya
	//-- quedo comprometida en el primer pedido. Pero el ALMACEN si se controla,
	//-- porque es el pedido que saca el stock de verdad: si apuntara a otro, la
	//-- mercaderia saldria de un lugar equivocado y el almacen del circuito
	//-- quedaria con existencia que nadie descargo.
	If xEsRemit()
		lxRet := xVldAlm(cxAlm)
		RestArea(axArea)
		Return lxRet
	EndIf

	If !xVldDocGe()
		RestArea(axArea)
		Return .F.
	EndIf

	If !xVldAlm(cxAlm)
		RestArea(axArea)
		Return .F.
	EndIf

	If !xVldDepDes(cxAlm)
		RestArea(axArea)
		Return .F.
	EndIf

	//-- Cantidades juntadas por producto: el mismo producto puede venir en
	//-- varias lineas del pedido y lo que compite contra el saldo es la suma,
	//-- no cada linea por separado.
	axProd := xJuntaPr()

	For nxI := 1 To Len(axProd)

		//-- Se excluyen las filas VF de este mismo pedido. Sin eso, volver a
		//-- grabar un pedido que ya consumio su saldo se rechazaria a si mismo.
		nxSaldo := U_CASALDO(axProd[nxI][1], xNumPed())

		If axProd[nxI][2] > nxSaldo
			cxMsg += "Producto " + AllTrim(axProd[nxI][1]) + ;
			         "   pedido " + xNum(axProd[nxI][2]) + ;
			         "   disponible " + xNum(nxSaldo) + CRLF
		EndIf

	Next nxI

	If !Empty(cxMsg)
		lxRet := .F.
		Aviso("Compra anticipada", ;
		      "La cantidad supera el saldo previsto:" + CRLF + CRLF + ;
		      cxMsg + CRLF + ;
		      "El saldo sale de la tabla ZY1: es lo que viene en las importaciones " + ;
		      "previstas menos lo ya comprometido en otros pedidos. Si el saldo no " + ;
		      "coincide con lo que se espera, se reconstruye con la rutina de " + ;
		      "recomposicion antes de forzar la venta.", {"Ok"}, 1)
	EndIf

	RestArea(axArea)

Return lxRet

/*/{Protheus.doc} U_CAGRVVF
Escribe las filas VF del pedido en ZY1. Se llama desde MTA410T.

MTA410T corre una sola vez por pedido y despues de grabar: en MATN410.prw el
loop de los items cierra en la linea 1547 y el punto de entrada esta en la 1574,
ya pasados MaAvalSC5 y el ConfirmSX8 de la inclusion. Por eso las filas se leen
de la SC6 ya grabada y no de aCols: lo que queda registrado en ZY1 es lo que
realmente se guardo.

Es idempotente: primero borra las filas VF del pedido y despues las vuelve a
escribir. Asi la modificacion de un pedido no duplica filas, y si se le saco una
linea, la fila que sobraba desaparece.

@type user function
@return nil
/*/
User Function CAGRVVF()

	Local axArea := GetArea()
	Local cxPed  := ""

	If !xActivo()
		Return
	EndIf

	//-- El remito entrega mercaderia ya comprometida: no vuelve a tocar ZY1.
	If xEsRemit()
		Return
	EndIf

	If !xHayZY1()
		Return
	EndIf

	If Select("SC5") == 0 .Or. SC5->(Eof())
		Return
	EndIf

	cxPed := SC5->C5_NUM

	If Empty(cxPed)
		Return
	EndIf

	//-- Se borra siempre, incluso si el pedido dejo de ser de compra anticipada:
	//-- si alguien le cambio el tipo, las filas que habia tienen que irse.
	Begin Transaction

		xBorrVF(cxPed)

		If xEsCAnt()
			xGrabVF(cxPed)
		EndIf

	End Transaction

	RestArea(axArea)

Return

/*/{Protheus.doc} U_CABORVF
Borra las filas VF del pedido. Se llama desde MA410DEL, al excluir.

Hace falta un punto de entrada propio para la exclusion porque MTA410T NO corre
en ese caso: MATN410.prw:1574 lo condiciona a nOpcao <> 3, y 3 es la exclusion.
Sin esto, borrar un pedido dejaria sus filas VF vivas y el saldo quedaria
consumido por un pedido que ya no existe.

MA410DEL corre dentro del loop de los items, asi que puede llamarse varias veces
por pedido. El borrado va por numero de pedido y no por item justamente por eso:
la primera llamada se lleva todas las filas y las siguientes no encuentran nada.
Tambien evita depender de que la SC6 este posicionada en el item que se borra.

No se pregunta si el pedido es de compra anticipada: si tiene filas VF, se van.
Un pedido al que le cambiaron el tipo antes de borrarlo tiene que quedar limpio
igual.

@type user function
@return nil
/*/
User Function CABORVF()

	Local axArea := GetArea()
	Local cxPed  := ""

	If !xActivo() .Or. !xHayZY1()
		Return
	EndIf

	If Select("SC5") == 0 .Or. SC5->(Eof())
		Return
	EndIf

	cxPed := SC5->C5_NUM

	If Empty(cxPed)
		Return
	EndIf

	Begin Transaction
		xBorrVF(cxPed)
	End Transaction

	RestArea(axArea)

Return

/*/{Protheus.doc} xEsCAnt
Indica si el pedido es de compra anticipada.

Se mira primero la variable de memoria: en una inclusion el alias SC5 todavia
apunta al registro donde estaba el browse, no al que se esta cargando. En
alteracion y despues de grabar las dos fuentes coinciden, asi que mirar primero
la memoria es correcto en los tres momentos.

@type static function
@return logical, .T. si C5_XTPED vale 2
/*/
Static Function xEsCAnt()

	Local cxTip := ""

	If Select("SC5") == 0 .Or. SC5->(FieldPos("C5_XTPED")) == 0
		Return .F.
	EndIf

	If Type("M->C5_XTPED") == "C"
		cxTip := AllTrim(M->C5_XTPED)
	Else
		cxTip := AllTrim(SC5->C5_XTPED)
	EndIf

Return ( cxTip == "2" )

/*/{Protheus.doc} xJuntaPr
Junta las cantidades por producto de las lineas vivas del pedido.

@type static function
@return array, {{ producto, cantidad }, ...}
/*/
Static Function xJuntaPr()

	Local axRet  := {}
	Local cxProd := ""
	Local nxI    := 0
	Local nxPos  := 0
	Local nxCant := 0
	Local nxProd := 0
	Local nxQtd  := 0

	If Type("aCols") <> "A" .Or. Type("aHeader") <> "A"
		Return axRet
	EndIf

	nxProd := xPosHdr("C6_PRODUTO")
	nxQtd  := xPosHdr("C6_QTDVEN")

	If nxProd == 0 .Or. nxQtd == 0
		Return axRet
	EndIf

	For nxI := 1 To Len(aCols)

		//-- ATail de la linea es la marca de borrado de la getdados.
		If ATail(aCols[nxI])
			Loop
		EndIf

		cxProd := aCols[nxI][nxProd]
		nxCant := aCols[nxI][nxQtd]

		If Empty(cxProd) .Or. nxCant <= 0
			Loop
		EndIf

		nxPos := aScan(axRet, {|x| x[1] == cxProd})

		If nxPos > 0
			axRet[nxPos][2] += nxCant
		Else
			AAdd(axRet, {cxProd, nxCant})
		EndIf

	Next nxI

Return axRet

/*/{Protheus.doc} xUsaAlm
Indica si alguna linea viva del pedido vende del almacen indicado.

@type static function
@param cxAlm, caracter, almacen a buscar
@return logical, .T. si alguna linea lo usa
/*/
Static Function xUsaAlm(cxAlm)

	Local lxRet := .F.
	Local nxI   := 0
	Local nxLoc := 0

	If Type("aCols") <> "A" .Or. Type("aHeader") <> "A"
		Return .F.
	EndIf

	nxLoc := xPosHdr("C6_LOCAL")

	If nxLoc == 0
		Return .F.
	EndIf

	For nxI := 1 To Len(aCols)
		If !ATail(aCols[nxI]) .And. AllTrim(aCols[nxI][nxLoc]) == cxAlm
			lxRet := .T.
			Exit
		EndIf
	Next nxI

Return lxRet

/*/{Protheus.doc} xVldAlm
Exige que TODOS los items del pedido vendan del almacen del circuito.

@type static function
@param cxAlm, caracter, almacen del circuito
@return logical, .T. si el pedido puede seguir
/*/
Static Function xVldAlm(cxAlm)

	Local cxMal := ""
	Local cxLoc := ""
	Local nxI   := 0
	Local nxLoc := 0

	If Type("aCols") <> "A" .Or. Type("aHeader") <> "A"
		Return .T.
	EndIf

	nxLoc := xPosHdr("C6_LOCAL")

	If nxLoc == 0
		Return .T.
	EndIf

	For nxI := 1 To Len(aCols)

		If ATail(aCols[nxI])
			Loop
		EndIf

		cxLoc := AllTrim(aCols[nxI][nxLoc])

		If cxLoc <> cxAlm .And. !(cxLoc $ cxMal)
			cxMal += IIf(Empty(cxMal), "", ", ") + IIf(Empty(cxLoc), "(vacio)", cxLoc)
		EndIf

	Next nxI

	If Empty(cxMal)
		Return .T.
	EndIf

	Aviso("Compra anticipada", ;
	      "Este pedido es de COMPRA ANTICIPADA, asi que todos sus items tienen que " + ;
	      "vender del almacen " + cxAlm + "." + CRLF + CRLF + ;
	      "Hay items en: " + cxMal + CRLF + CRLF + ;
	      "El saldo de la compra anticipada se lleva por ese almacen. Corrija los " + ;
	      "items, o cambie el tipo de venta del pedido si no es una venta " + ;
	      "anticipada.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xVldDepDes
Exige que el deposito DESTINO del pedido sea el almacen del circuito.

ES LO QUE HACE QUE EL SEGUNDO PEDIDO HEREDE EL ALMACEN
A468RMFUT arma el remito copiando la cabecera del primer pedido y les pone a sus
items el almacen de C5_XDEPDES -A468RMFUT.PRW:78-. O sea que el almacen del que
va a salir la mercaderia NO lo decide el remito: lo decide este campo en el
primer pedido.

Si C5_XDEPDES apuntara a otro almacen, el remito sacaria stock de un lugar donde
la mercaderia anticipada no esta, y el almacen del circuito quedaria con
existencia que nadie descarga. Por eso se exige aca, en el unico momento en que
todavia se puede corregir.

La MIT044 lo dice como "el segundo pedido hereda el almacen del primero y ese
almacen no se puede cambiar": esta validacion es la primera mitad -que herede el
correcto- y xVldAlm aplicada al remito es la segunda -que no lo cambien despues-.

Si el campo no existe en el ambiente no se valida nada: no todos los TOTALPEC
tienen C5_XDEPDES.

@type static function
@param cxAlm, caracter, almacen del circuito
@return logical, .T. si el pedido puede seguir
/*/
Static Function xVldDepDes(cxAlm)

	Local cxDep := ""

	If Select("SC5") == 0 .Or. SC5->(FieldPos("C5_XDEPDES")) == 0
		Return .T.
	EndIf

	If Type("M->C5_XDEPDES") == "C"
		cxDep := AllTrim(M->C5_XDEPDES)
	Else
		cxDep := AllTrim(SC5->C5_XDEPDES)
	EndIf

	If cxDep == cxAlm
		Return .T.
	EndIf

	Aviso("Compra anticipada", ;
	      "El deposito destino del pedido tiene que ser " + cxAlm + "." + CRLF + CRLF + ;
	      "Hoy dice: " + IIf(Empty(cxDep), "(vacio)", cxDep) + CRLF + CRLF + ;
	      "De ese campo sale el almacen del SEGUNDO pedido, el remito que entrega " + ;
	      "la mercaderia cuando llega. Si apunta a otro lado, el remito va a sacar " + ;
	      "stock de un almacen donde la mercaderia anticipada no esta.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xAvisAjen
Rechaza un pedido ajeno al circuito que intenta vender del almacen del circuito.

@type static function
@param cxAlm, caracter, almacen del circuito
@return logical, siempre .F.
/*/
Static Function xAvisAjen(cxAlm)

	Aviso("Compra anticipada", ;
	      "El almacen " + cxAlm + " es exclusivo de la compra anticipada y este " + ;
	      "pedido no es de ese tipo." + CRLF + CRLF + ;
	      "La mercaderia anticipada no puede salir por una via que no pase por el " + ;
	      "control del saldo. Ponga el tipo de venta en Compra Anticipada, o venda " + ;
	      "de otro almacen.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xVldDocGe
Exige que el pedido sea de entrega futura.

La mercaderia todavia no llego, asi que el unico pedido valido es el que
compromete sin entregar. La entrega va despues, con el segundo pedido.

@type static function
@return logical, .T. si el pedido puede seguir
/*/
Static Function xVldDocGe()

	//-- El remito ('2') no llega hasta aca: xEsRemit() lo ataja antes. Lo que
	//-- se rechaza en la practica es la factura directa ('1') y el campo vacio.
	If xDocGer() == "3"
		Return .T.
	EndIf

	Aviso("Compra anticipada", ;
	      "Un pedido de compra anticipada tiene que generar ENTREGA FUTURA." + ;
	      CRLF + CRLF + ;
	      "La mercaderia todavia no llego: el pedido compromete la cantidad ahora " + ;
	      "y se entrega despues, con el segundo pedido. Cambie el documento a " + ;
	      "generar a entrega futura.", {"Ok"}, 1)

Return .F.

/*/{Protheus.doc} xGrabVF
Escribe una fila VF por cada item del pedido.

La fila lleva la cantidad EN NEGATIVO: el saldo de ZY1 es la suma de las filas,
no una resta entre tipos.

ZY1_VALOR lleva el valor de la VENTA, no el costo. En las filas CF y FP el valor
es lo que se paga y en las VF es lo que se cobra: cada fila registra el importe
de su propio movimiento. El costo de la venta va aparte, en ZY1_CUSTUN, y por
eso el motor de costo suma solo las filas CF y FP.

ZY1_CUSTUN congela el costo previsto del momento. Es el unico lugar donde ese
numero queda: cuando se grabe la fila todavia no existe la SD2, y cuando exista,
D2_CUSTO1 va a traer el costo real del almacen, que es otra cosa. Comparar los
dos es la comparacion entre lo previsto y lo real.

ZY1_DOCORI queda vacio a proposito. Una venta no sale de un despacho en
particular: consume saldo del producto, que puede venir de varias importaciones
previstas. Atarla a una sola seria inventar un dato.

@type static function
@param cxPed, caracter, numero del pedido
@return numeric, cantidad de filas escritas
/*/
Static Function xGrabVF(cxPed)

	Local axArea  := GetArea()
	Local nxGrab  := 0
	Local nxMoeda := 1
	Local nxTxMoe := 1
	Local nxDec   := TamSX3("ZY1_VLMOE1")[2]
	Local nxValor := 0

	If Select("SC6") == 0
		RestArea(axArea)
		Return 0
	EndIf

	nxMoeda := IIf(SC5->(FieldPos("C5_MOEDA")) > 0, SC5->C5_MOEDA, 1)
	nxTxMoe := IIf(SC5->(FieldPos("C5_TXMOEDA")) > 0, SC5->C5_TXMOEDA, 1)

	//-- Misma normalizacion que usa SD1100I al escribir las filas CF y FP, para
	//-- que todas las filas de ZY1 lleven la moneda y la tasa con el mismo
	//-- criterio y ZY1_VLMOE1 sea comparable entre tipos.
	If nxMoeda <= 1 .Or. nxTxMoe <= 0
		nxMoeda := IIf(nxMoeda <= 0, 1, nxMoeda)
		nxTxMoe := 1
	EndIf

	SC6->(dbSetOrder(1)) //-- C6_FILIAL + C6_NUM + C6_ITEM + C6_PRODUTO
	SC6->(MsSeek(xFilial("SC6") + cxPed))

	While !SC6->(Eof()) .And. SC6->C6_FILIAL == xFilial("SC6") .And. SC6->C6_NUM == cxPed

		If SC6->C6_QTDVEN <= 0
			SC6->(dbSkip())
			Loop
		EndIf

		nxValor := SC6->C6_VALOR

		RecLock("ZY1", .T.)
		ZY1->ZY1_FILIAL := xFilial("ZY1")
		ZY1->ZY1_PROD   := SC6->C6_PRODUTO
		ZY1->ZY1_TIPO   := "VF"
		ZY1->ZY1_DATA   := SC5->C5_EMISSAO
		ZY1->ZY1_QUANT  := -SC6->C6_QTDVEN
		ZY1->ZY1_VALOR  := nxValor
		ZY1->ZY1_MOEDA  := nxMoeda
		ZY1->ZY1_TXMOED := nxTxMoe
		ZY1->ZY1_VLMOE1 := Round(nxValor * nxTxMoe, nxDec)
		ZY1->ZY1_CUSTUN := U_CACOSTO(SC6->C6_PRODUTO, cxPed)
		ZY1->ZY1_LOCAL  := SC6->C6_LOCAL
		ZY1->ZY1_DOC    := cxPed
		ZY1->ZY1_SERIE  := ""
		ZY1->ZY1_CLIFOR := SC5->C5_CLIENTE
		ZY1->ZY1_LOJA   := SC5->C5_LOJACLI
		ZY1->ZY1_ITEMDO := SC6->C6_ITEM
		ZY1->ZY1_DOCORI := ""
		ZY1->ZY1_USER   := RetCodUsr()
		ZY1->ZY1_DTGRV  := dDataBase
		ZY1->(MsUnlock())

		nxGrab++

		SC6->(dbSkip())

	EndDo

	RestArea(axArea)

Return nxGrab

/*/{Protheus.doc} xBorrVF
Borra las filas VF de un pedido.

Se filtra por tipo VF aunque la busqueda ya va por documento: el numero de un
pedido de venta y el de una factura de entrada pueden coincidir, y sin el filtro
se podrian borrar filas CF o FP de un despacho.

@type static function
@param cxPed, caracter, numero del pedido
@return numeric, cantidad de filas borradas
/*/
Static Function xBorrVF(cxPed)

	Local axArea := GetArea()
	Local nxBorr := 0

	//-- El numero se rellena al tamano de ZY1_DOC. Sin eso la comparacion de
	//-- abajo no da nunca: ZY1_DOC viene del tamano de D1_DOC, que es mas largo
	//-- que C5_NUM, y el == de AdvPL entre cadenas de largo distinto es falso.
	Local cxChave := xFilial("ZY1") + PadR(cxPed, TamSX3("ZY1_DOC")[1])

	ZY1->(dbSetOrder(3)) //-- ZY1_FILIAL + ZY1_DOC + ZY1_SERIE + ZY1_ITEMDO
	ZY1->(MsSeek(cxChave))

	While !ZY1->(Eof()) .And. ZY1->(ZY1_FILIAL + ZY1_DOC) == cxChave

		If ZY1->ZY1_TIPO == "VF"
			RecLock("ZY1", .F.)
			ZY1->(dbDelete())
			ZY1->(MsUnlock())
			nxBorr++
		EndIf

		ZY1->(dbSkip())

	EndDo

	RestArea(axArea)

Return nxBorr

/*/{Protheus.doc} xActivo
Indica si el circuito esta encendido.

Los dos parametros se leen cada vez y NO se guardan en una variable estatica, a
diferencia de SD1100I. Son los dos valores que deciden si el pedido se rechaza,
y durante la parametrizacion se tocan varias veces: con el valor cacheado habria
que salir y volver a entrar al sistema para que el cambio se note, y el que
prueba no tiene por que saberlo. GetNewPar lee del diccionario ya cargado, asi
que leerlo seguido no cuesta nada.

@type static function
@return logical, .T. si MV_XCANTIC vale S
/*/
Static Function xActivo()
Return ( Upper(AllTrim(GetNewPar("MV_XCANTIC", "N"))) == "S" )

/*/{Protheus.doc} xAlmCir
Devuelve el almacen del circuito.

@type static function
@return caracter, contenido de MV_XALMCA
/*/
Static Function xAlmCir()
Return AllTrim(GetNewPar("MV_XALMCA", ""))

/*/{Protheus.doc} xHayZY1
Indica si la tabla ZY1 esta disponible.

@type static function
@return logical, .T. si se puede trabajar con ZY1
/*/
Static Function xHayZY1()
Return ( Select("ZY1") > 0 .Or. ChkFile("ZY1", .F.) )

/*/{Protheus.doc} xEsRemit
Indica si el pedido es el segundo, el remito que entrega la mercaderia.

SE RECONOCE POR DOS VIAS Y LAS DOS HACEN FALTA

1) La pila de llamadas. Mientras MATA468 lo esta generando, el pedido todavia no
   existe y no hay nada que mirar mas que de donde viene la llamada. Es la misma
   tecnica que ya usa el MTA410T de TOTALPEC.

2) El documento a generar. A468RMFUT le COPIA C5_XTPED al segundo pedido
   -A468RMFUT.PRW:24-, asi que el remito queda con C5_XTPED = '2' y
   C5_DOCGER = '2'. Cuando alguien entra a MODIFICARLO despues, ya no estamos en
   la pila de A468RemFut: sin este segundo chequeo, xVldDocGe() le exigiria
   entrega futura, el pedido se rechazaria y no se podria volver a tocar nunca.

Al remito no se le valida saldo ni se le escriben filas VF: la mercaderia que
entrega ya quedo comprometida en las filas del primer pedido.

@type static function
@return logical, .T. si es el segundo pedido
/*/
Static Function xEsRemit()

	If FWIsInCallStack("A468RemFut")
		Return .T.
	EndIf

Return ( xDocGer() == "2" )

/*/{Protheus.doc} xDocGer
Devuelve el documento que genera el pedido.

Se mira primero la variable de memoria: en una inclusion el alias SC5 todavia
apunta al registro donde estaba el browse.

@type static function
@return caracter, contenido de C5_DOCGER
/*/
Static Function xDocGer()

	Local cxDoc := ""

	If Type("M->C5_DOCGER") == "C"
		cxDoc := AllTrim(M->C5_DOCGER)
	ElseIf Select("SC5") > 0 .And. !SC5->(Eof())
		cxDoc := AllTrim(SC5->C5_DOCGER)
	EndIf

Return cxDoc

/*/{Protheus.doc} xNumPed
Devuelve el numero del pedido en edicion.

@type static function
@return caracter, numero del pedido
/*/
Static Function xNumPed()

	Local cxNum := ""

	If Type("M->C5_NUM") == "C"
		cxNum := AllTrim(M->C5_NUM)
	ElseIf Select("SC5") > 0 .And. !SC5->(Eof())
		cxNum := AllTrim(SC5->C5_NUM)
	EndIf

Return cxNum

/*/{Protheus.doc} xPosHdr
Devuelve la posicion de un campo en el aHeader de la getdados.

@type static function
@param cxCampo, caracter, nombre del campo
@return numeric, posicion, o cero si no esta
/*/
Static Function xPosHdr(cxCampo)
Return aScan(aHeader, {|x| AllTrim(x[2]) == cxCampo})

/*/{Protheus.doc} xNum
Formatea un numero para los mensajes.

@type static function
@param nxVal, numeric, valor
@return caracter, valor sin relleno
/*/
Static Function xNum(nxVal)
Return AllTrim(cValToChar(Round(nxVal, 4)))

/*/{Protheus.doc} CATPED
Regla del disparador de C5_ULOCAL hacia C5_XTPED: marca el pedido como compra
anticipada ("2", Venta con Entrega Futura) cuando el almacen de la cabecera es el del circuito
(MV_XALMCA), y como normal ("1") en cualquier otro caso. Con el parametro vacio
siempre devuelve "1": el circuito queda apagado y nada se marca por accidente.

La crea U_INSCANT como un solo disparador sin condicion. La primera version
ponia esta logica en la CONDICION de dos disparadores, pero el texto no entraba
en X7_CONDIC: se guardaba cortado y el pedido fallaba con "invalid macro
source" al tocar el almacen (22/10/2026).

@type user function
@author Etcheverry
@since 22/10/2026
@return caracter, "2" o "1"
/*/
User Function CATPED()

	Local cxAlm := AllTrim(GetNewPar("MV_XALMCA", ""))
	Local cxLoc := ""

	If Type("M->C5_ULOCAL") == "C"
		cxLoc := AllTrim(M->C5_ULOCAL)
	EndIf

	If !Empty(cxAlm) .And. cxLoc == cxAlm
		Return "2"
	EndIf

Return "1"
