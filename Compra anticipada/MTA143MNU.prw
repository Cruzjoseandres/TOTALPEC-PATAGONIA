#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} MTA143MNU
Punto de entrada de MATA143 que agrega opciones al menu del browse (aRotina).

COMPRA ANTICIPADA: agrega "Generar despacho real", que crea el despacho real a
partir del despacho previsto posicionado (U_DESPREAL).

El estandar lo ejecuta dentro de MenuDef(), cuando el aRotina ya esta armado
(MATA143.PRW:3509), asi que alcanza con un aAdd.

Se usa este PE y no MT143BRW para que COMPRA ANTICIPADA no comparta fuente con
ningun otro desarrollo sobre MATA143.

El tipo de operacion es 3 (inclusion) porque la rutina crea un registro: si el
ambiente tiene control de accesos por opcion de menu, hace falta permiso de
inclusion para usarla.

@type user function
@author Etcheverry
@since 06/10/2026
@return logical, siempre .T.
/*/
User Function MTA143MNU()

	If Type("aRotina") == "A"
		aAdd(aRotina, {"Generar despacho real", "U_DESPREAL", 0, 3, 0, .F.})
	EndIf

Return .T.
