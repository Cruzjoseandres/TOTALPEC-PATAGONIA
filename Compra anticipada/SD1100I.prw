#INCLUDE "PROTHEUS.CH"

Static cxCantic := Nil
Static cxCanLog := Nil

/*/{Protheus.doc} SD1100I
Punto de entrada estandar que el sistema ejecuta DESPUES de grabar cada item de
un documento de entrada y de hacer todas sus actualizaciones.

COMPRA ANTICIPADA: escribe en la tabla ZY1 el movimiento que corresponda.

  despacho PREVISTO, invoice tipo 5 (FOB)  ->  fila CF: cantidad y valor
  despacho PREVISTO, cualquier otra        ->  fila FP: solo valor
  cualquier otro documento                 ->  no hace nada

EL TIPO SALE DE LA INVOICE, NO DE LA TES (12/10/2026)
La primera version miraba la TES del item contra dos parametros. Mirar el tipo
de invoice es mas simple y es mas exacto: la condicion de que el despacho sea
PREVISTO queda explicita -DBA_XTPDES- en vez de quedar implicita en como alguien
configuro una TES, y ZY1 se alimenta unicamente de documentos que salieron de un
despacho de importacion, no de cualquier documento de entrada que por casualidad
use una TES parecida.

La TES es responsabilidad del cliente. Lo unico que se le exige -que no mueva
stock- se valida ANTES de generar, en el punto de entrada M143TODOK, que es
donde todavia se puede abortar. Aca ya seria tarde.

NO HACE FALTA BUSCAR NADA
Durante la generacion el estandar deja posicionadas las dos tablas que importan:
la DBA por el browse y la DBB en la invoice que esta generando
(MATA143.PRW:4673-4675). Igual se verifica que el HAWB coincida antes de usarlas,
y si no coincidiera se cae a una busqueda por indice.

POR QUE ESTE PUNTO Y NO UNO DEL DESPACHO
Dentro de MATA143 el unico enganche disponible corre ANTES de grabar el
documento, asi que una generacion fallida dejaria filas en ZY1 sin documento que
las respalde. Y despues de generar con exito el despacho no ofrece ningun punto
de entrada. Este corre cuando el item ya existe y DENTRO DE LA MISMA
TRANSACCION: si el documento se cae, la fila se va con el.

COSTO: corre por CADA item de CADA documento de entrada del sistema. Por eso lo
primero es el interruptor -leido una sola vez por sesion- y despues el HAWB del
documento, que descarta de una todo lo que no venga de una importacion.

IDEMPOTENTE: antes de insertar borra la fila que ese documento y ese item
pudieran tener. Regenerar un documento no duplica el saldo.

TAMBIEN LA LLAMA LOCXPE14 (20/10/2026)
En Bolivia el estandar solo ejecuta SD1100I para la invoice FOB, documento tipo
10. Las de flete (tipo 14) y gastos (tipo 13) no tienen este punto de entrada en
la localizacion y pasan por LOCXPE14, que llama a esta misma funcion con
cxVia = "LOCXPE14" para que el rastreo diga por donde entro. El detalle esta en
LOCXPE14.prw. La pareja del borrado es LOCXPE28, que llama a SD1100E.

NO MUEVE LAS TABLAS DEL ESTANDAR
Corre en medio de la generacion de MATA143, que despues de que este punto de
entrada vuelve graba DBB_DOC y DBB_OK en el registro de DBB en que quede parada
(MATA143.PRW:6508-6513) y relee el despacho desde la DBA (MATA143.PRW:6561).
Por eso todo lo que se recorre de DBB y DBA se devuelve a donde estaba.

@type user function
@author Etcheverry
@since 12/10/2026
@param cxVia, caracter, quien la llama. Vacio desde el estandar, "LOCXPE14" desde ese punto de entrada
@return nil
/*/
User Function SD1100I(cxVia)

	Local axDes  := {}
	Local cxHawb := ""
	Local cxTipo := ""

	If Select("SD1") == 0
		Return
	EndIf

	xTrace("==== item " + AllTrim(SD1->D1_DOC) + " / " + AllTrim(SD1->D1_SERIE) + ;
	       " / " + AllTrim(SD1->D1_ITEM) + "   prod " + AllTrim(SD1->D1_COD) + ;
	       "   total " + cValToChar(SD1->D1_TOTAL) + ;
	       "   TES " + AllTrim(SD1->D1_TES) + ;
	       "   via " + IIf(ValType(cxVia) == "C", cxVia, "SD1100I"))

	//-- Interruptor general. Con el circuito apagado este PE no hace nada.
	If xParCant() <> "S"
		xTrace("   SALE: MV_XCANTIC = [" + xParCant() + "], el circuito esta apagado")
		Return
	EndIf

	//-- De que despacho salio este documento, y de que invoice. Las dos cosas
	//-- salen de la misma busqueda porque se confirman entre si.
	axDes := xDesDoc()

	//-- El documento no salio de un despacho de importacion: no es asunto nuestro.
	If Len(axDes) == 0
		xTrace("   SALE: no se pudo confirmar de que despacho e invoice salio")
		Return
	EndIf

	cxHawb := axDes[1]

	xTrace("   despacho [" + cxHawb + "]   tipo de invoice [" + AllTrim(axDes[2]) + "]")

	//-- La fila se borra SIEMPRE, aunque despues no se escriba ninguna: si el
	//-- despacho dejo de ser previsto, su movimiento viejo tiene que desaparecer.
	xBorrZY1()

	If SD1->(Deleted())
		xTrace("   SALE: el item esta borrado")
		Return
	EndIf

	If !xEsPrev(cxHawb)
		xTrace("   SALE: el despacho no esta marcado como previsto")
		Return
	EndIf

	cxTipo := IIf(AllTrim(axDes[2]) == "5", "CF", "FP")

	xGrabZY1(cxTipo, cxHawb)

	xTrace("   GRABADA fila " + cxTipo)

