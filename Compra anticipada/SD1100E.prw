#INCLUDE "PROTHEUS.CH"

/*/{Protheus.doc} SD1100E
Punto de entrada de la EXCLUSION de un item del documento de entrada.

Borra la fila de ZY1 que ese item habia generado.

POR QUE HACE FALTA UN PUNTO DE ENTRADA APARTE
`SD1100I` y `SD1100E` son dos puntos de entrada distintos del estandar:

   mata103.prw:15069   SD1100I   al INCLUIR o alterar
   mata103.prw:16234   SD1100E   al EXCLUIR

`SD1100I` tiene adentro un `If SD1->(Deleted())` que parecia cubrir el borrado,
pero no sirve para esto: en la exclusion ese punto de entrada **no se ejecuta**,
asi que el guard nunca llega a correr. Sin este fuente, borrar un documento de
entrada dejaria sus filas de ZY1 vivas y el saldo quedaria formado por
mercaderia de un documento que ya no existe.

Es el mismo caso que en el pedido de venta: `MTA410T` no corre al excluir y por
eso existe `MA410DEL`.

En Bolivia este punto de entrada corre solo para la FOB (documento tipo 10).
Para el flete y los gastos (tipos 14 y 13) el estandar ejecuta LOCXPE28, que
llama a esta misma funcion.

LA RESERVA DE LA PURCHASE ORDER NO SE TOCA ACA (20/10/2026)
Al borrar el documento de la FOB de un previsto el estandar no le devuelve
reserva a la PO, porque el item del documento no tiene pedido (MT143SD1 se lo
saca). Hubo una version de este fuente que la devolvia, cuando el previsto
liberaba la reserva al generar. Desde el 20/10/2026 el previsto NO la libera
(MT143SD1 compensa la liberacion), asi que al borrar no hay nada que devolver:
la PO sigue reservada para el despacho, que vuelve a quedar abierto. Devolverla
aca la reservaria dos veces.

NO SE PREGUNTA SI SIGUE SIENDO NUESTRO
Si hay una fila para ese documento e item, se va. No se verifica si el despacho
sigue marcado como previsto ni si el parametro esta encendido para decidir el
borrado: una fila cuyo documento desaparecio no tiene por que sobrevivir, se
mire por donde se mire. Lo unico que se respeta es el interruptor general, para
que con el circuito apagado este fuente no toque nada.

@type user function
@author Etcheverry
@since 20/10/2026
@return nil
/*/
User Function SD1100E()

	Local axArea  := GetArea()
	Local cxChave := ""

	If Upper(AllTrim(GetNewPar("MV_XCANTIC", "N"))) <> "S"
		Return
	EndIf

	If Select("SD1") == 0
		RestArea(axArea)
		Return
	EndIf

	If Select("ZY1") == 0 .And. !ChkFile("ZY1", .F.)
		RestArea(axArea)
		Return
	EndIf

	If Empty(SD1->D1_DOC)
		RestArea(axArea)
		Return
	EndIf

	//-- La clave se arma con los tamanos de ZY1, no con los de SD1. ZY1_DOC se
	//-- dimensiono a partir de D1_DOC asi que normalmente coinciden, pero
	//-- depender de eso es lo que ya fallo dos veces en este desarrollo: el ==
	//-- de AdvPL entre cadenas de largo distinto es siempre falso.
	cxChave := xFilial("ZY1") + ;
	           PadR(AllTrim(SD1->D1_DOC)  , TamSX3("ZY1_DOC")[1])    + ;
	           PadR(AllTrim(SD1->D1_SERIE), TamSX3("ZY1_SERIE")[1])  + ;
	           PadR(AllTrim(SD1->D1_ITEM) , TamSX3("ZY1_ITEMDO")[1])

	ZY1->(dbSetOrder(3)) //-- ZY1_FILIAL + ZY1_DOC + ZY1_SERIE + ZY1_ITEMDO

	While ZY1->(MsSeek(cxChave))
		RecLock("ZY1", .F.)
		ZY1->(dbDelete())
		ZY1->(MsUnlock())
	EndDo

	RestArea(axArea)

Return
