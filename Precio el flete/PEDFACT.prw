#Include "Protheus.ch"
#Include "TopConn.ch"

/*
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
±±ÉÍÍÍÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍËÍÍÍÍÍÍÑÍÍÍÍÍÍÍÍÍÍÍÍÍ"±±
±±ºPrograma  ³  PEDFACT  ºAutor ³ERICK ETCHEVERRY º   º Date 08/04/2025   º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÊÍÍÍÍÍÍÏÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±Descripcion Excel de pedidos facturados	 	 	 	                  º±±
±±º          ³                                                            º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±ºUso       ³ TOTALPEC	                                                  º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
±±º MV_PAR01 ³ Descricao da pergunta1 do SX1                              º±±
±±º MV_PAR02 ³ Descricao da pergunta2 do SX1                              º±±
±±º MV_PAR03 ³ Descricao do pergunta3 do SX1                              º±±
±±º MV_PAR04 ³ Descricao do pergunta4 do SX1                              º±±
±±ÌÍÍÍÍÍÍÍÍÍÍØÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍÍ¹±±
ßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßßß
*/
//eetcheverry
User Function PEDFACT()
	Local aArea        := GetArea()
	Local cQuery        := ""
	Local cCodCam       := ""
	Local cDescCam      := ""
	Local cCodRut       := ""
	Local cDescRut      := ""
	Local cCodDis       := ""
	Local cDescDis      := ""
	Local cTxtLug       := ""
	Local nFleteTot     := 0.0
	Local nMoedaPed     := 1
	Local nMoedaDest    := 1
	Local dDataConv     := Nil
	Local nxPrcFlete    := 0.0
	Local nxFleteTot    := 0.0
	Local cxSubRem      := ""
	Local cxSubEnt      := ""
	// Informe de consulta: no bloquea ni espera a la operacion en curso.
	Local cxNoLock      := " WITH(NOLOCK) "
	Local oFWMsExcel
	Local oExcel
	Local nDesGrupo := ""
	Local nDescSubG := ""
	Local lTemZAB       := .F.
	Local cSelJer       := "SXJ.X5_DESCRI"
	Local cArquivo    := GetTempPath()+'PEDFACT.xml'
	PRIVATE cPerg   := "PEDFACT"   // elija el Nombre de la pregunta
	Private cxMoeda := "Bolivianos"
	CriaSX1(cPerg)	// Si no esta creada la crea

	Pergunte(cPerg,.t.)

	lTemZAB := ChkFile("ZAB")
	If lTemZAB
		cSelJer := "COALESCE(ZAB.ZAB_DESC, SXJ.X5_DESCRI, '')"
	EndIf

	cQuery:= " SELECT D2_EMISSAO FECHAFAC,ED_CODIGO COD_MODALIDAD,C5_MOEDA,C5_FILIAL SUCURSAL,C5_NUM PEDIDO,C5_EMISSAO FECHA,C5_CLIENTE COD_CLIENTE,C5_UNOME NOME_CLIENTE, "
	cQuery+= " A1_REGIAO COD_REGION,A1_U_DIVI DIV_CLIENTE,SX.X5_DESCRI REGION,A1_XJERARQ COD_JERARQUIA," + cSelJer + " JERARQUIA,C5_UNOMCLI NOME_FACTURA,C5_UNITCLI NIT, "
	cQuery+= " C5_CONDPAG CONDICION,C5_TABELA LISTA,C5_VEND1 COD_VENDEDOR,A3_NOME VENDEDOR,C5_USRREG USUARIO,C5_UOBSERV OBSERVACION,D2_DOC FACTURA,D2_SERIE SERIE, "
	cQuery+= " C5_ULOCAL COD_DEPOSITO,NNR.NNR_DESCRI DEPOSITO,C5_XDEPDES COD_DEPOSITO_DESTINO,NNR2.NNR_DESCRI DEPOSITO_DESTINO, "
	cQuery+= " CASE C5_DOCGER WHEN '1' THEN 'FACTURA' WHEN '3' THEN 'VTA.FUTURA' END TIPO_PEDIDO, ED_DESCRIC MODALIDAD, "
	cQuery+= " C6_PRODUTO COD_PRODUCTO,B1_DESC PRODUCTO,C6_UM UN_MEDIDA,C6_SEGUM SEG_UN_MEDIDA, "
	cQuery+= " C5_XFRETE PRC_FLETE, C5_FRETE FLETE_TOTAL, C5_XCAMION CAMION, C5_XRUTAFL RUTA_FLETE, C5_XDISTFL RANGO_DISTANCIA, C5_ULUGENT LUGAR_ENTREGA, D2_QUANT CANT_VENDIDO, "

	//---------------------------------------------------------------------
	// CANTIDAD ENTREGADA DEL REMITO
	//
	// En la venta futura, el C6_QTDENT del PROPIO pedido se llena al
	// FACTURAR, no al entregar: si se leyera de ahi, toda venta futura
	// facturada figuraria como entregada por completo y con saldo cero,
	// aunque la mercaderia siga en el deposito.
	//
	// La entrega real vive en el pedido de remito (C5_DOCGER = 2), que se
	// ubica por C5_XNOTAEF / C5_XSERIEF -la factura que le dio origen-.
	// Como la entrega puede ser PARCIAL, el saldo es lo facturado menos lo
	// efectivamente entregado.
	//---------------------------------------------------------------------
	//---------------------------------------------------------------------
	// ENTREGAS DEL REMITO - agregadas UNA sola vez, no por fila.
	//
	// En la venta futura, el C6_QTDENT del PROPIO pedido se llena al
	// FACTURAR, no al entregar: si se leyera de ahi, toda venta futura
	// facturada figuraria como entregada por completo y con saldo cero,
	// aunque la mercaderia siga en el deposito.
	//
	// La entrega real vive en el pedido de remito (C5_DOCGER = 2), que se
	// ubica por C5_XNOTAEF / C5_XSERIEF -la factura que le dio origen-.
	// Como la entrega puede ser PARCIAL, el saldo es lo facturado menos lo
	// efectivamente entregado.
	//---------------------------------------------------------------------
	// La llave entre la factura y su entrega es el ITEM, no el producto: una
	// misma factura puede repetir el producto en varias lineas (NSE001 en 39
	// y en 161) y agrupar solo por producto le da a las dos el mismo total.
	//
	// El pedido de entrega se arma espejado de la factura, item por item:
	//     FACTURA D2_ITEM  ->  PEDIDO ENTREGA C6_ITEM
	// (ojo: NO contra el item del pedido original, que puede tener otro
	// numerado; ver el comentario del costo del remito mas abajo).
	//---------------------------------------------------------------------
	cxSubEnt := " ( SELECT SC53.C5_XNOTAEF EDOC, SC53.C5_XSERIEF ESERIE, "
	cxSubEnt += "          SC63.C6_ITEM EITEM, SC63.C6_PRODUTO EPROD, "
	cxSubEnt += "          SUM(SC63.C6_QTDENT) EQTD "
	cxSubEnt += "     FROM " + RetSQLname('SC5') + " SC53 " + cxNoLock
	cxSubEnt += "     JOIN " + RetSQLname('SC6') + " SC63 " + cxNoLock
	cxSubEnt += "       ON SC63.C6_NUM     = SC53.C5_NUM "
	cxSubEnt += "      AND SC63.C6_FILIAL  = SC53.C5_FILIAL "
	cxSubEnt += "      AND SC63.C6_CLI     = SC53.C5_CLIENTE "
	cxSubEnt += "      AND SC63.C6_LOJA    = SC53.C5_LOJACLI "
	cxSubEnt += "      AND SC63.D_E_L_E_T_ = ' ' "
	cxSubEnt += "    WHERE SC53.C5_DOCGER  = '2' "
	cxSubEnt += "      AND SC53.C5_FILIAL  = '" + xFilial("SC5") + "' "
	cxSubEnt += "      AND SC53.D_E_L_E_T_ = ' ' "
	cxSubEnt += "    GROUP BY SC53.C5_XNOTAEF, SC53.C5_XSERIEF, "
	cxSubEnt += "             SC63.C6_ITEM, SC63.C6_PRODUTO ) ENT "

	// El ELSE conserva el calculo que tenia el informe, por si apareciera
	// un C5_DOCGER distinto de 1 y 3.
	cQuery+= " CASE C5_DOCGER WHEN '1' THEN D2_QUANT "
	cQuery+= "                WHEN '3' THEN COALESCE(ENT.EQTD, 0) "
	cQuery+= "                ELSE CASE WHEN C6_QTDENT > D2_QUANT THEN D2_QUANT ELSE C6_QTDENT END "
	cQuery+= "           END CANT_ENTREGADO, "

	cQuery+= " CASE C5_DOCGER WHEN '1' THEN 0 "
	cQuery+= "                WHEN '3' THEN D2_QUANT - COALESCE(ENT.EQTD, 0) "
	cQuery+= "                ELSE C6_QTDVEN - C6_QTDENT "
	cQuery+= "           END SALDO, "
	cQuery+= " D2_PRUNIT PRECO_LISTA,D2_PRCVEN PRECIO_VENTA,D2_TOTAL VALOR,D2_DESCON DESCUENTO,D2_VALIMP1 IVABS, "

	//---------------------------------------------------------------------
	// COSTO DEL REMITO
	//
	// Flujo de la venta futura: el pedido (C5_DOCGER = 3) genera la factura,
	// y esa factura genera un pedido de entrega (C5_DOCGER = 2). Recien
	// cuando ESE pedido entrega, nace el remito -especie RFN- y con el, el
	// costo real de la mercaderia que salio.
	//
	// El pedido de entrega guarda en C5_XNOTAEF / C5_XSERIEF la factura que
	// le dio origen: por ahi se llega desde la factura hasta su remito.
	//
	// Se arma una sola vez y se usa en las dos columnas de costo.
	//---------------------------------------------------------------------
	//---------------------------------------------------------------------
	// COSTO DEL REMITO - agregado UNA sola vez, no por fila.
	//
	// Flujo de la venta futura: el pedido (C5_DOCGER = 3) genera la factura,
	// y esa factura genera un pedido de entrega (C5_DOCGER = 2). Recien
	// cuando ESE pedido entrega, nace el remito -especie RFN- y con el, el
	// costo real de la mercaderia que salio.
	//
	// El pedido de entrega guarda en C5_XNOTAEF / C5_XSERIEF la factura que
	// le dio origen: por ahi se llega desde la factura hasta su remito.
	//---------------------------------------------------------------------
	cxSubRem := " ( SELECT SC52.C5_XNOTAEF RDOC, SC52.C5_XSERIEF RSERIE, "
	cxSubRem += "          SD22.D2_COD RPROD, SD22.D2_ITEMPV RITEM, SD22.D2_CLIENTE RCLI, "
	cxSubRem += "          SUM(SD22.D2_CUSTO1) RCUSTO "
	cxSubRem += "     FROM " + RetSQLname('SC5') + " SC52 " + cxNoLock
	cxSubRem += "     JOIN " + RetSQLname('SD2') + " SD22 " + cxNoLock
	cxSubRem += "       ON SD22.D2_PEDIDO  = SC52.C5_NUM "
	cxSubRem += "      AND SD22.D2_FILIAL  = SC52.C5_FILIAL "
	cxSubRem += "      AND SD22.D2_ESPECIE = 'RFN' "
	cxSubRem += "      AND SD22.D_E_L_E_T_ = ' ' "
	cxSubRem += "    WHERE SC52.C5_DOCGER  = '2' "
	cxSubRem += "      AND SC52.C5_FILIAL  = '" + xFilial("SC5") + "' "
	cxSubRem += "      AND SC52.D_E_L_E_T_ = ' ' "
	cxSubRem += "    GROUP BY SC52.C5_XNOTAEF, SC52.C5_XSERIEF, "
	cxSubRem += "             SD22.D2_COD, SD22.D2_ITEMPV, SD22.D2_CLIENTE ) REM "

	//---------------------------------------------------------------------
	// COSTO DE VENTA - el costo de la mercaderia que REALMENTE salio.
	//
	//   C5_DOCGER = 1 (factura directa) -> D2_CUSTO1 de la propia factura:
	//                                     la mercaderia salio con ella.
	//   C5_DOCGER = 3 (venta futura)    -> el costo del REMITO.
	//                                     Sin remito todavia no hubo entrega,
	//                                     asi que no hay costo de venta: CERO.
	//---------------------------------------------------------------------
	cQuery+= " CASE C5_DOCGER WHEN '1' THEN D2_CUSTO1 "
	cQuery+= "                WHEN '3' THEN COALESCE(REM.RCUSTO, 0) "
	cQuery+= "                ELSE 0 END CUSTOVTA, "

	//---------------------------------------------------------------------
	// COSTO MEDIO - valoriza lo FACTURADO, no lo entregado.
	//
	//   Manda el D2_CUSTO1 de la propia factura, que esta calculado sobre
	//   D2_QUANT: es el costo de las unidades que se facturaron. En la venta
	//   futura lo carga la rutina ATUCUSVF -D2_QUANT por el costo medio-,
	//   porque la factura nace sin costo: su TES no mueve stock.
	//
	// Por que NO manda el remito, que era lo que hacia antes: el remito solo
	// cubre lo que efectivamente salio. Con entrega parcial -50 facturados y
	// 49 entregados- su costo queda corto, y esta columna tiene que seguir a
	// la cantidad vendida. Esa es justamente la diferencia con COSTO_VENTA,
	// que si debe seguir al remito porque mide lo que salio.
	//
	// El remito queda de respaldo para cuando D2_CUSTO1 todavia esta en cero
	// (ATUCUSVF no corrio para esa factura). Ahi el valor cubre solo lo
	// entregado: es una aproximacion, no el costo de lo facturado.
	//
	// NULLIF trata el cero como "sin costo": sin el, un D2_CUSTO1 en cero
	// ganaria sobre el remito y la columna quedaria vacia.
	//---------------------------------------------------------------------
	cQuery+= " COALESCE(NULLIF(D2_CUSTO1, 0), REM.RCUSTO, 0) CUSTOMED, "
	cQuery+= " D2_TES TES,D2_LOTECTL LOTE,C6_CC COD_CENTROCOSTO , CTT_DESC01 CENTROCOSTO, B1_TIPO GRUPO,B1_GRUPO SUBGRUPO "
	cQuery+= " FROM " + RetSQLname('SC5') + " SC5 " + cxNoLock + " JOIN " + RetSQLname('SC6') + " SC6 " + cxNoLock
	cQuery+= " ON C6_FILIAL = C5_FILIAL AND C6_NUM = C5_NUM AND SC6.D_E_L_E_T_ = ' ' AND (C6_QTDENT <= C6_QTDVEN AND C6_QTDENT > 0) "
	cQuery+= " JOIN " + RetSQLname('SED') + " SED " + cxNoLock + " ON " + fJoinFil("SED", "SED.ED_FILIAL") + " AND ED_CODIGO = C5_NATUREZ AND SED.D_E_L_E_T_ = ' ' "
	cQuery+= " JOIN " + RetSQLname('SA1') + " SA1 " + cxNoLock + " ON " + fJoinFil("SA1", "SA1.A1_FILIAL") + " AND A1_COD = C5_CLIENTE AND A1_LOJA = C5_LOJACLI AND SA1.D_E_L_E_T_ = ' ' AND A1_REGIAO  BETWEEN '" + MV_PAR09 + "' AND '" + MV_PAR10 + "' AND A1_XJERARQ BETWEEN '" + MV_PAR11 + "' AND '" + MV_PAR12 + "' "
	cQuery+= " JOIN " + RetSQLname('SB1') + " SB1 " + cxNoLock + " ON " + fJoinFil("SB1", "SB1.B1_FILIAL") + " AND B1_COD = C6_PRODUTO AND SB1.D_E_L_E_T_ = ' ' "
	cQuery+= " JOIN " + RetSQLname('NNR') + " NNR " + cxNoLock + " ON " + fJoinFil("NNR", "NNR.NNR_FILIAL") + " AND NNR.NNR_CODIGO = C5_ULOCAL AND NNR.D_E_L_E_T_ = ' ' "
	// NNR2 describe el deposito DESTINO, asi que se une por C5_XDEPDES y no
	// por C5_ULOCAL -que es el de origen y ya lo describe NNR-. Estaba mal
	// de antes: la columna DEPOSITO_DESTINO mostraba el nombre del deposito
	// de origen, sin relacion con el codigo que se informa al lado.
	//
	// Va como LEFT JOIN: con JOIN comun, el pedido sin deposito destino -o
	// con uno que ya no exista en NNR- desapareceria del informe. Asi la
	// fila se conserva y solo queda vacia la descripcion.
	cQuery+= " LEFT JOIN " + RetSQLname('NNR') + " NNR2 " + cxNoLock + " ON " + fJoinFil("NNR", "NNR2.NNR_FILIAL") + " AND NNR2.NNR_CODIGO = C5_XDEPDES AND NNR2.D_E_L_E_T_ = ' ' "
	cQuery+= " JOIN " + RetSQLname('SD2') + " SD2 " + cxNoLock + " ON D2_FILIAL = C6_FILIAL AND D2_COD = C6_PRODUTO AND C6_ITEM = D2_ITEMPV AND C6_NUM = D2_PEDIDO AND SD2.D_E_L_E_T_ =' ' AND D2_ESPECIE = 'NF' AND D2_EMISSAO BETWEEN '" + DTOS(MV_PAR05) + "' AND '" + DTOS(MV_PAR06) + "' "
	// Remito: costo y entregas. Se enganchan por la factura (D2_DOC /
	// D2_SERIE), que es lo que el pedido de entrega guarda en C5_XNOTAEF /
	// C5_XSERIEF. Al venir agregados, cada uno se resuelve con un solo
	// pase en lugar de una subconsulta por fila.
	//
	// La llave del detalle es D2_ITEM de la FACTURA, no C6_ITEM del pedido
	// original. Los dos numerados NO son el mismo: el pedido original puede
	// traer items que la factura no numera igual -visto en produccion: la
	// linea 04 de la factura corresponde al item 05 del pedido-. El pedido
	// de entrega se arma espejado de la FACTURA, y el remito guarda en
	// D2_ITEMPV el item de ESE pedido de entrega. La cadena real es:
	//
	//     FACTURA D2_ITEM = PEDIDO ENTREGA C6_ITEM = REMITO D2_ITEMPV
	//
	// Uniendo contra C6_ITEM del pedido original, en cuanto los numerados se
	// corren el LEFT JOIN no encuentra nada y el costo de venta queda en cero
	// aunque la mercaderia haya salido. Era un fallo silencioso: la fila se
	// mostraba igual, solo que sin costo.
	//
	// Un item de factura puede tener VARIAS lineas de remito, porque el lote
	// se asigna automaticamente al entregar (C6_LOTECTL viene vacio en el
	// pedido y la reserva se resuelve por SC9). Por eso el remito se agrega
	// con SUM: los 39 del item 01 salen como 15 de un lote y 24 de otro.
	cQuery+= " LEFT JOIN " + cxSubRem + " ON REM.RDOC   = SD2.D2_DOC "
	cQuery+= "                            AND REM.RSERIE = SD2.D2_SERIE "
	cQuery+= "                            AND REM.RPROD  = SD2.D2_COD "
	cQuery+= "                            AND REM.RITEM  = SD2.D2_ITEM "
	cQuery+= "                            AND REM.RCLI   = SD2.D2_CLIENTE "
	cQuery+= " LEFT JOIN " + cxSubEnt + " ON ENT.EDOC   = SD2.D2_DOC "
	cQuery+= "                            AND ENT.ESERIE = SD2.D2_SERIE "
	cQuery+= "                            AND ENT.EITEM  = SD2.D2_ITEM "
	cQuery+= "                            AND ENT.EPROD  = SD2.D2_COD "
	cQuery+= " LEFT JOIN " + RetSQLname('CTT') + " CTT " + cxNoLock + " ON " + fJoinFil("CTT", "CTT.CTT_FILIAL") + " AND CTT_CUSTO = C6_CC AND CTT.D_E_L_E_T_ = ' ' "
	cQuery+= " LEFT JOIN " + RetSQLname('SX5') + " SX " + cxNoLock + " ON " + fJoinFil("SX5", "SX.X5_FILIAL") + " AND SX.X5_TABELA = 'A2' AND SX.X5_CHAVE = A1_REGIAO AND SX.D_E_L_E_T_ = ' ' "
	cQuery+= " LEFT JOIN " + RetSQLname('SA3') + " SA3 " + cxNoLock + " ON " + fJoinFil("SA3", "SA3.A3_FILIAL") + " AND A3_COD = C5_VEND1 AND SA3.D_E_L_E_T_ = ' ' "
	If lTemZAB
		cQuery+= " LEFT JOIN " + RetSQLname('ZAB') + " ZAB " + cxNoLock + " ON " + fJoinFil("ZAB", "ZAB.ZAB_FILIAL") + " AND ZAB.ZAB_CODIGO = A1_XJERARQ AND ZAB.D_E_L_E_T_ = ' ' "
	EndIf
	cQuery+= " LEFT JOIN " + RetSQLname('SX5') + " SXJ " + cxNoLock + " ON " + fJoinFil("SX5", "SXJ.X5_FILIAL") + " AND SXJ.X5_TABELA = 'Z2' AND SXJ.X5_CHAVE = A1_XJERARQ AND SXJ.D_E_L_E_T_ = ' ' "
	cQuery+= " WHERE SC5.D_E_L_E_T_ = ' ' AND "
	cQuery+= " C5_NUM  BETWEEN '" + MV_PAR01 + "' AND '" + MV_PAR02 + "' AND "
	cQuery+= " C5_EMISSAO  BETWEEN '" + DTOS(MV_PAR03) + "' AND '" + DTOS(MV_PAR04) + "' AND "
	cQuery+= " C5_CLIENTE  BETWEEN '" + MV_PAR07 + "' AND '" + MV_PAR08 + "' AND "
	cQuery+= " C5_XDEPDES  BETWEEN '" + MV_PAR13 + "' AND '" + MV_PAR14 + "' AND "
	cQuery+= " C5_VEND1  BETWEEN'" + MV_PAR15 + "' AND '" + MV_PAR16 + "' AND "
	cQuery+= " C5_TABELA  BETWEEN '" + MV_PAR17 + "' AND '" + MV_PAR18 + "' "
	cQuery+= " AND C5_DOCGER <> '2' ORDER BY C5_EMISSAO,C5_NUM "

	TCQuery cQuery New Alias "QRYPRO"

	//Aviso("",cQuery,{'ok'},,,,,.t.)

	//Objeto excel
	oFWMsExcel := FWMSExcel():New()

	//anhade hoja
	oFWMsExcel:AddworkSheet("Detalle Pedidos")

	//creando tabla
	oFWMsExcel:AddTable("Detalle Pedidos","Productos")
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","SUCURSAL",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","PEDIDO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","FECHA_PEDIDO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_CLIENTE",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","NOME_CLIENTE",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DIV_CLIENTE",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_REGION",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","REGION",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_JERARQUIA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","JERARQUIA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","NOME_FACTURA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","NIT",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","CONDICION",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","LISTA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_VENDEDOR",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","VENDEDOR",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","USUARIO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","OBSERVACION",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","FECHA_FACTURA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","FACTURA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","SERIE",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_DEPOSITO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DEPOSITO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_DEPOSITO_DESTINO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DEPOSITO_DESTINO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","TIPO_PEDIDO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_MODALIDAD",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","MODALIDAD",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_PRODUCTO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","PRODUCTO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","UN_MEDIDA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","SEG_UN_MEDIDA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","PRC_FLETE",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","FLETE_TOTAL",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","CAMION",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DESC_CAMION",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","RUTA_FLETE",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DESC_RUTA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","RANGO_DISTANCIA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DESC_DISTANCIA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","LUGAR_ENTREGA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","CANT_VENDIDO",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","CANT_ENTREGADO",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","SALDO",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","MONEDA",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","PRECO_LISTA",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","PRECIO_VENTA",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","VALOR",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DESCUENTO",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","IVA",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COSTO_VENTA",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COSTO_MEDIO",2)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","TES",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","LOTE",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","COD_CENTROCOSTO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","CENTROCOSTO",1)

	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","GRUPO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DESC_GRUPO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","SUBGRUPO",1)
	oFWMsExcel:AddColumn("Detalle Pedidos","Productos","DESC_SUBGRUPO",1)

	While !(QRYPRO->(EoF()))

		nDesGrupo := GETADVFVAL("SBM","BM_DESC",XFILIAL("SBM")+QRYPRO->GRUPO,1,"N/E")
		nDescSubG := GETADVFVAL("SBM","BM_DESC",XFILIAL("SBM")+QRYPRO->SUBGRUPO,1,"N/E")

		cCodCam   := ""
		cDescCam  := ""
		cCodRut   := ""
		cDescRut  := ""
		cCodDis   := ""
		cDescDis  := ""
		cTxtLug   := ""
		nFleteTot := 0.0

		If QRYPRO->(FieldPos("FLETE_TOTAL")) > 0
			nFleteTot := QRYPRO->FLETE_TOTAL
		EndIf
		If QRYPRO->(FieldPos("CAMION")) > 0
			cCodCam := AllTrim(QRYPRO->CAMION)
		EndIf
		If QRYPRO->(FieldPos("RUTA_FLETE")) > 0
			cCodRut := AllTrim(QRYPRO->RUTA_FLETE)
		EndIf
		If QRYPRO->(FieldPos("RANGO_DISTANCIA")) > 0
			cCodDis := AllTrim(QRYPRO->RANGO_DISTANCIA)
		EndIf
		If QRYPRO->(FieldPos("LUGAR_ENTREGA")) > 0
			cTxtLug := AllTrim(QRYPRO->LUGAR_ENTREGA)
		EndIf

		cDescCam := fDescLogis("ZAD", cCodCam)
		cDescRut := fDescLogis("ZAE", cCodRut)
		cDescDis := fDescLogis("ZAF", cCodDis)

		// ---------------------------------------------------------------------
		// Conversion monetaria para Flete (origen: C5_MOEDA del pedido)
		// ---------------------------------------------------------------------
		nMoedaPed := 1
		If QRYPRO->(FieldPos("C5_MOEDA")) > 0 .And. QRYPRO->C5_MOEDA > 0
			nMoedaPed := QRYPRO->C5_MOEDA
		EndIf

		dDataConv := STOD(QRYPRO->FECHAFAC)
		If Empty(dDataConv)
			dDataConv := STOD(QRYPRO->FECHA)
		EndIf
		If Empty(dDataConv)
			dDataConv := dDataBase
		EndIf

		nMoedaDest := 1
		If MV_PAR19 == 2
			nMoedaDest := 2
		ElseIf MV_PAR19 == 3
			nMoedaDest := 4
		EndIf

		nxPrcFlete := Round(xMoeda(QRYPRO->PRC_FLETE, nMoedaPed, nMoedaDest, dDataConv, 4), 2)
		nxFleteTot := Round(xMoeda(nFleteTot, nMoedaPed, nMoedaDest, dDataConv, 2), 2)

		//parametro moneda dolar
		if MV_PAR19 == 2
			cxMoeda = "Dolares"
			nxPreLis = xMoeda(QRYPRO->PRECO_LISTA,1,2,QRYPRO->FECHAFAC,4)
			nxPreven = xMoeda(QRYPRO->PRECIO_VENTA,1,2,QRYPRO->FECHAFAC,4)
			nxValor = xMoeda(QRYPRO->VALOR,1,2,QRYPRO->FECHAFAC,2)
			nxDesc = xMoeda(QRYPRO->DESCUENTO,1,2,QRYPRO->FECHAFAC,2)
			nxIva = xMoeda(QRYPRO->IVABS,1,2,QRYPRO->FECHAFAC,4)
			nxCusVta = xMoeda(QRYPRO->CUSTOVTA,1,2,QRYPRO->FECHAFAC,4)
			nxCusMed = xMoeda(QRYPRO->CUSTOMED,1,2,QRYPRO->FECHAFAC,4)
		elseif MV_PAR19 == 1 //bolivianos    PEDIDOS SIEMPRE EN BS
			cxMoeda = "Bolivianos"
			nxPreLis = xMoeda(QRYPRO->PRECO_LISTA,1,1,QRYPRO->FECHAFAC,4)
			nxPreven = xMoeda(QRYPRO->PRECIO_VENTA,1,1,QRYPRO->FECHAFAC,4)
			nxValor = xMoeda(QRYPRO->VALOR,1,1,QRYPRO->FECHAFAC,2)
			nxDesc = xMoeda(QRYPRO->DESCUENTO,1,1,QRYPRO->FECHAFAC,2)
			nxIva = xMoeda(QRYPRO->IVABS,1,1,QRYPRO->FECHAFAC,4)
			nxCusVta = xMoeda(QRYPRO->CUSTOVTA,1,1,QRYPRO->FECHAFAC,4)
			nxCusMed = xMoeda(QRYPRO->CUSTOMED,1,1,QRYPRO->FECHAFAC,4)
		elseif MV_PAR19 == 3
			cxMoeda = "USDT"
			//DATOS FACTURA SIEMPRE EN BS
			nxPreLis = xMoeda(QRYPRO->PRECO_LISTA,1,4,QRYPRO->FECHAFAC,4)
			nxPreven = xMoeda(QRYPRO->PRECIO_VENTA,1,4,QRYPRO->FECHAFAC,4)
			nxValor = xMoeda(QRYPRO->VALOR,1,4,QRYPRO->FECHAFAC,2)
			nxDesc = xMoeda(QRYPRO->DESCUENTO,1,4,QRYPRO->FECHAFAC,2)
			nxIva = xMoeda(QRYPRO->IVABS,1,4,QRYPRO->FECHAFAC,4)
			nxCusVta = xMoeda(QRYPRO->CUSTOVTA,1,4,QRYPRO->FECHAFAC,4)
			nxCusMed = xMoeda(QRYPRO->CUSTOMED,1,4,QRYPRO->FECHAFAC,4)
		endif

		oFWMsExcel:AddRow("Detalle Pedidos","Productos",{;
			QRYPRO->SUCURSAL,            ;
			QRYPRO->PEDIDO ,             ;
			DtoC(STOD(QRYPRO->FECHA)),   ;
			QRYPRO->COD_CLIENTE,         ;
			QRYPRO->NOME_CLIENTE,        ;
			QRYPRO->DIV_CLIENTE,    	 ;
			QRYPRO->COD_REGION,          ;
			QRYPRO->REGION,              ;
			QRYPRO->COD_JERARQUIA,       ;
			QRYPRO->JERARQUIA,           ;
			QRYPRO->NOME_FACTURA,        ;
			QRYPRO->NIT,                 ;
			QRYPRO->CONDICION,           ;
			QRYPRO->LISTA,               ;
			QRYPRO->COD_VENDEDOR,        ;
			QRYPRO->VENDEDOR,            ;
			QRYPRO->USUARIO,             ;
			QRYPRO->OBSERVACION,         ;
			DtoC(STOD(QRYPRO->FECHAFAC)),;
			QRYPRO->FACTURA,             ;
			QRYPRO->SERIE,               ;
			QRYPRO->COD_DEPOSITO,        ;
			QRYPRO->DEPOSITO,            ;
			QRYPRO->COD_DEPOSITO_DESTINO,;
			QRYPRO->DEPOSITO_DESTINO,    ;
			QRYPRO->TIPO_PEDIDO,         ;
			QRYPRO->COD_MODALIDAD,       ;
			QRYPRO->MODALIDAD,           ;
			QRYPRO->COD_PRODUCTO,        ;
			QRYPRO->PRODUCTO,            ;
			QRYPRO->UN_MEDIDA,           ;
			QRYPRO->SEG_UN_MEDIDA,       ;
			nxPrcFlete,                  ;
			nxFleteTot,                  ;
			cCodCam,                     ;
			cDescCam,                    ;
			cCodRut,                     ;
			cDescRut,                    ;
			cCodDis,                     ;
			cDescDis,                    ;
			cTxtLug,                     ;
			QRYPRO->CANT_VENDIDO,        ;
			QRYPRO->CANT_ENTREGADO,      ;
			QRYPRO->SALDO,               ;
			cxMoeda,             	     ;
			nxPreLis,         			 ;
			nxPreven,        			 ;
			nxValor,             	     ;
			nxDesc,           			 ;
			nxIva,              		 ;
			nxCusVta,      			     ;
			nxCusMed,      			     ;
			QRYPRO->TES,                 ;
			QRYPRO->LOTE,                ;
			QRYPRO->COD_CENTROCOSTO ,    ;
			QRYPRO->CENTROCOSTO,  	     ;
			QRYPRO->GRUPO,    			 ;
			nDesGrupo,         		 	 ;
			QRYPRO->SUBGRUPO,	 		 ;
			nDescSubG	         		 ;
			})

		QRYPRO->(DbSkip())
	EndDo

	//activando y generando
	oFWMsExcel:Activate()
	oFWMsExcel:GetXMLFile(cArquivo)

	//abriendo excel
	oExcel := MsExcel():New()
	oExcel:WorkBooks:Open(cArquivo)//abre planilla
	oExcel:SetVisible(.T.)                 //Visualiza a planilla
	oExcel:Destroy()                        //cierra processo

	QRYPRO->(DbCloseArea())
	RestArea(aArea)