Return

/*/{Protheus.doc} xDesDoc
Despacho e invoice de los que salio este documento de entrada.

Devuelve {hawb, tiponf}, o un array vacio si el documento no salio de un
despacho de importacion.

POR QUE LAS DOS COSAS JUNTAS
Antes esto eran dos funciones separadas -una buscaba el despacho por F1_HAWB y
otra el tipo de invoice-, y cada una fallaba por su cuenta. Juntarlas resuelve
los dos problemas: la invoice se busca por documento, y si se encuentra, eso
MISMO confirma de que despacho es. La confirmacion y el dato son la misma
operacion.

LOS DOS ERRORES QUE ESTO CORRIGE (20/10/2026, probando el circuito real)

1. F1_HAWB NO SIEMPRE VIENE. El estandar lo carga en la invoice FOB
   -MATA143.PRW:5289- y en la de gastos -:5602-, pero en la de FLETE llega
   vacio. El documento de flete nunca escribia su fila FP y no fallaba nada:
   simplemente se salia por "este documento no es de un despacho".
   Por eso ahora el HAWB tambien se busca en la DBA, que durante la generacion
   viene posicionada en el despacho. Y por eso hace falta CONFIRMARLO: sin la
   confirmacion, un documento de entrada comun podria quedar atribuido al
   despacho que haya quedado posicionado en el browse.

2. EL == ENTRE CADENAS DE LARGO DISTINTO. La comparacion era
      DBB->(DBB_DOC + DBB_SERIE) == SD1->(D1_DOC + D1_SERIE)
   y DBB_DOC mide 18 mientras D1_DOC mide 9: 21 caracteres contra 12. En AdvPL
   eso es SIEMPRE falso, asi que la invoice no se encontraba nunca y el
   documento de gastos tampoco escribia su fila. Ahora se compara con AllTrim
   de los dos lados, que no depende del tamano de ningun campo.

@type static function
@return array, {hawb, tiponf} o {}
/*/
Static Function xDesDoc()

	Local axArea := GetArea()
	Local axArDB := {}
	Local axCand := {}
	Local axRet  := {}
	Local cxDoc  := AllTrim(SD1->D1_DOC)
	Local cxSer  := AllTrim(SD1->D1_SERIE)
	Local nxI    := 0

	If Select("DBB") == 0 .And. !ChkFile("DBB", .F.)
		xTrace("   no se pudo abrir la DBB")
		RestArea(axArea)
		Return {}
	EndIf

	//-- xInvDoc recorre la DBB, y MATA143 la usa DESPUES de que este punto de
	//-- entrada vuelve: graba DBB_DOC y DBB_OK en el registro en que quede
	//-- parada (MATA143.PRW:6508-6513). Si no se la devuelve a donde estaba, el
	//-- estandar marcaria como generada otra invoice.
	axArDB := DBB->(GetArea())

	//-- Candidatos a despacho, en orden de confianza. Ninguno se da por bueno:
	//-- todos se confirman contra la DBB mas abajo.
	If Select("SF1") > 0 .And. SF1->(FieldPos("F1_HAWB")) > 0
		If SF1->(F1_DOC + F1_SERIE + F1_FORNECE + F1_LOJA) == SD1->(D1_DOC + D1_SERIE + D1_FORNECE + D1_LOJA)
			xTrace("   SF1 posicionada aca, F1_HAWB = [" + AllTrim(SF1->F1_HAWB) + "]")
			xAgrega(@axCand, SF1->F1_HAWB)
		Else
			xTrace("   SF1 NO esta posicionada en este documento, esta en " + ;
			       AllTrim(SF1->F1_DOC) + "/" + AllTrim(SF1->F1_SERIE))
		EndIf
	Else
		xTrace("   SF1 cerrada o sin campo F1_HAWB")
	EndIf

	If SD1->(FieldPos("D1_CONHEC")) > 0
		xTrace("   D1_CONHEC = [" + AllTrim(SD1->D1_CONHEC) + "]")
		xAgrega(@axCand, SD1->D1_CONHEC)
	Else
		xTrace("   la SD1 no tiene campo D1_CONHEC")
	EndIf

	//-- La DBA viene posicionada en el despacho que se esta generando. Es el
	//-- unico camino para la invoice de flete, que no trae F1_HAWB.
	If Select("DBA") > 0 .And. !DBA->(Eof())
		xTrace("   DBA posicionada, DBA_HAWB = [" + AllTrim(DBA->DBA_HAWB) + "]" + ;
		       "   DBA_XTPDES = [" + AllTrim(DBA->DBA_XTPDES) + "]")
		xAgrega(@axCand, DBA->DBA_HAWB)
	Else
		xTrace("   DBA cerrada o en Eof: Select = " + cValToChar(Select("DBA")))
	EndIf

	xTrace("   candidatos a despacho: " + cValToChar(Len(axCand)) + ;
	       "   buscando la invoice " + cxDoc + "/" + cxSer)

	For nxI := 1 To Len(axCand)
		axRet := xInvDoc(axCand[nxI], cxDoc, cxSer)
		If Len(axRet) > 0
			Exit
		EndIf
	Next nxI

	RestArea(axArDB)
	RestArea(axArea)

