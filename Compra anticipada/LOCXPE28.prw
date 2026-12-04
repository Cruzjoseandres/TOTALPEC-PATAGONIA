#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} LOCXPE28
Punto de entrada de la localizacion que corre ANTES de borrar cada item de un
documento de entrada.

COMPRA ANTICIPADA: hace por las invoices de flete y de gastos lo mismo que
SD1100E hace por la FOB: borrar la fila de ZY1 de ese item. Toda la logica esta
en SD1100E; este fuente solo decide si corresponde llamarla.

Es la pareja de LOCXPE14 y existe por la misma razon. Para los documentos tipo
13 (gastos) y 14 (flete) MontaPE no asigna SD1100E en la posicion 28
(LocxNF.PRW:9309-9310), asi que al borrarlos el estandar ejecuta el nombre de
reserva, LOCXPE28 (LocxNF.PRW:12364). Sin este fuente, borrar una invoice de
gastos dejaria su fila FP viva en ZY1 y el costo del producto seguiria sumando
un gasto que ya no existe.

Corre dentro de LocxDelNF con la SD1 posicionada en el item que se va a borrar,
igual que SD1100E en la FOB.

@type user function
@author Etcheverry
@since 20/10/2026
@return nil
/*/
User Function LOCXPE28()

	If !xEsGasto()
		Return
	EndIf

	U_SD1100E()

Return

/*/{Protheus.doc} xEsGasto
Indica si el documento que se esta borrando es de flete (14) o de gastos (13).

Igual que en LOCXPE14: primero aCfgNf[1], y si no esta a la vista el tipo del
item. Aca no se exige la SD1 como area activa porque la posicion 28 solo se
dispara desde el borrado de items de SD1 (LocxNF.PRW:12364).

@type static function
@return logical, .T. si es tipo 13 o 14
/*/
Static Function xEsGasto()

	Local nxTipo := 0

	If Type("aCfgNf") == "A" .And. Len(aCfgNf) >= 1 .And. ValType(aCfgNf[1]) == "N"
		nxTipo := aCfgNf[1]
	ElseIf Select("SD1") > 0 .And. SD1->(FieldPos("D1_TIPODOC")) > 0
		nxTipo := Val(SD1->D1_TIPODOC)
	EndIf

Return ( nxTipo == 13 .Or. nxTipo == 14 )
