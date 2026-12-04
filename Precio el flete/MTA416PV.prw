
#INCLUDE 'RWMAKE.CH'
/*/{Protheus.doc} MTA416PV
Punto de Entrada que se ejecuta al Efectuar Presupuesto (SCJ -> SC5)
Rellena campos del Pedido de Venta (SC5) desde el Presupuesto (SCJ)
y ejecuta manualmente algunos de los disparadores (SX7) de SC5.

@author  MARIO PEREYRA
@since   2026
@version 1.1
@type    User Function
@update  20/02/2026 - MIT006-128: agregar CJ_TABELA y CJ_CONDPAG para corregir
                      lista de precios y condicion de pago al efectivizar presupuesto
/*/
User Function MTA416PV
	Local nI := PARAMIXB ///linea en el pedido
	Local cNumOrc
	Local aAreaSCK
	Local aAreaFlete
	Local nColPrcFle
	Local nColTotFle
	Local nColItem
	Local nRow
	Local nCol
	Local cItemAcols
	Local cNumOrc2


	//PRINCIPAL

	// --- MIT006-128: tabla de precios y condicion de pago ---
	M->C5_TABELA  := M->CJ_TABELA
	M->C5_TABELA  := M->CJ_TABELA   //TABLA DE PRECIOS (sin esto no se dispara la lista de precios)
	M->C5_CONDPAG := M->CJ_CONDPAG  //CONDICION DE PAGO (sin esto puede fallar validacion)
	M->C5_NATUREZ := M->CJ_XNATURE  //MODALIDAD
	M->C5_XSERIEE := M->CJ_XSERIEE  //SERIE FACTURA
	M->C5_UNOME   := M->CJ_NOMCLI   //NOMBRE CLIENTE
	M->C5_XTIPO   := M->CJ_XTIPO    //GRUPO DE PRODUCTO
	M->C5_ULOCAL  := M->CJ_ULOCAL   //DEPOSITO
	M->C5_ULOCDES := M->CJ_ULOCDES  //DESCRIPCION DEPOSITO
	M->C5_XDEPDES := M->CJ_XDEPDES  //DEPOSITO DESTINO
	M->C5_XDESDEP := M->CJ_XDESDEP  //DESCRIPCION DEPOSITO DESTINO
	M->C5_XFRETE  := M->CJ_XFRETE   //TARIFA DE FLETE CUSTOM PARA PRORRATEO
	M->C5_FECENT  := M->CJ_XFECENT  //FECHA ENTREGA
	M->C5_DOCGER  := M->CJ_DOCGER   //DOC A GENERAR (1=Factura,2=Remito,3=Entrega Futura)
	M->C5_TIPOREM := M->CJ_UTIPORE  //TIPO REMITO (0=Venta,A=Consignacion)


//FACTURACION 
	M->C5_XTIPDOC := GetAdvFVal("SA1","A1_TIPDOC",xFilial("SA1")+M->(C5_CLIENTE+C5_LOJACLI),1,"")  	// TIPON DE DOCUMENTO DE IDENTIDAD
	M->C5_UNITCLI := GetAdvFVal("SA1","A1_CGC",xFilial("SA1")+M->(C5_CLIENTE+C5_LOJACLI),1,"")		// NIT FACTURA
	M->C5_XCLDOCI := GetAdvFVal("SA1","A1_CLDOCID",xFilial("SA1")+M->(C5_CLIENTE+C5_LOJACLI),1,"")	// COMP ID
	M->C5_XEMAIL  := GetAdvFVal("SA1","A1_EMAIL",xFilial("SA1")+M->(C5_CLIENTE+C5_LOJACLI),1,"")	// EMAIL
	M->C5_MOEDTIT := 1																				//
	M->C5_TPDOCSE := M->CJ_TPDOCSE


//FLETE EN ITEMS (SCK -> _aCols via MEMORIA)
//Los campos CK_XPRCFLE y CK_XTOTFLE del presupuesto se copian a
//C6_XPRCFLE y C6_XTOTFLE en el array _aCols de la interfaz (pedido aun no grabado)
	aAreaFlete  := GetArea()
	nColPrcFle  := 0
	nColTotFle  := 0
	nColItem    := 0
	nRow        := 0
	cItemAcols  := ""
	cNumOrc2    := ""


	//1. Buscar dinamicamente posiciones usando aScan estandar de Protheus (segun TDN)
	nColPrcFle := aScan(_aHeader, { |x| AllTrim(x[2]) == "C6_XPRCFLE" })
	nColTotFle := aScan(_aHeader, { |x| AllTrim(x[2]) == "C6_XTOTFLE" })

	//2. Solo proceder si encontramos columnas necesarias y hay id origen en SC5
	If nColPrcFle > 0 .And. nColTotFle > 0

		_aCols[ni][nColPrcFle] := SCK->CK_XPRCFLE
		_aCols[ni][nColTotFle] := SCK->CK_XTOTFLE



	EndIf

	RestArea(aAreaFlete)

Return