Return axRet

/*/{Protheus.doc} xInvDoc
Busca, entre las invoices de un despacho, la que genero este documento.

Si la encuentra, eso confirma que el documento salio de ese despacho y de paso
entrega el tipo de invoice. Si no, el candidato no era.

@type static function
@param cxHawb, caracter, despacho candidato
@param cxDoc, caracter, documento, ya sin espacios
@param cxSer, caracter, serie, ya sin espacios
@return array, {hawb, tiponf} o {}
/*/
Static Function xInvDoc(cxHawb, cxDoc, cxSer)

	Local axRet := {}
	Local cxFil := xFilial("DBB")
	Local cxChv := ""
	Local nxVis := 0

	cxHawb := AllTrim(cxHawb)

	If Empty(cxHawb) .Or. Empty(cxDoc)
		Return {}
	EndIf

	cxChv := cxFil + PadR(cxHawb, TamSX3("DBB_HAWB")[1])

	DBB->(dbSetOrder(2)) //-- DBB_FILIAL + DBB_HAWB + DBB_ITEM

	If !DBB->(MsSeek(cxChv))
		xTrace("      candidato [" + cxHawb + "]: no hay ninguna invoice con ese despacho")
		Return {}
	EndIf

	While !DBB->(Eof()) .And. DBB->(DBB_FILIAL + DBB_HAWB) == cxChv

		nxVis++

		xTrace("      candidato [" + cxHawb + "] invoice " + cValToChar(nxVis) + ": " + ;
		       "DBB_DOC [" + AllTrim(DBB->DBB_DOC) + "]" + ;
		       " DBB_SERIE [" + AllTrim(DBB->DBB_SERIE) + "]" + ;
		       " DBB_TIPONF [" + AllTrim(DBB->DBB_TIPONF) + "]")

		//-- Con AllTrim de los dos lados. Comparar los campos enteros falla
		//-- siempre: DBB_DOC mide 18 y D1_DOC mide 9.
		If AllTrim(DBB->DBB_DOC) == cxDoc .And. AllTrim(DBB->DBB_SERIE) == cxSer
			xTrace("      candidato [" + cxHawb + "]: ES ESTA")
			axRet := {cxHawb, DBB->DBB_TIPONF}
			Exit
		EndIf

		DBB->(dbSkip())

	EndDo

	If Len(axRet) == 0
		xTrace("      candidato [" + cxHawb + "]: revise " + cValToChar(nxVis) + ;
		       " invoices y ninguna es " + cxDoc + "/" + cxSer)
	EndIf