Return

Static Function CriaSX1(cPerg)  // Crear Preguntas
	Local aRegs		:= {}
	Local aHelp 	:= {}
	Local aHelpE 	:= {}
	Local aHelpI 	:= {}
	Local cHelp		:= ""

	xPutSx1(cPerg,"01","De Pedido ?","De Pedido ?","De Pedido ?","mv_ch1","C",6,0,0,"G","","","","","mv_par01",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"02","A Pedido ?","A Pedido ?","A Pedido ?","mv_ch2","C",6,0,0,"G","","","","","mv_par02",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"03","De fecha ?","De fecha ?","De fecha ?",         "mv_ch5","D",08,0,0,"G","","","","","mv_par03",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"04","A fecha ?","A fecha ?","A fecha ?",         "mv_ch6","D",08,0,0,"G","","","","","mv_par04",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"05","Fecha Factura?","Fecha Factura?","Fecha Factura?","mv_ch1","D",08,0,0,"G","","","","","mv_par05",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"06","A Fecha Factura?","A Fecha Factura?","A Fecha Factura?","mv_ch2","D",08,0,0,"G","","","","","mv_par06",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"07","De Cliente ?","De Cliente ?","De Cliente ?","mv_ch1","C",6,0,0,"G","","SA1","","","mv_par07",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"08","A Cliente ?","A Cliente ?","A Cliente ?","mv_ch2","C",6,0,0,"G","","SA1","","","mv_par08",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"09","De Region ?","De Region ?","De Region ?","mv_ch1","C",3,0,0,"G","","A2","","","mv_par09",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"10","A Region ?","A Region ?","A Region ?","mv_ch2","C",3,0,0,"G","","A2","","","mv_par10",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"11","De Jerarquia ?","De Jerarquia ?","De Jerarquia ?","mv_ch1","C",3,0,0,"G","","Z2","","","mv_par11",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"12","A Jerarquia ?","A Jerarquia ?","A Jerarquia ?","mv_ch2","C",3,0,0,"G","","Z2","","","mv_par12",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"13","De Deposito Destino?","De Deposito Destino?","De Deposito Destino?","mv_ch1","C",4,0,0,"G","","NNR","","","mv_par13",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"14","A Deposito Destino?","A Deposito Destino?","A Deposito Destino?","mv_ch2","C",4,0,0,"G","","NNR","","","mv_par14",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"15","De Vendedor?","De Vendedor?","De Vendedor?","mv_ch1","C",6,0,0,"G","","SA3","","","mv_par15",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"16","A Vendedor ?","A Vendedor?","A Vendedor?","mv_ch2","C",6,0,0,"G","","SA3","","","mv_par16",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"17","De Lista?","De Lista?","De Lista?","mv_ch1","C",3,0,0,"G","","DA0","","","mv_par17",""       ,""            ,""        ,""     ,"","")
	xPutSx1(cPerg,"18","A Lista ?","A Lista?","A Lista?","mv_ch2","C",3,0,0,"G","","DA0","","","mv_par18",""       ,""            ,""        ,""     ,"","")
	xPutSX1(cPerg,"19","Moneda ?" , "Moneda ?" ,"Moneda ?" ,"MV_CH4","N",1,0,0,"C","","","","","mv_par19","Bolivianos","Bolivianos","Bolivianos","","Dolares","Dolares","Dolares","USDT","USDT","USDT")

