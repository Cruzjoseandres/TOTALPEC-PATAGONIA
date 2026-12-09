#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} CAPV
Indica si la linea del documento de entrada que se esta contabilizando es de un
DESPACHO PREVISTO de compra anticipada. Se usa en las formulas de valor de la CT5
(asientos estandarizados 650 y 655) para que el previsto NO contabilice:

   IIF(!U_CAPV().AND.<condicion original>, <valor>, 0)

Por que: el despacho previsto registra una importacion que todavia no ocurrio.
Sus TES no mueven stock ni financiero, pero las formulas del 650 no miran eso y
el documento generaba Debe inventario (B1_CONTA) / Haber proveedores. Con la
funcion, el valor da cero y el asiento no se genera. El 655 (reversion al borrar)
lleva la misma condicion, para no revertir un asiento que nunca existio.

Como se reconoce el previsto: por la TES de la linea, que tiene que ser la de
compra prevista (MV_XTESCA) o la de gasto previsto (MV_XTESGA). No sirve la serie
(el despacho real tambien sale con CF/FP) ni el despacho (las facturas de flete,
tipo 14, quedan sin F1_HAWB). El despacho real usa otras TES y contabiliza normal.

El nombre es corto a proposito: CT5_VLR01 tiene 250 caracteres y la 655/001 queda
justo en 250 con la condicion agregada.

Compilar ANTES de cambiar la CT5: si la formula llama a una funcion que no esta en
el RPO, el asiento da error.

@type user function
@author Etcheverry
@since 05/12/2026
@return logical, .T. si la linea (SD1) es del despacho previsto
/*/
User Function CAPV()

	Local cxTes   := ""
	Local cxLista := ""

	If Select("SD1") == 0
		Return .F.
	EndIf

	cxTes := AllTrim(SD1->D1_TES)
	If Empty(cxTes)
		Return .F.
	EndIf

	cxLista := "|" + AllTrim(GetNewPar("MV_XTESCA", "")) + "|" + AllTrim(GetNewPar("MV_XTESGA", "")) + "|"

Return ( ("|" + cxTes + "|") $ cxLista )