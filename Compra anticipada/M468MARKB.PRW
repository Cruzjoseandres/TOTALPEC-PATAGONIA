#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} M468MARKB
Punto de entrada de la marcacion de items en la generacion de documentos.

ANULADO el 12/10/2026. Devuelve siempre .T.

QUE HACIA Y POR QUE NO PUEDE SEGUIR
Cuando el pedido era de venta futura y de compra anticipada
-C5_DOCGER == '3' .and. C5_XTPED == '3'- cortaba con

   alert("Rutina no permitida para generar pedido de este tipo")
   lRet = .f.

o sea que PROHIBIA generar el documento desde MATA468 para ese tipo de pedido.
Pertenecia al circuito ANTERIOR de compra anticipada, que nunca se llego a usar
y se retira.

El valor '3' de C5_XTPED se reusa ahora para la compra anticipada nueva, y esa
si se apoya en MATA468: el segundo pedido -el remito que entrega la mercaderia
cuando llego- se genera justamente por ahi. Con este punto de entrada en pie, el
circuito quedaria cortado en la mitad que lo hace funcionar.

El resto del cuerpo ya estaba comentado desde antes: los dos For nX que
recorrian aRecnoTRB estaban anulados, asi que lo unico vivo era el alert.

POR QUE UN STUB Y NO BORRAR EL FUENTE
La funcion ya esta compilada en el RPO: mover o borrar el .prw no la
descompila. Hay que compilar esta version encima para neutralizarla. La
alternativa es borrar la funcion del repositorio, que hace lo mismo pero no deja
rastro de por que.

El original quedo en COMPRA ANTICIPADA\retirados\ para poder volver atras.

@type user function
@author Etcheverry
@since 12/10/2026
@return logical, siempre .T.
/*/
User Function M468MARKB()
Return .T.