Return axRet

/*/{Protheus.doc} xAgrega
Suma un candidato a la lista, si tiene algo y no estaba.

@type static function
@param axLista, array, por referencia
@param cxVal, caracter, candidato
@return nil
/*/
Static Function xAgrega(axLista, cxVal)

	cxVal := AllTrim(IIf(ValType(cxVal) == "C", cxVal, ""))

	If !Empty(cxVal) .And. aScan(axLista, {|x| x == cxVal}) == 0
		AAdd(axLista, cxVal)
	EndIf

Return

/*/{Protheus.doc} xEsPrev
Indica si ese despacho esta marcado como previsto.

@type static function
@param cxHawb, caracter, numero de despacho
@return logical, .T. si es previsto
/*/
Static Function xEsPrev(cxHawb)

	Local axArea := GetArea()
	Local axArDA := {}
	Local lxRet  := .F.

	If Select("DBA") == 0 .And. !ChkFile("DBA", .F.)
		RestArea(axArea)
		Return .F.
	EndIf

	If DBA->(FieldPos("DBA_XTPDES")) == 0
		RestArea(axArea)
		Return .F.
	EndIf

	//-- Durante la generacion la DBA ya viene posicionada por el browse.
	If AllTrim(DBA->DBA_HAWB) == cxHawb
		lxRet := ( AllTrim(DBA->DBA_XTPDES) == "P" )
		RestArea(axArea)
		Return lxRet
	EndIf

	//-- La DBA es la del browse de MATA143, que la vuelve a leer despues
	//-- (MATA143.PRW:6561). Se la deja donde estaba.
	axArDA := DBA->(GetArea())

	DBA->(dbSetOrder(1)) //-- DBA_FILIAL + DBA_HAWB

	If DBA->(MsSeek(xFilial("DBA") + PadR(cxHawb, TamSX3("DBA_HAWB")[1])))
		lxRet := ( AllTrim(DBA->DBA_XTPDES) == "P" )
	EndIf

	RestArea(axArDA)
	RestArea(axArea)