return

Static Function xPutSx1(cGrupo,cOrdem,cPergunt,cPerSpa,cPerEng,cVar,;
		cTipo ,nTamanho,nDecimal,nPresel,cGSC,cValid,;
		cF3, cGrpSxg,cPyme,;
		cVar01,cDef01,cDefSpa1,cDefEng1,cCnt01,;
		cDef02,cDefSpa2,cDefEng2,;
		cDef03,cDefSpa3,cDefEng3,;
		cDef04,cDefSpa4,cDefEng4,;
		cDef05,cDefSpa5,cDefEng5,;
		aHelpPor,aHelpEng,aHelpSpa,cHelp)

	LOCAL aArea := GetArea()
	Local cKey
	Local lPort := .f.
	Local lSpa := .f.
	Local lIngl := .f.

	cKey := "P." + AllTrim( cGrupo ) + AllTrim( cOrdem ) + "."

	cPyme    := Iif( cPyme           == Nil, " ", cPyme          )
	cF3      := Iif( cF3           == NIl, " ", cF3          )
	cGrpSxg := Iif( cGrpSxg     == Nil, " ", cGrpSxg     )
	cCnt01   := Iif( cCnt01          == Nil, "" , cCnt01      )
	cHelp      := Iif( cHelp          == Nil, "" , cHelp          )

	dbSelectArea( "SX1" )
	dbSetOrder( 1 )

	// Ajusta o tamanho do grupo. Ajuste emergencial para validação dos fontes.
	// RFC - 15/03/2007
	cGrupo := PadR( cGrupo , Len( SX1->X1_GRUPO ) , " " )

	If !( DbSeek( cGrupo + cOrdem ))

		cPergunt:= If(! "?" $ cPergunt .And. ! Empty(cPergunt),Alltrim(cPergunt)+" ?",cPergunt)
		cPerSpa     := If(! "?" $ cPerSpa .And. ! Empty(cPerSpa) ,Alltrim(cPerSpa) +" ?",cPerSpa)
		cPerEng     := If(! "?" $ cPerEng .And. ! Empty(cPerEng) ,Alltrim(cPerEng) +" ?",cPerEng)

		Reclock( "SX1" , .T. )

		Replace X1_GRUPO   With cGrupo
		Replace X1_ORDEM   With cOrdem
		Replace X1_PERGUNT With cPergunt
		Replace X1_PERSPA With cPerSpa
		Replace X1_PERENG With cPerEng
		Replace X1_VARIAVL With cVar
		Replace X1_TIPO    With cTipo
		Replace X1_TAMANHO With nTamanho
		Replace X1_DECIMAL With nDecimal
		Replace X1_PRESEL With nPresel
		Replace X1_GSC     With cGSC
		Replace X1_VALID   With cValid

		Replace X1_VAR01   With cVar01

		Replace X1_F3      With cF3
		Replace X1_GRPSXG With cGrpSxg

		If Fieldpos("X1_PYME") > 0
			If cPyme != Nil
				Replace X1_PYME With cPyme
			Endif
		Endif

		Replace X1_CNT01   With cCnt01
		If cGSC == "C"               // Mult Escolha
			Replace X1_DEF01   With cDef01
			Replace X1_DEFSPA1 With cDefSpa1
			Replace X1_DEFENG1 With cDefEng1

			Replace X1_DEF02   With cDef02
			Replace X1_DEFSPA2 With cDefSpa2
			Replace X1_DEFENG2 With cDefEng2

			Replace X1_DEF03   With cDef03
			Replace X1_DEFSPA3 With cDefSpa3
			Replace X1_DEFENG3 With cDefEng3

			Replace X1_DEF04   With cDef04
			Replace X1_DEFSPA4 With cDefSpa4
			Replace X1_DEFENG4 With cDefEng4

			Replace X1_DEF05   With cDef05
			Replace X1_DEFSPA5 With cDefSpa5
			Replace X1_DEFENG5 With cDefEng5
		Endif

		Replace X1_HELP With cHelp

		PutSX1Help(cKey,aHelpPor,aHelpEng,aHelpSpa)

		MsUnlock()
	Else

		lPort := ! "?" $ X1_PERGUNT .And. ! Empty(SX1->X1_PERGUNT)
		lSpa := ! "?" $ X1_PERSPA .And. ! Empty(SX1->X1_PERSPA)
		lIngl := ! "?" $ X1_PERENG .And. ! Empty(SX1->X1_PERENG)

		If lPort .Or. lSpa .Or. lIngl
			RecLock("SX1",.F.)
			If lPort
				SX1->X1_PERGUNT:= Alltrim(SX1->X1_PERGUNT)+" ?"
			EndIf
			If lSpa
				SX1->X1_PERSPA := Alltrim(SX1->X1_PERSPA) +" ?"
			EndIf
			If lIngl
				SX1->X1_PERENG := Alltrim(SX1->X1_PERENG) +" ?"
			EndIf
			SX1->(MsUnLock())
		EndIf
	Endif

	RestArea( aArea )

