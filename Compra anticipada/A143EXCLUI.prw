#INCLUDE "PROTHEUS.CH"
#INCLUDE "TOPCONN.CH"

/*/{Protheus.doc} A143EXCLUI
Punto de entrada de MATA143 al EXCLUIR un despacho. Corre con la DBA parada en
el despacho y sus items todavia vivos, ANTES de que el estandar libere la
reserva de la purchase order (MATA143.PRW:2373-2395).

COMPRA ANTICIPADA: si el despacho que se borra es una mitad del par previsto +
real y la otra mitad sigue viva, la reserva de la PO no se libera: pasa a la
otra.

POR QUE (20/10/2026)
Para la purchase order, el previsto y su real cuentan como UN SOLO despacho: la
PO queda reservada desde que se incluye el previsto hasta que se genera el real,
para que nadie mas la tome mientras la mercaderia viene en camino. Lo arman
tres fuentes:

   MT143SD1    al generar la FOB del previsto compensa lo que libera el
               estandar: la reserva sigue
   DESPREAL    al crear el real no reserva de nuevo: la hereda del previsto
   A143EXCLUI  al borrar una mitad con la otra viva, compensa lo que libera el
               estandar: la reserva pasa a la otra

Los dos casos:

   se borra el REAL -solo se puede si no genero documentos- y el previsto existe
      -> la PO vuelve a quedar reservada para el previsto, que sigue esperando
         su real. Si despues se vuelve a correr DESPREAL, el nuevo real la
         hereda otra vez.

   se borra el PREVISTO -solo se puede si no tiene documentos- y su real existe
      -> la reserva sigue siendo del real.

Si la otra mitad ya no existe no se compensa nada, y el estandar libera la PO
como con cualquier despacho. Un despacho que no es del circuito no se toca.

Se compensa exactamente lo que el estandar libera a continuacion: cada item del
despacho con pedido de compra, por su DBC_QUANT. Si el real se modifico con otra
cantidad antes de borrarlo, vuelve al previsto la cantidad del real; el bloque
20 de CPAN_VERIFICA.sql lo muestra.

Nunca impide el borrado: siempre devuelve .T. Y no mueve la DBA: el estandar
borra el registro en el que este parada (MATA143.PRW:2413).

@type user function
@author Etcheverry
@since 20/10/2026
@return logical, siempre .T.
/*/
User Function A143EXCLUI()

	Local axArea := GetArea()
	Local cxHawb := ""
	Local cxTipo := ""
	Local cxPrev := ""
	Local lxPar  := .F.

	If Select("DBA") == 0 .Or. DBA->(Eof())
		RestArea(axArea)
		Return .T.
	EndIf

	If DBA->(FieldPos("DBA_XTPDES")) == 0 .Or. DBA->(FieldPos("DBA_XDESPV")) == 0
		RestArea(axArea)
		Return .T.
	EndIf

	cxHawb := DBA->DBA_HAWB
	cxTipo := AllTrim(DBA->DBA_XTPDES)
	cxPrev := DBA->DBA_XDESPV

	//-- La otra mitad se busca por consulta y no posicionando la DBA, para no
	//-- mover el registro que el estandar esta por borrar.
	Do Case
	Case cxTipo == "R" .And. !Empty(cxPrev)
		lxPar := xExiste(cxPrev)
	Case cxTipo == "P"
		lxPar := xTieneRe(cxHawb)
	EndCase

	If lxPar
		xRetiene(cxHawb)
	EndIf

	RestArea(axArea)

Return .T.

/*/{Protheus.doc} xExiste
Indica si un despacho existe y no esta borrado.

@type static function
@param cxHawb, caracter, numero de despacho
@return logical, .T. si existe
/*/
Static Function xExiste(cxHawb)

	Local lxRet := .F.
	Local cxAls := GetNextAlias()

	BeginSql Alias cxAls
		SELECT COUNT(*) AS CANT
		  FROM %Table:DBA% DBA
		 WHERE DBA.DBA_FILIAL = %xFilial:DBA%
		   AND DBA.DBA_HAWB = %Exp:cxHawb%
		   AND DBA.%NotDel%
	EndSql

	lxRet := !(cxAls)->(Eof()) .And. (cxAls)->CANT > 0

	(cxAls)->(dbCloseArea())

Return lxRet

/*/{Protheus.doc} xTieneRe
Indica si un despacho previsto tiene un despacho real vivo vinculado. Misma
consulta que xBscRea de DESPREAL.

@type static function
@param cxHawb, caracter, HAWB del previsto
@return logical, .T. si tiene real
/*/
Static Function xTieneRe(cxHawb)

	Local lxRet := .F.
	Local cxAls := GetNextAlias()

	BeginSql Alias cxAls
		SELECT COUNT(*) AS CANT
		  FROM %Table:DBA% DBA
		 WHERE DBA.DBA_FILIAL = %xFilial:DBA%
		   AND DBA.DBA_XDESPV = %Exp:cxHawb%
		   AND DBA.%NotDel%
	EndSql

	lxRet := !(cxAls)->(Eof()) .And. (cxAls)->CANT > 0

	(cxAls)->(dbCloseArea())

Return lxRet

/*/{Protheus.doc} xRetiene
Compensa, item por item, la reserva que el estandar va a liberar al borrar el
despacho: misma condicion y misma busqueda que MATA143.PRW:2390-2395.

@type static function
@param cxHawb, caracter, despacho que se esta borrando
@return nil
/*/
Static Function xRetiene(cxHawb)

	Local axArea := GetArea()
	Local axArDC := {}
	Local axArC7 := {}
	Local cxChv  := ""

	If (Select("DBC") == 0 .And. !ChkFile("DBC", .F.)) .Or. ;
	   (Select("SC7") == 0 .And. !ChkFile("SC7", .F.))
		RestArea(axArea)
		Return
	EndIf

	axArDC := DBC->(GetArea())
	axArC7 := SC7->(GetArea())

	cxChv := xFilial("DBC") + cxHawb

	DBC->(dbSetOrder(1)) //-- DBC_FILIAL + DBC_HAWB + DBC_ITDOC + DBC_ITEM
	DBC->(MsSeek(cxChv))

	SC7->(dbSetOrder(1)) //-- C7_FILIAL + C7_NUM + C7_ITEM + C7_SEQUEN

	While !DBC->(Eof()) .And. DBC->(DBC_FILIAL + DBC_HAWB) == cxChv

		If !Empty(DBC->(DBC_PEDIDO + DBC_ITEMPC))
			If SC7->(MsSeek(xFilial("SC7") + DBC->(DBC_PEDIDO + DBC_ITEMPC)))
				RecLock("SC7", .F.)
				SC7->C7_QTDACLA += DBC->DBC_QUANT
				SC7->(MsUnlock())
			EndIf
		EndIf

		DBC->(dbSkip())

	EndDo

	RestArea(axArC7)
	RestArea(axArDC)
	RestArea(axArea)

Return