Return lxRet


/*/{Protheus.doc} xParCant
Interruptor general del circuito, leido una sola vez por sesion.

Si se cambia el parametro hay que salir y volver a entrar para que lo relea. Se
cachea a proposito: este punto de entrada corre por cada item de cada documento
de entrada del sistema, y un GetNewPar por item seria caro para nada.

@type static function
@return caracter, S o N
/*/
Static Function xParCant()

	If cxCantic == Nil
		cxCantic := Upper(AllTrim(GetNewPar("MV_XCANTIC", "N")))
	EndIf

Return cxCantic

/*/{Protheus.doc} xBorrZY1
Borra la fila de ZY1 de este documento y este item, si existiera.

Se busca por el indice 3, filial + documento + serie + item, que es el que se
creo para esto.

@type static function
@return nil
/*/
Static Function xBorrZY1()

	Local axArea  := GetArea()
	Local cxChave := ""

	If Select("ZY1") == 0 .And. !ChkFile("ZY1", .F.)
		RestArea(axArea)
		Return
	EndIf

	//-- La clave se arma con los tamanos de ZY1, no con los de SD1, igual que en
	//-- SD1100E. Hoy coinciden porque ZY1_DOC se dimensiono a partir de D1_DOC,
	//-- pero si algun dia no, el MsSeek fallaria en silencio y regenerar un
	//-- documento duplicaria su fila: el == de AdvPL entre cadenas de largo
	//-- distinto es siempre falso.
	cxChave := xFilial("ZY1") + ;
	           PadR(AllTrim(SD1->D1_DOC)  , TamSX3("ZY1_DOC")[1])    + ;
	           PadR(AllTrim(SD1->D1_SERIE), TamSX3("ZY1_SERIE")[1])  + ;
	           PadR(AllTrim(SD1->D1_ITEM) , TamSX3("ZY1_ITEMDO")[1])

	ZY1->(dbSetOrder(3)) //-- ZY1_FILIAL + ZY1_DOC + ZY1_SERIE + ZY1_ITEMDO

	While ZY1->(MsSeek(cxChave))
		RecLock("ZY1", .F.)
		ZY1->(dbDelete())
		ZY1->(MsUnlock())
	EndDo

	RestArea(axArea)

Return

