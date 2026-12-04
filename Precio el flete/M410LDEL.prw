#Include 'Protheus.ch'
#Include 'ParmType.ch'

/*
=============================================================================
=== PE       = M410lDel = Autor = ERICK ETCHEVERRY = Fecha = 18/09/2026   ===
=============================================================================
=== Desc.    = Recalcula el flete cuando se borra o se restaura una linea  ===
===          = del Pedido de Venta.                                        ===
=============================================================================
=== Por que  = Borrar un item cambia el peso del pedido, y cambiar el peso ===
===          = puede cambiar el camion, la tarifa y por lo tanto el flete  ===
===          = de TODAS las lineas que quedan. Sin este enganche el pedido ===
===          = se graba con el flete de una linea que ya no esta.          ===
===          =                                                             ===
===          = El estandar lo llama dentro de A410ValDel (MATV410A.prw)    ===
===          = ANTES de marcar la linea. Por eso se le pasa el numero de   ===
===          = linea a U_FlRecal: la rutina cuenta esa linea al reves de   ===
===          = como se ve -la que esta viva la ignora, la que estaba       ===
===          = borrada la suma- y asi el total sale como va a quedar y no  ===
===          = como esta en este instante. Eso cubre tambien el caso de    ===
===          = restaurar una linea borrada, que pasa por el mismo lugar.   ===
=============================================================================
=== Ojo      = El pie del pedido no siempre se redibuja al borrar. El      ===
===          = importe grabado es el correcto; si la pantalla quedara      ===
===          = mostrando el anterior, se acomoda sola al confirmar la      ===
===          = linea siguiente.                                            ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=============================================================================
*/

User Function M410lDel()

	Local lxRet := .T.

	// El estandar manda su propio resultado adentro de un array: si ya venia
	// en falso, la linea no se borra y no hay nada que recalcular.
	If ValType(PARAMIXB) == "A" .And. Len(PARAMIXB) >= 1 .And. ValType(PARAMIXB[1]) == "L"
		lxRet := PARAMIXB[1]
	EndIf

	If lxRet .And. Type("n") == "N"
		U_FlRecal(n)
	EndIf

Return lxRet
