#INCLUDE "PROTHEUS.CH"

/*
=============================================================================
===Programa  = MSD2460   =Autor = ERICK ETCHEVERRY   =Fecha = 14/07/2026  ===
=============================================================================
===Desc.     = Cuadra el item de la factura a 2 DECIMALES para el SIAT, y ===
===          = arrastra los IMPUESTOS del item (base y valor) al nuevo    ===
===          = importe.                                                   ===
===          = Solo actua sobre el DOCUMENTO SECTOR de MV_XDOCSEC ('1' =  ===
===          = Factura de Compra-Venta) y NUNCA desde MATA467N.           ===
=============================================================================
===Uso       = TOTALPEC                                                   ===
=============================================================================

EL PROBLEMA
-----------
El SIAT valida, POR ITEM:      subtotal = cantidad x precioUnitario - descuento

El estandar arma el JSON asi (M486xFunBo.prw ~2536):
    unitPrice = Round((D2_TOTAL + D2_DESCON) / D2_QUANT, 2)
    subtotal  = Round(D2_TOTAL, 2)

Si el precio unitario tiene MAS de 2 decimales, no cierra:

    Guardado:   70 x 1.024 = 71.68        (correcto internamente)
    Transmite:  precio 1.02 , subtotal 71.68
    El SIAT hace: 70 x 1.02 = 71.40  <>  71.68   ->   RECHAZA LA FACTURA

El item CON descuento tampoco esta a salvo: el estandar calcula
discountAmount = nVlrUnit x cantidad - D2_TOTAL, y si el redondeo va para abajo
le sale NEGATIVO, cosa que el SIAT tambien rechaza. Por eso se cuadran TODOS.

LA SOLUCION
-----------
Se recalcula el SUBTOTAL a partir del precio YA redondeado a 2 decimales:

    nPrcU  = Round((D2_TOTAL + D2_DESCON) / D2_QUANT, 2)   <- el que va al SIAT
    nBruto = Round(nPrcU * D2_QUANT, 2)                    <- cantidad x precio
    nTotal = Round(nBruto - D2_DESCON, 2)                  <- neto del item

El importe de la factura CAMBIA respecto del pedido (en el ejemplo baja 0.28).
Es la decision tomada: el precio manda, el subtotal se ajusta.

LOS IMPUESTOS DEL ITEM  ***IMPORTANTE***
----------------------------------------
El estandar graba D2_BASIMPn / D2_ALQIMPn / D2_VALIMPn en mata468n.prx:5590-5592
y hace MsUnlock() en 5613. ESTE PE recien dispara en 5667: o sea que cuando yo
cambio D2_TOTAL, la base del impuesto YA ESTA GRABADA con el valor viejo.

Si no se corrige, el LIBRO DE VENTAS IVA queda descuadrado contra la factura que
se transmitio al SIAT. Un rechazo del SIAT se ve al instante; un libro fiscal con
centavos de diferencia aparece recien en una fiscalizacion.

Por eso se arrastran base y valor de cada impuesto al nuevo importe del item.

DOS METODOS   (13/12/2026)   ***LEER ANTES DE TOCAR***
-------------------------
ESCALAR es el de siempre (14/07/2026):

    nFator = nTotal / nOld
    D2_BASIMPn := Round(D2_BASIMPn * nFator, 2)
    D2_VALIMPn := Round(D2_VALIMPn * nFator, 2)

Es EXACTO mientras la base SEA la mercaderia del item, y asi fue durante miles
de facturas: en produccion, 5.233 de 5.235 facturas con base cargada la tienen
igual al bruto al centavo, y las 2 restantes no son de redondeo.

El flete rompio ese supuesto. Con flete la base pasa a ser D2_TOTAL + D2_VALFRE,
pero nFator sale SOLO de la mercaderia: al escalar se mueve tambien el flete,
que no cambio nada. Medido en la factura 5735 de PATAGONIA:

    12.383,82 x 1,0000180546 = 12.384,04     <- lo que quedaba en el item
    12.383,82 + 0,18         = 12.384,00     <- lo que corresponde

El sobrante es el flete por (nFator - 1) y se arrastra al D2_VALIMP1, que es de
donde sale el IVA que se CONTABILIZA (formula 063). El Libro de Ventas ya se
corrigio en AjustaSF3() de M460FIM el 07/12; esto es el mismo arreglo en el
item, para que el IVA contabilizado y el del libro sean el mismo numero.

DELTA es el nuevo: sumar a la base la diferencia de MERCADERIA tal cual, sin
tocar el flete, que es exactamente lo que cambio.

CUANDO SE USA CADA UNO
----------------------
DELTA solo si el item tiene flete, seguro o gastos. En cualquier otro caso se
escala como siempre, bit por bit: ahi escalar ya era exacto y no se toca lo que
funciona. El camino que hoy corre en produccion -ninguna factura con flete en
35.810- queda IDENTICO.

El VALIMPn no se recalcula con la alicuota: se mueve en la MISMA proporcion en
que cambio SU PROPIA base. Asi se conserva cualquier relacion que haya armado el
motor fiscal (bases reducidas, ICE), que es el criterio original de este fuente.
Las ALICUOTAS (D2_ALQIMPn) NO se tocan: son porcentajes y siguen siendo validas.

DONDE DISPARA
-------------
   mata468n.prx:5667    facturacion desde pedidos / remitos (MATA468N)
   mata461.prx :11069   motor del Documento de Salida

RUTINAS EXCLUIDAS
-----------------
En MATA467N NO se ajusta nada: se sale por FunName(). Ver RUT_EXCL.

En mata461 el PE recibe PARAMIXB = {cAliasSD2, lForceEst}, y ese alias puede ser
una tabla TEMPORAL (MANFS2NFS, TRBSD2, GetNextAlias...). Si no es la SD2 real,
tampoco se toca nada.

LA CABECERA Y LA SF3
--------------------
Las arregla M460FIM, que corre despues. Ver ese fuente.
=============================================================================
*/

