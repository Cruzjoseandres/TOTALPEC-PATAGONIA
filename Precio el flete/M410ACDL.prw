#Include 'Protheus.ch'
#Include 'ParmType.ch'

/*
=============================================================================
=== PE       = M410ACDL = Autor = ERICK ETCHEVERRY = Fecha = 18/09/2026   ===
=============================================================================
=== Desc.    = Recalcula el flete por peso cada vez que se confirma una    ===
===          = linea del Pedido de Venta.                                  ===
===          =                                                             ===
===          = Toda la logica esta en U_FlRecal(), en FLETEPV.prw. Aca no  ===
===          = hay nada mas que el enganche.                               ===
=============================================================================
=== Por que  = El estandar lo llama dentro de A410LinOk (MATV410A.prw),    ===
=== este PE  = justo DESPUES de M410LIOK y justo ANTES de Ma410Rodap.      ===
===          = Ese lugar es el que sirve:                                  ===
===          =                                                             ===
===          =   - corre con la linea ya validada y ya volcada a aCols     ===
===          =   - corre tambien en ejecucion automatica, porque el        ===
===          =     estandar pasa A410LinOk a MsGetDAuto                    ===
===          =   - el pie del pedido se dibuja despues, asi que el total   ===
===          =     ya sale con el flete nuevo sin refrescar nada a mano    ===
===          =                                                             ===
===          = Y sobre todo: M410LIOK en TOTALPEC YA ESTA OCUPADO con la   ===
===          = validacion de lote, de cuentas contables y del segundo      ===
===          = pedido de venta futura, y la etapa de precio le va a sumar  ===
===          = su propio control de descuentos. Colgar el flete de un      ===
===          = punto libre lo deja probar, apagar y sacar por separado,    ===
===          = que es como la MIT044 pide que se implementen los tres      ===
===          = bloques.                                                    ===
=============================================================================
=== Ojo      = Si en este ambiente M410ACDL no llegara a dispararse -se    ===
===          = ve enseguida: el log no registra nada y el pedido queda con ===
===          = flete cero- la alternativa es agregar una sola linea al     ===
===          = M410LiOk.tlpp que ya existe:                                ===
===          =                                                             ===
===          =     _lRet := _lRet .And. U_FlRecal()                        ===
===          =                                                             ===
===          = antes de su Return. Esta en el documento de Desarrollo.     ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=============================================================================
*/

User Function M410ACDL()

	// U_FlRecal devuelve siempre .T.: un problema de flete avisa y queda
	// registrado, pero no rechaza la linea. Se respeta igual el valor por si
	// algun dia eso cambia.
	Local lxRet := .T.

	lxRet := U_FlRecal()

Return lxRet
