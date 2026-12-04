#include 'protheus.ch'
#include 'parmtype.ch'
#Include "TopConn.ch"

/*
=============================================================================
=== PE        = MTA410T                                                   ===
=== Autor     = Erick Etcheverry                      Fecha = 11/12/17    ===
=== Desc.     = Ejecutado DESPUES de la grabacion del pedido de venta     ===
=== Uso       = Totvs / TOTALPEC                                          ===
=============================================================================

OJO CON EL NOMBRE: el encabezado original decia "antes de la grabacion" y es
al reves. MATN410.prw:1574 lo llama DESPUES de escribir la SC5 y la SC6, ya
fuera del loop de los items -que cierra en la 1547- y pasados MaAvalSC5 y el
ConfirmSX8() de la inclusion. Corre UNA sola vez por pedido.

Y NO CORRE AL EXCLUIR: la llamada esta condicionada a nOpcao <> 3, y 3 es el
borrado. Por eso el circuito de compra anticipada necesita ademas MA410DEL,
que es donde se borran las filas VF de un pedido eliminado.
=============================================================================
*/

User Function MTA410T
	Local aArea    := GetArea()
	Local aBloqueio	:= {{"","","","","","","",""}}
	Local aPvlNfs		:= {}
	Local lSegPed	:= FWIsInCallStack("A468RemFut")

	if lSegPed
		Ft210Proc()///si es segundo pedido que libere por regla
		Ma410LbNfs(2,@aPvlNfs,@aBloqueio)  //libera sino esta liberadoF
	endif

	/*
	---- Compra Anticipada (MIT044 Bloque 3) --------------------------------
	Escribe las filas VF en ZY1, con el costo previsto unitario congelado.

	Va DESPUES del bloque del segundo pedido y no adentro: U_CAGRVVF detecta
	por su cuenta si es el remito -con el mismo FWIsInCallStack de arriba- y en
	ese caso no escribe nada, porque el saldo ya se consumio al grabar el
	primer pedido.

	Es idempotente: borra las filas VF del pedido y las vuelve a escribir, asi
	que modificar un pedido no duplica filas. Y borra siempre, incluso si al
	pedido le cambiaron el tipo y dejo de ser de compra anticipada.

	Con MV_XCANTIC en N no hace nada.
	------------------------------------------------------------------------
	*/
	If FindFunction("U_CAGRVVF")
		U_CAGRVVF()
	EndIf

	RestArea(aArea)
return

Static Function Ft210Proc()
	Local aArea     := GetArea()
	Local aAreaSC6  := SC6->(GetArea())

	Begin Transaction
		MaAvalSC5("SC5",9)
	End Transaction

	RestArea(aAreaSC6)
	RestArea(aArea)

Return
