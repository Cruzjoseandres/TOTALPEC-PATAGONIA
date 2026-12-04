#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} CASALDO
Motor de saldo y costo previsto de la tabla ZY1.

Es la unica puerta de lectura de ZY1. La validacion del pedido, la escritura de
las filas VF, el reporte y la recomposicion pasan todos por aca, para que el
saldo y el costo se calculen de una sola forma en todo el circuito.

EL SALDO NO ES UN CAMPO
Se calcula sumando ZY1_QUANT del producto. La fila CF suma, la VF y la CI
restan -vienen grabadas en negativo- y la FP va en cero. No hay ningun campo de
saldo que mantener ni que pueda quedar desfasado.

EL COSTO TAMPOCO
Es (valor de las CF + valor de las FP) dividido la cantidad de las CF. La fila
CF no se actualiza nunca: cada gasto del despacho previsto agrega su propia fila
FP y el costo sube solo. Por eso ZY1_CUSTUN queda en cero en las filas CF y FP
-mientras lleguen gastos el costo no esta cerrado- y se congela recien en la
fila VF, que es la que registra con que costo previsto se vendio.

Se suma ZY1_VLMOE1 y NO ZY1_VALOR: las filas pueden venir en cualquier moneda y
sumar valores de monedas distintas no da nada. ZY1_VLMOE1 es el mismo valor
convertido a la moneda 1 al momento de grabar la fila.

EL PEDIDO QUE SE ESTA EDITANDO SE EXCLUYE
cxExcPed saca del saldo las filas VF de un pedido. Es imprescindible al validar:
sin eso, modificar y volver a grabar un pedido que ya consumio todo el saldo se
rechazaria a si mismo, porque su propia fila VF estaria contando en contra.

SALDO NEGATIVO
Se devuelve tal cual, sin recortar a cero. Un negativo significa que ZY1 quedo
descuadrada -una factura de entrada estornada, un despacho excluido- y lo que
corresponde es que la validacion rechace todo hasta que U_RECZY1 la reconstruya,
no que el desarrollo lo disimule.

TRES FUNCIONES SOBRE UN SOLO MOTOR
U_CASALDO y U_CACOSTO devuelven un numero y son las que se usan en el dia a dia.
U_CADETZY devuelve el detalle completo, para el reporte y para los mensajes que
tienen que explicar de donde sale el saldo. Las tres resuelven con la misma
consulta: quien necesita el saldo y el costo a la vez llama a U_CADETZY una sola
vez, en lugar de pedir los dos numeros por separado.

@type user function
@author Etcheverry
@since 12/10/2026
/*/

//-- Posiciones del array que devuelve U_CADETZY.
#DEFINE CA_SALDO   1   //-- saldo del producto: suma de ZY1_QUANT
#DEFINE CA_COSTO   2   //-- costo unitario previsto
#DEFINE CA_CANTCF  3   //-- cantidad comprada (filas CF)
#DEFINE CA_CANTVF  4   //-- cantidad vendida (filas VF, en positivo)
#DEFINE CA_CANTCI  5   //-- cantidad cerrada (filas CI, en positivo)
#DEFINE CA_VALCF   6   //-- valor de la mercaderia (filas CF, moneda 1)
#DEFINE CA_VALFP   7   //-- valor de los gastos (filas FP, moneda 1)
#DEFINE CA_LARGO   7

/*/{Protheus.doc} U_CASALDO
Devuelve el saldo previsto de un producto.

@type user function
@param cxProd, caracter, codigo del producto
@param cxExcPed, caracter, numero de pedido cuyas filas VF se excluyen del saldo
@return numeric, saldo del producto. Cero si ZY1 no existe todavia
/*/
User Function CASALDO(cxProd, cxExcPed)
Return xResumen(cxProd, cxExcPed)[CA_SALDO]

/*/{Protheus.doc} U_CACOSTO
Devuelve el costo unitario previsto vigente de un producto.

Es el numero que se congela en ZY1_CUSTUN al grabar la fila VF del pedido.

@type user function
@param cxProd, caracter, codigo del producto
@param cxExcPed, caracter, numero de pedido cuyas filas VF se excluyen
@return numeric, costo unitario previsto. Cero si no hay cantidad comprada
/*/
User Function CACOSTO(cxProd, cxExcPed)
Return xResumen(cxProd, cxExcPed)[CA_COSTO]

/*/{Protheus.doc} U_CADETZY
Devuelve el detalle completo del producto en ZY1.

El array tiene CA_LARGO posiciones, en este orden:

   1  saldo                      suma de ZY1_QUANT
   2  costo unitario previsto    (valor CF + valor FP) / cantidad CF
   3  cantidad comprada          filas CF
   4  cantidad vendida           filas VF, en positivo
   5  cantidad cerrada           filas CI, en positivo
   6  valor de la mercaderia     filas CF, en moneda 1
   7  valor de los gastos        filas FP, en moneda 1

