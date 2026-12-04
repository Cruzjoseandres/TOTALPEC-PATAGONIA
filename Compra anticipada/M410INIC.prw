#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} M410INIC
Punto de entrada que corre antes de abrir la pantalla de INCLUSION del pedido de
venta (mata410.prx:1212).

05/11/2026: engancha F7 a la consulta de saldo de venta con entrega futura,
U_CASALF7 (CASALDO.prw). Para modificar, copiar y ver, la engancha MT410ACE.

HISTORIA
Del 12/10/2026 al 05/11/2026 estuvo ANULADO (vacio). Antes, en el circuito
ANTERIOR de compra anticipada, enganchaba F7 a una consulta de lote:

   SetKey(118, {|| IIF(M->C5_XTPED == '3' .AND. M->C5_DOCGER == '3',
                       U_UF4Lote(...),
                       alert("Tipo de pedido no es compra anticipada")) })

Ese circuito controlaba el saldo por lote en la SB8 y nunca se llego a usar. El
circuito nuevo no usa lote: el saldo es por producto, contra ZY1. Por eso F7
vuelve a tener uso, ahora para mostrar ese saldo. El original quedo en
COMPRA ANTICIPADA\retirados\.

La linea del vendedor -M->C5_VEND1 := u_GFATV302()- ya estaba comentada en el
original, asi que no se pierde nada.

@type user function
@author Etcheverry
@since 12/10/2026
@return nil
/*/
User Function M410INIC()

	SetKey(118, {|| U_CASALF7()})   //-- 118 = F7

Return
