#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} MT410ACE
Punto de entrada de acceso del pedido de venta: el estandar lo ejecuta antes de
abrir la pantalla al MODIFICAR, COPIAR, VER y BORRAR un pedido
(mata410.prx:1709-1711 en la modificacion) y sigue solo si devuelve .T.

COMPRA ANTICIPADA (05/11/2026): engancha F7 a la consulta de saldo de venta con
entrega futura, U_CASALF7 (CASALDO.prw). En la inclusion la engancha M410INIC,
porque este punto de entrada no corre al incluir.

NO RESTRINGE EL ACCESO: devuelve siempre .T. Si algun dia hiciera falta
controlar el acceso al pedido, va aca, sumado a lo que ya hace.

@type user function
@author Etcheverry
@since 05/11/2026
@param PARAMIXB[1], numeric, operacion del pedido
@return logical, siempre .T.
/*/
User Function MT410ACE()

	SetKey(118, {|| U_CASALF7()})   //-- 118 = F7

Return .T.