@type user function
@param cxProd, caracter, codigo del producto
@param cxExcPed, caracter, numero de pedido cuyas filas VF se excluyen
@return array, detalle de CA_LARGO posiciones, todo en cero si no hay filas
/*/
User Function CADETZY(cxProd, cxExcPed)
Return xResumen(cxProd, cxExcPed)

/*/{Protheus.doc} xResumen
Resuelve el saldo y el costo de un producto con una sola consulta.

Se agrupa por tipo y despues se arma el resumen, en vez de hacer una consulta
por cada numero: asi todos los valores que devuelve la funcion son coherentes
entre si, leidos del mismo estado de la tabla.

@type static function
@param cxProd, caracter, codigo del producto
@param cxExcPed, caracter, numero de pedido cuyas filas VF se excluyen
@return array, resumen de CA_LARGO posiciones
/*/
Static Function xResumen(cxProd, cxExcPed)

	Local axArea  := GetArea()
	Local axRes   := Array(CA_LARGO)
	Local cxAlias := ""
	Local cxQry   := ""
	Local nxTam   := 0

	aFill(axRes, 0)

	cxProd   := IIf(ValType(cxProd) == "C", AllTrim(cxProd), "")
	cxExcPed := IIf(ValType(cxExcPed) == "C", AllTrim(cxExcPed), "")

	If Empty(cxProd)
		RestArea(axArea)
		Return axRes
	EndIf

	//-- Sin la tabla no hay saldo y no hay nada que reclamar: el circuito se
	//-- instala con ZY1 vacia y el desarrollo no tiene que molestar hasta que
	//-- el instalador haya corrido.
	If Select("ZY1") == 0 .And. !ChkFile("ZY1", .F.)
		RestArea(axArea)
		Return axRes
	EndIf

	nxTam := TamSX3("ZY1_PROD")[1]
	If nxTam <= 0
		nxTam := Len(cxProd)
	EndIf

	cxQry := "SELECT ZY1_TIPO, SUM(ZY1_QUANT) QUANT, SUM(ZY1_VLMOE1) VALOR "
	cxQry += "  FROM " + RetSqlName("ZY1") + " "
	cxQry += " WHERE D_E_L_E_T_ = ' ' "
	cxQry += "   AND ZY1_FILIAL = '" + xFilial("ZY1") + "' "
	cxQry += "   AND ZY1_PROD   = '" + PadR(cxProd, nxTam) + "' "

	//-- La exclusion se limita a las filas VF a proposito: un pedido no genera
	//-- filas de otro tipo, y acotarla evita que un numero de pedido que por
	//-- casualidad coincida con un documento de entrada saque filas CF o FP.
	//-- El numero se rellena al tamano de ZY1_DOC para no depender de como
	//-- compare el motor una cadena mas corta que la columna.
	If !Empty(cxExcPed)
		cxQry += "   AND NOT ( ZY1_TIPO = 'VF' AND ZY1_DOC = '" + ;
		         PadR(cxExcPed, TamSX3("ZY1_DOC")[1]) + "' ) "
	EndIf

	cxQry += " GROUP BY ZY1_TIPO "

	cxAlias := GetNextAlias()

	DbUseArea(.T., "TOPCONN", TcGenQry(,,cxQry), cxAlias, .F., .T.)

	While !(cxAlias)->(Eof())

		//-- El saldo es la suma de TODAS las filas, sin mirar el tipo: las VF y
		//-- las CI ya vienen grabadas en negativo. Sumar sin discriminar es lo
		//-- que hace que una fila de un tipo nuevo no quede fuera del saldo por
		//-- olvido.
		axRes[CA_SALDO] += (cxAlias)->QUANT

		Do Case
		Case (cxAlias)->ZY1_TIPO == "CF"
			axRes[CA_CANTCF] += (cxAlias)->QUANT
			axRes[CA_VALCF]  += (cxAlias)->VALOR
		Case (cxAlias)->ZY1_TIPO == "FP"
			axRes[CA_VALFP]  += (cxAlias)->VALOR
		Case (cxAlias)->ZY1_TIPO == "VF"
			axRes[CA_CANTVF] -= (cxAlias)->QUANT
		Case (cxAlias)->ZY1_TIPO == "CI"
			axRes[CA_CANTCI] -= (cxAlias)->QUANT
		EndCase

		(cxAlias)->(DbSkip())

	EndDo

	(cxAlias)->(DbCloseArea())

	If axRes[CA_CANTCF] <> 0
		axRes[CA_COSTO] := Round((axRes[CA_VALCF] + axRes[CA_VALFP]) / axRes[CA_CANTCF], 6)
	EndIf

	RestArea(axArea)

Return axRes

/*/{Protheus.doc} CASALF7
Consulta de saldo con F7 en el pedido de venta: saldo disponible del producto de
la linea actual, para los pedidos de Venta con Entrega Futura (C5_XTPED = '2').