Return


//-----------------------------------------------------------------------------
// fDescLogis - Obtiene la descripcion de maestros de logistica (ZAD, ZAE, ZAF).
//              Busca primero por tabla fisica (Posicione) con compatibilidad de
//              codigos cortos y largos (PadL a 6 pos), y fallback a combos.
//-----------------------------------------------------------------------------
Static Function fDescLogis(cAlias, cCod)
	Local aArea := GetArea()
	Local cDesc := ""
	cCod := AllTrim(cCod)
	If Empty(cCod)
		RestArea(aArea)
		Return ""
	EndIf

	If ChkFile(cAlias)
		cDesc := AllTrim(Posicione(cAlias, 1, xFilial(cAlias) + cCod, cAlias + "_DESC"))
		If Empty(cDesc) .And. Len(cCod) < 6
			cDesc := AllTrim(Posicione(cAlias, 1, xFilial(cAlias) + PadL(cCod, 6, "0"), cAlias + "_DESC"))
		EndIf
	EndIf

	If Empty(cDesc)
		Do Case
			Case cAlias == "ZAD"
				Do Case
					Case cCod $ "01|000001"; cDesc := "25 TON"
					Case cCod $ "02|000002"; cDesc := "10 TON"
					Case cCod $ "03|000003"; cDesc := "8 TON"
					Case cCod $ "04|000004"; cDesc := "5 TON"
				EndCase
			Case cAlias == "ZAE"
				Do Case
					Case cCod $ "01|000001"; cDesc := "PADRAO"
					Case cCod $ "02|000002"; cDesc := "BENI"
					Case cCod $ "03|000003"; cDesc := "SAN IGNACIO"
					Case cCod $ "04|000004"; cDesc := "PUERTO QUIJARRO"
					Case cCod $ "05|000005"; cDesc := "CAMIRI"
					Case cCod $ "06|000006"; cDesc := "CBB"
				EndCase
			Case cAlias == "ZAF"
				Do Case
					Case cCod $ "01|000001"; cDesc := "0-100 KM"
					Case cCod $ "02|000002"; cDesc := "101-200 KM"
					Case cCod $ "03|000003"; cDesc := "201-300 KM"
					Case cCod $ "04|000004"; cDesc := "301-400 KM"
					Case cCod $ "05|000005"; cDesc := "401-500 KM"
					Case cCod $ "06|000006"; cDesc := "501-600 KM"
					Case cCod $ "07|000007"; cDesc := "+600 KM"
				EndCase
		EndCase
	EndIf
	RestArea(aArea)
Return cDesc


//-----------------------------------------------------------------------------
// fJoinFil - Devuelve la condicion SQL de filial para unir una tabla maestra
//            con SC5.C5_FILIAL respetando el modo de compartimiento de Protheus
//            (compartida, por empresa/unidad o exclusiva por sucursal).
//-----------------------------------------------------------------------------
Static Function fJoinFil(cAlias, cCampoFil)
	Local cFilTab := AllTrim(xFilial(cAlias))
	Local cFilSC5 := AllTrim(xFilial("SC5"))
	Local nLenTab := Len(cFilTab)
	Local cCond   := ""

	If nLenTab == 0
		cCond := cCampoFil + " = ' '"
	ElseIf nLenTab == Len(cFilSC5)
		cCond := cCampoFil + " = SC5.C5_FILIAL"
	Else
		cCond := cCampoFil + " = LEFT(SC5.C5_FILIAL, " + cValToChar(nLenTab) + ")"
	EndIf

Return cCond