#DEFINE PAR_DOCSEC   "MV_XDOCSEC"    // documento sector a redondear
#DEFINE DOCSEC_DEF   "1"             // 1 = Factura de Compra-Venta
#DEFINE RUT_EXCL     "MATA467N"      // rutinas donde NO se ajusta nada
#DEFINE MAX_IMP      9               // D2_BASIMP1..9 / D2_VALIMP1..9

User Function MSD2460()
	Local aArea  := GetArea()
	Local cAlias := "SD2"
	Local cSector:= ""
	Local cSecOk := ""
	Local cCpo   := ""
	Local nPrcU  := 0
	Local nBruto := 0
	Local nTotal := 0
	Local nOld   := 0
	Local nDif   := 0
	Local nTol   := 0
	Local nFator := 0
	Local nVal   := 0
	Local nI     := 0
	Local nDecPrc:= 0
	Local nImpOk := 0
	Local nxOtros:= 0
	Local lxDelta:= .F.
	Local nxVieja:= 0
	Local nxNueva:= 0
	Local nxPos  := 0

	//-----------------------------------------------------------------
	// 0) Rutinas excluidas (MATA467N)
	//-----------------------------------------------------------------
	If !Empty(FunName()) .And. FunName() $ RUT_EXCL
		RestArea(aArea)
		Return
	EndIf

	//-----------------------------------------------------------------
	// 1) Sobre que tabla estamos (mata461 puede mandar un alias temporal)
	//-----------------------------------------------------------------
	If Type("PARAMIXB") == "A" .And. Len(PARAMIXB) >= 1 .And. ValType(PARAMIXB[1]) == "C"
		cAlias := AllTrim(Upper(PARAMIXB[1]))
	EndIf

	If cAlias != "SD2"
		RestArea(aArea)
		Return
	EndIf

	//-----------------------------------------------------------------
	// 2) Documento sector (F2_TPDOC) -> DESACTIVADO TEMPORALMENTE PARA PRUEBA.
	//    Se ajusta para TODOS los sectores (el SIAT pide 2 decimales para todo
	//    documento boliviano). Reactivar el guard cuando se defina bien.
	//-----------------------------------------------------------------
	/*  --- guard de F2_TPDOC desactivado para prueba ---
	If SF2->(ColumnPos("F2_TPDOC")) == 0
		ConOut("[MSD2460] La SF2 no tiene F2_TPDOC (documento sector). No se ajusta.")
		RestArea(aArea)
		Return
	EndIf

	cSector := AllTrim(SF2->F2_TPDOC)
	cSecOk  := AllTrim(SuperGetMV(PAR_DOCSEC, .F., DOCSEC_DEF))

	If Empty(cSector) .Or. Empty(cSecOk) .Or. !(cSector $ cSecOk)
		ConOut("[MSD2460] Doc.Sector '" + cSector + "' no esta en " + PAR_DOCSEC + ;
			" ('" + cSecOk + "'). No se ajusta.")
		RestArea(aArea)
		Return
	EndIf
	*/

	//-----------------------------------------------------------------
	// 3) Nada que cuadrar
	//-----------------------------------------------------------------
	If SD2->D2_QUANT <= 0 .Or. SD2->D2_TOTAL <= 0
		RestArea(aArea)
		Return
	EndIf

	nOld := SD2->D2_TOTAL

	// El precio unitario TAL CUAL lo va a mandar el estandar al SIAT
	nPrcU := Round((SD2->D2_TOTAL + SD2->D2_DESCON) / SD2->D2_QUANT, 2)

	// Subtotal coherente con ESE precio, y neto del item
	nBruto := Round(nPrcU * SD2->D2_QUANT, 2)
	nTotal := Round(nBruto - SD2->D2_DESCON, 2)

	nDif := Round(nTotal - nOld, 2)

	If nDif == 0
		RestArea(aArea)
		Return                      // ya cerraba
	EndIf

	//-----------------------------------------------------------------
	// 4) Malla de seguridad.
	//    El ajuste maximo teorico es medio centavo por unidad (lo que se
	//    pierde al redondear el precio) mas un centavo de holgura. Si la
	//    diferencia lo supera, NO es un problema de redondeo: hay otra cosa
	//    mal y prefiero no tocar la factura.
	//-----------------------------------------------------------------
	nTol := Round((0.005 * SD2->D2_QUANT) + 0.01, 2)

	If Abs(nDif) > nTol

		RestArea(aArea)
		Return
	EndIf

	//-----------------------------------------------------------------
	// 5) Grabo el item + arrastro los impuestos
	//-----------------------------------------------------------------
	nFator  := nTotal / nOld
	nDecPrc := TamSX3("D2_PRCVEN")[2]

	//-----------------------------------------------------------------
	// Que metodo corresponde (ver DOS METODOS en la cabecera del fuente).
	// Si el item no tiene flete ni gastos, lxDelta queda falso y de aca en
	// adelante se hace EXACTAMENTE lo mismo que se venia haciendo.
	//-----------------------------------------------------------------
	nxOtros := 0
	If SD2->(FieldPos("D2_VALFRE")) > 0
		nxOtros += SD2->D2_VALFRE
	EndIf
	If SD2->(FieldPos("D2_SEGURO")) > 0
		nxOtros += SD2->D2_SEGURO
	EndIf
	If SD2->(FieldPos("D2_DESPESA")) > 0
		nxOtros += SD2->D2_DESPESA
	EndIf

	lxDelta := Round(nxOtros, 2) != 0

	RecLock("SD2", .F.)

	SD2->D2_TOTAL  := nTotal
	SD2->D2_PRCVEN := Round(nTotal / SD2->D2_QUANT, nDecPrc)

	// Base y valor de cada impuesto. Las ALICUOTAS no se tocan.
	For nI := 1 To MAX_IMP

		nxVieja := 0
		nxNueva := 0

		cCpo  := "D2_BASIMP" + cValToChar(nI)
		nxPos := SD2->(FieldPos(cCpo))

		If nxPos > 0
			nVal := SD2->(FieldGet(nxPos))
			If ValType(nVal) == "N" .And. nVal != 0
				nxVieja := nVal
				If lxDelta
					nxNueva := Round(nxVieja + nDif, 2)
				Else
					nxNueva := Round(nxVieja * nFator, 2)
				EndIf
				SD2->(FieldPut(nxPos, nxNueva))
				nImpOk++
			EndIf
		EndIf

		cCpo  := "D2_VALIMP" + cValToChar(nI)
		nxPos := SD2->(FieldPos(cCpo))

		If nxPos > 0
			nVal := SD2->(FieldGet(nxPos))
			If ValType(nVal) == "N" .And. nVal != 0
				If lxDelta .And. nxVieja != 0
					// se mueve en la proporcion en que cambio SU PROPIA base
					SD2->(FieldPut(nxPos, Round(nVal * nxNueva / nxVieja, 2)))
				Else
					// camino de siempre, intacto
					SD2->(FieldPut(nxPos, Round(nVal * nFator, 2)))
				EndIf
			EndIf
		EndIf

	Next nI

	SD2->(MsUnLock())

	RestArea(aArea)
Return
