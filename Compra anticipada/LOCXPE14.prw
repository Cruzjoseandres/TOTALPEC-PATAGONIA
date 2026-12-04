#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} LOCXPE14
Punto de entrada de la localizacion que corre DESPUES de grabar cada item de un
documento de entrada y todas sus actualizaciones.

COMPRA ANTICIPADA: hace por las invoices de flete y de gastos lo mismo que
SD1100I hace por la FOB: escribir su fila en ZY1. Toda la logica esta en
SD1100I; este fuente solo decide si corresponde llamarla.

POR QUE HACE FALTA (20/10/2026)
En Bolivia el documento de entrada se graba por LocxNF, y LocxNF elige que punto
de entrada ejecutar en cada momento segun el TIPO de documento (MontaPE,
LocxNF.PRW:9129). MATA143 genera cada invoice del despacho con un tipo distinto
(MATA143.PRW:5284 y 5597-5601):

   invoice 5        FOB                  F1_TIPODOC 10  ->  SD1100I
   invoice 6, 7, D  flete, seguro, DUA   F1_TIPODOC 14  ->  ninguno
   invoice A        gastos               F1_TIPODOC 13  ->  ninguno

Para los tipos 13 y 14 MontaPE no asigna SD1100I (LocxNF.PRW:9309-9310), asi que
ese punto de entrada nunca corria para las invoices de gastos y su fila FP no se
escribia. No fallaba nada: simplemente no se ejecutaba.

Lo que MontaPE si hace es dejar en cada posicion un nombre de reserva, LOCXPE
mas el numero de posicion, que se ejecuta cuando la posicion no tiene uno propio
(LocxNF2.PRW:7848-7851). La posicion 14 es "despues de grabar el SD1 y todas sus
actualizaciones" (LocxNF.PRW:5535), la misma en la que corre SD1100I para la
FOB, y llega con la SD1 posicionada en el item recien grabado.

POR QUE EL FILTRO
LOCXPE14 corre para CUALQUIER documento de la localizacion que no tenga un punto
de entrada propio en la posicion 14, incluidas las facturas de venta, que graban
SD2. En esos casos la SD1 queda parada en cualquier registro viejo y SD1100I
trabajaria sobre un item que no es el que se esta grabando. Por eso solo se
actua con documentos tipo 13 y 14. Para el tipo 10 el estandar ya llama a
SD1100I y este fuente ni siquiera se ejecuta, asi que no hay doble escritura.

@type user function
@author Etcheverry
@since 20/10/2026
@return nil
/*/
User Function LOCXPE14()

	If !xEsGasto()
		Return
	EndIf

	U_SD1100I("LOCXPE14")

Return

/*/{Protheus.doc} xEsGasto
Indica si el documento que se esta grabando es de flete (14) o de gastos (13).

El tipo se toma de la configuracion del documento que arma LocxNF, aCfgNf[1],
que es Private en LOCXNF (LocxNF.PRW:526) y es lo mismo que usa LOCXPE11. Si no
estuviera a la vista se cae al tipo del item, pero solo con la SD1 como area
activa: el estandar la selecciona justo antes de este punto de entrada
(LocxNF.PRW:5534), y si es otra es que el documento no es de entrada.

@type static function
@return logical, .T. si es tipo 13 o 14
/*/
Static Function xEsGasto()

	Local nxTipo := 0

	If Type("aCfgNf") == "A" .And. Len(aCfgNf) >= 1 .And. ValType(aCfgNf[1]) == "N"
		nxTipo := aCfgNf[1]
	ElseIf Alias() == "SD1" .And. SD1->(FieldPos("D1_TIPODOC")) > 0
		nxTipo := Val(SD1->D1_TIPODOC)
	EndIf

Return ( nxTipo == 13 .Or. nxTipo == 14 )