/*/{Protheus.doc} xGrabZY1
Escribe la fila del movimiento.

El valor de la fila es el total del propio item y nada mas. La fila CF lleva la
mercaderia y la FP el gasto, de modo que la suma de las dos da el costo
completo. NO se le suman al CF el flete, el seguro ni los gastos prorrateados
que el estandar le asigna al item de la FOB: esos importes son los mismos que
vienen en las invoices de gastos, y sumarlos de los dos lados contaria el gasto
dos veces.

La cantidad solo la aporta la fila CF. La FP va en cero: un gasto suma costo, no
mercaderia.

El costo unitario queda en cero. Se calcula dividiendo la suma de los valores
por la cantidad, y cambia cada vez que llega un gasto nuevo: congelarlo aca
seria congelar un numero que todavia no esta completo. Se congela recien en la
fila de venta, que es donde importa saber con que costo se vendio.

@type static function
@param cxTipo, caracter, CF o FP
@param cxHawb, caracter, despacho de origen
@return nil
/*/
Static Function xGrabZY1(cxTipo, cxHawb)

	Local axArea  := GetArea()
	Local nxValor := SD1->D1_TOTAL
	Local nxMoeda := 1
	Local nxTxMoe := 1

	If Select("ZY1") == 0 .And. !ChkFile("ZY1", .F.)
		RestArea(axArea)
		Return
	EndIf

	//-- Moneda y cotizacion salen de la cabecera del documento. Si no estuviera
	//-- posicionada, se asume moneda 1 y no se convierte.
	If Select("SF1") > 0 .And. SF1->(FieldPos("F1_MOEDA")) > 0
		If SF1->(F1_DOC + F1_SERIE + F1_FORNECE + F1_LOJA) == SD1->(D1_DOC + D1_SERIE + D1_FORNECE + D1_LOJA)
			nxMoeda := SF1->F1_MOEDA
			nxTxMoe := SF1->F1_TXMOEDA
		EndIf
	EndIf

	If nxMoeda <= 1 .Or. nxTxMoe <= 0
		nxMoeda := IIf(nxMoeda <= 0, 1, nxMoeda)
		nxTxMoe := 1
	EndIf

	RecLock("ZY1", .T.)
	ZY1->ZY1_FILIAL := xFilial("ZY1")
	ZY1->ZY1_PROD   := SD1->D1_COD
	ZY1->ZY1_TIPO   := cxTipo
	ZY1->ZY1_DATA   := SD1->D1_EMISSAO
	ZY1->ZY1_QUANT  := IIf(cxTipo == "CF", SD1->D1_QUANT, 0)
	ZY1->ZY1_VALOR  := nxValor
	ZY1->ZY1_MOEDA  := nxMoeda
	ZY1->ZY1_TXMOED := nxTxMoe
	ZY1->ZY1_VLMOE1 := Round(nxValor * nxTxMoe, TamSX3("ZY1_VLMOE1")[2])
	ZY1->ZY1_CUSTUN := 0
	ZY1->ZY1_LOCAL  := SD1->D1_LOCAL
	ZY1->ZY1_DOC    := SD1->D1_DOC
	ZY1->ZY1_SERIE  := SD1->D1_SERIE
	ZY1->ZY1_CLIFOR := SD1->D1_FORNECE
	ZY1->ZY1_LOJA   := SD1->D1_LOJA
	ZY1->ZY1_ITEMDO := SD1->D1_ITEM
	ZY1->ZY1_DOCORI := cxHawb
	ZY1->ZY1_USER   := RetCodUsr()
	ZY1->ZY1_DTGRV  := dDataBase
	ZY1->(MsUnlock())

	RestArea(axArea)

Return
/*/{Protheus.doc} xTrace
Deja una linea en el archivo de rastreo, si el rastreo esta encendido.

SE PRENDE Y SE APAGA POR PARAMETRO, no se comenta ni se saca del fuente. Con
MV_XCANLOG en N -su valor por defecto- esta funcion sale sin hacer nada y no
cuesta mas que una comparacion ya cacheada.

Esto corre por CADA ITEM de CADA documento de entrada del sistema, asi que
dejarlo encendido llenaria el disco. Se prende para diagnosticar y se apaga.

@type static function
@param cxTxt, caracter, linea a escribir
@return nil
/*/
Static Function xTrace(cxTxt)

	Local nxHdl := 0

	If xParLog() <> "S"
		Return
	EndIf

	If File(xArqTrc())
		nxHdl := FOpen(xArqTrc(), 1)
		If nxHdl >= 0
			FSeek(nxHdl, 0, 2)
		EndIf
	Else
		nxHdl := FCreate(xArqTrc())
	EndIf

	If nxHdl < 0
		Return
	EndIf

	FWrite(nxHdl, DToC(dDataBase) + " " + Time() + "  " + cxTxt + Chr(13) + Chr(10))
	FClose(nxHdl)

Return

/*/{Protheus.doc} xParLog
Interruptor del rastreo, leido una sola vez por sesion.

Como el interruptor general: si se cambia el parametro hay que salir y volver a
entrar al sistema para que lo relea.

@type static function
@return caracter, S o N
/*/
Static Function xParLog()

	If cxCanLog == Nil
		cxCanLog := Upper(AllTrim(GetNewPar("MV_XCANLOG", "N")))
	EndIf

Return cxCanLog

/*/{Protheus.doc} xArqTrc
Archivo donde se deja el rastreo. Es relativo al rootpath del servidor.

@type static function
@return caracter, ruta del archivo
/*/
Static Function xArqTrc()
Return "\system\CANT_TRACE.txt"
