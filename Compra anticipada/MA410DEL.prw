#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} MA410DEL
Punto de entrada de la exclusion del pedido de venta.

Existe solo para borrar las filas VF de ZY1 cuando se elimina un pedido.

POR QUE HACE FALTA UN PUNTO DE ENTRADA APARTE
Las filas VF se escriben desde MTA410T, pero ese punto de entrada NO corre en la
exclusion: MATN410.prw:1574 lo condiciona a nOpcao <> 3, y 3 es justamente el
borrado. Sin este punto de entrada, eliminar un pedido dejaria sus filas VF
vivas y el saldo de ZY1 quedaria consumido por un pedido que ya no existe, con
lo cual la mercaderia liberada no se podria volver a vender.

MA410DEL corre dentro del loop de los items (MATN410.prw:1493), asi que puede
llamarse mas de una vez por pedido. No importa: U_CABORVF borra por numero de
pedido, la primera llamada se lleva todas las filas y las siguientes no
encuentran nada.

El punto de entrada estaba libre en TOTALPEC. La logica no vive aca sino en
CAVLDPV.prw, con el resto del circuito de venta, para que todo lo que escribe y
borra ZY1 este en un solo lugar.

@type user function
@author Etcheverry
@since 12/10/2026
@return nil
/*/
User Function MA410DEL()

	//-- Con MV_XCANTIC en N la funcion no hace nada. El FindFunction permite
	//-- que este punto de entrada quede compilado aunque CAVLDPV todavia no.
	If FindFunction("U_CABORVF")
		U_CABORVF()
	EndIf

Return