La engancha a F7 M410INIC (inclusion) y MT410ACE (modificar, copiar, ver).

QUE MUESTRA
   saldo previsto     el de ZY1 para el producto SIN contar este pedido: al
                      modificar, sus propias filas VF no se descuentan, porque
                      las lineas se estan editando en pantalla
   ya cargado         lo que suman las OTRAS lineas de este pedido con el mismo
                      producto (las borradas no cuentan)
   disponible         saldo previsto - ya cargado: lo maximo para esta linea
   costo unitario     el previsto de hoy, el que se congela al grabar

EL DEPOSITO SALE DE LA CABECERA (C5_ULOCAL). Si esta vacio, o no es el del
circuito (MV_XALMCA), no hay saldo disponible: ZY1 solo lleva la mercaderia de
ese almacen. Es el mismo criterio con que valida U_CAVLDPV al grabar.

Solo consulta: no graba ni valida nada.

@type user function
@author Etcheverry
@since 05/11/2026
@return nil
/*/
User Function CASALF7()

	Local cxTit   := "Saldo de venta con entrega futura"
	Local cxAlmCa := AllTrim(GetNewPar("MV_XALMCA", ""))
	Local cxDep   := ""
	Local cxProd  := ""
	Local cxPed   := ""
	Local cxPicQ  := ""
	Local cxPicC  := ""
	Local nxPProd := 0
	Local nxPQtd  := 0
	Local nxSaldo := 0
	Local nxCarg  := 0
	Local nxCosto := 0
	Local nxI     := 0

	//-- Fuera de la pantalla del pedido no hay nada que consultar.
	If Type("M->C5_XTPED") <> "C" .Or. Type("aCols") <> "A" .Or. Type("aHeader") <> "A" .Or. Type("n") <> "N"
		Return
	EndIf

	If AllTrim(M->C5_XTPED) <> "2"
		Aviso(cxTit, "Esta consulta es solo para pedidos de tipo 2 - Venta con Entrega Futura.", {"Ok"}, 1)
		Return
	EndIf

	nxPProd := aScan(aHeader, {|x| AllTrim(x[2]) == "C6_PRODUTO"})
	nxPQtd  := aScan(aHeader, {|x| AllTrim(x[2]) == "C6_QTDVEN"})

	If nxPProd == 0 .Or. n < 1 .Or. n > Len(aCols)
		Return
	EndIf

	cxProd := aCols[n][nxPProd]

	If Empty(cxProd)
		Aviso(cxTit, "Cargue primero el producto de la linea.", {"Ok"}, 1)
		Return
	EndIf

	If Type("M->C5_ULOCAL") == "C"
		cxDep := AllTrim(M->C5_ULOCAL)
	EndIf

	If Empty(cxDep)
		Aviso(cxTit, "El pedido no tiene deposito en la cabecera: no hay saldo disponible." + CRLF + CRLF + ;
		      "Elija el deposito de venta con entrega futura en la cabecera del pedido.", {"Ok"}, 1)
		Return
	EndIf

	If Empty(cxAlmCa) .Or. cxDep <> cxAlmCa
		Aviso(cxTit, "El deposito " + cxDep + " de la cabecera no es el de venta con entrega " + ;
		      "futura" + IIf(Empty(cxAlmCa), "", " (" + cxAlmCa + ")") + ": no hay saldo disponible.", {"Ok"}, 1)
		Return
	EndIf

	If Type("M->C5_NUM") == "C"
		cxPed := M->C5_NUM
	EndIf

	nxSaldo := U_CASALDO(cxProd, cxPed)
	nxCosto := U_CACOSTO(cxProd, cxPed)

	If nxPQtd > 0
		For nxI := 1 To Len(aCols)
			If nxI <> n .And. !ATail(aCols[nxI]) .And. AllTrim(aCols[nxI][nxPProd]) == AllTrim(cxProd)
				nxCarg += aCols[nxI][nxPQtd]
			EndIf
		Next nxI
	EndIf

	cxPicQ := PesqPict("SC6", "C6_QTDVEN")
	cxPicC := PesqPict("ZY1", "ZY1_CUSTUN")

	Aviso(cxTit, ;
	      "Producto: " + AllTrim(cxProd) + "     Deposito: " + cxDep + CRLF + CRLF + ;
	      "Saldo previsto, sin este pedido:  " + AllTrim(Transform(nxSaldo, cxPicQ)) + CRLF + ;
	      "Ya cargado en otras lineas:  " + AllTrim(Transform(nxCarg, cxPicQ)) + CRLF + ;
	      "DISPONIBLE para esta linea:  " + AllTrim(Transform(nxSaldo - nxCarg, cxPicQ)) + CRLF + CRLF + ;
	      "Costo unitario previsto:  " + AllTrim(Transform(nxCosto, cxPicC)), {"Ok"}, 2)

Return
