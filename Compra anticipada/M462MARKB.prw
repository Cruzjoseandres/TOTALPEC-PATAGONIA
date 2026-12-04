#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} M462MARKB
Punto de entrada de la marcacion de items en la generacion de remitos.

ANULADO el 12/10/2026. Devuelve siempre .T.

QUE HACIA Y POR QUE NO PUEDE SEGUIR
Cuando el pedido era de venta futura y de compra anticipada
-C5_DOCGER == '3' .and. C5_XTPED == '3'- exigia que el item vendiera del almacen
de MV_XDEPENT (default VE00) y si no, no dejaba seleccionarlo:

   MSGINFO("El item del pedido no se puede seleccionar, el deposito de salida
            no es el deposito VE")

Pertenecia al circuito ANTERIOR de compra anticipada, donde la mercaderia se
transferia a un almacen de salida antes de entregarla. Ese circuito nunca se
llego a usar y se retira.

El valor '3' de C5_XTPED se reusa ahora para la compra anticipada nueva, cuyo
almacen es el de MV_XALMCA y no el de MV_XDEPENT. Con este punto de entrada en
pie, ningun item del circuito se podria seleccionar para generar el remito.

Era lo UNICO que hacia la funcion, asi que no queda nada que conservar.

POR QUE UN STUB Y NO BORRAR EL FUENTE
La funcion ya esta compilada en el RPO: mover o borrar el .prw no la
descompila. Hay que compilar esta version encima para neutralizarla.

El original quedo en COMPRA ANTICIPADA\retirados\ para poder volver atras.

@type user function
@author Etcheverry
@since 12/10/2026
@return logical, siempre .T.
/*/
User Function M462MARKB()
Return .T.
