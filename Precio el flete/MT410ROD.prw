#include 'protheus.ch'
#include 'parmtype.ch'

/*
=============================================================================
===PE        = MT410ROD   =Autor = ERICK ETCHEVERRY  =Fecha = 14/10/2026  ===
=============================================================================
===Desc.     = Punto de entrada del RODAPE del Pedido de Venta.           ===
===          = Se dispara desde Ma410Rodap (MATN410:241) en CADA          ===
===          = recalculo del pie.                                         ===
===          =                                                            ===
===          = Hace DOS cosas:                                            ===
===          =   1) Pinta los cuatro valores de siempre (ver OJO).        ===
===          =   2) Crea -la primera vez- y refresca el FLETE del pie.    ===
===          =                                                            ===
===          = Toda la logica esta en FLRODAP.prw. Aca solo se encadena,  ===
===          = para que este PE siga sirviendo si manana hay que colgarle ===
===          = otra cosa al pie.                                          ===
===          =                                                            ===
===OJO       = ESTE PE REEMPLAZA AL Eval DEL ESTANDAR. Si no se evalua el ===
===          = Cargo, el pie queda EN BLANCO: ni cliente, ni total, ni    ===
===          = descuento. Por eso es lo PRIMERO que se hace, antes de     ===
===          = cualquier otra cosa y sin ningun If adelante.              ===
===          =                                                            ===
===          = Se pasan los numeros tal cual, que es lo que hace el       ===
===          = estandar para Bolivia (MATN410:266). La rama con Transform ===
===          = de la linea 244 es solo para CHI|PAR.                      ===
===          =                                                            ===
===          = PARAMIXB:                                                  ===
===          =   [1] bCargo   code block que pinta los 4 SAY del pie      ===
===          =   [2] cCliente                                             ===
===          =   [3] nTotal   bruto (nTotPed + nTotDes)                   ===
===          =   [4] nTotDes  descuentos                                  ===
===          =   [5] nTotPed  total final, el que se ve en el '='         ===
=============================================================================
===Uso       = TOTALPEC - MIT044 Composicion de Precio y Flete            ===
=============================================================================
*/
User Function MT410ROD()

	Local bxCargo := PARAMIXB[1]
	Local cxCli   := PARAMIXB[2]
	Local nxTotBr := PARAMIXB[3]
	Local nxTotDe := PARAMIXB[4]
	Local nxTotPe := PARAMIXB[5]

	// 1) Pie estandar. OBLIGATORIO: este PE reemplaza al Eval del padrao.
	Eval(bxCargo, cxCli, nxTotBr, nxTotDe, nxTotPe)

	// 2) El total del pie, a FLRODAP.
	//
	//    nxTotPe es el numero del '=': lo que se cobra, CON el flete adentro
	//    (Ma410Rodap hace nTotPed += M->C5_FRETE en MATN410:223, antes de
	//    llamar a este PE en la 241). Es un parametro de Ma410Rodap, o sea
	//    una local del estandar: ACA es el unico lugar donde esta a la mano.
	//    FLRODAP lo guarda en una Static suya, sin publicar nada.
	If FindFunction('U_FlRodTt')
		U_FlRodTt(nxTotPe)
	EndIf

	// 3) El flete. FlRodCr se auto-protege: si ya esta creado, no hace nada.
	If FindFunction('U_FlRodCr')
		U_FlRodCr()
	EndIf

	If FindFunction('U_FlRodap')
		U_FlRodap()
	EndIf

Return
