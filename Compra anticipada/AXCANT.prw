#Include 'Protheus.ch'
#Include 'FWMVCDEF.CH'

/*
=============================================================================
=== Programa = AXCANT  = Autor = ERICK ETCHEVERRY = Fecha = 19/10/2026    ===
=============================================================================
=== Desc.    = Consulta de la tabla ZY1, el libro de movimientos del      ===
===          = circuito de Compra Anticipada (MIT044 - TOTALPEC).         ===
===          =                                                            ===
===          =   U_AxZY1   ZY1  Compra anticipada: movimientos y saldo    ===
===          =                                                            ===
=== Ojo      = ES SOLO PARA MIRAR: el menu tiene Buscar y Visualizar y    ===
===          = nada mas. ZY1 es un libro que escriben los procesos, y     ===
===          = tocar una fila a mano cambiaria el saldo sin tocar el      ===
===          = documento que la origino.                                  ===
===          =                                                            ===
===          = 20/10/2026: era un AxCadastro, que igual ofrece INCLUIR y  ===
===          = EXCLUIR aunque los campos sean de solo visualizacion.      ===
===          =                                                            ===
===          = 04/11/2026: pasa a FWMBrowse para sumar una columna        ===
===          = calculada, "Costo unit. previsto", sin tocar el            ===
===          = diccionario (ver xCusEst).                                 ===
===          =                                                            ===
===          = Para analizar los datos esta U_CAPLANI, que saca el saldo, ===
===          = el costo y el comparativo a una planilla. Esta rutina es   ===
===          = para mirar una fila puntual y de donde salio.              ===
===          =                                                            ===
=== Y ADEMAS = ABRIR ESTA OPCION CREA LA TABLA FISICA si todavia no       ===
===          = existe: el primer acceso a una tabla declarada en el SX2   ===
===          = la materializa. Respaldo de U_CRIATCA().                   ===
===          =                                                            ===
=== Uso      = Compilar DESPUES de U_INSCANT() y U_CRIATCA(). Registrar   ===
===          = en el menu junto con U_RECZY1 y U_CAPLANI.                 ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=============================================================================
*/

//-- Costo estimado por producto mientras la pantalla esta abierta: {producto, costo}.
//-- Se vacia cada vez que se entra, asi que para ver un gasto recien cargado
//-- alcanza con salir y volver a entrar.
Static axCache := {}

//---------------------------------------------------------------------------
// ZY1 - Movimientos del circuito de compra anticipada.
//
// Tres tipos de fila: CF compra prevista, FP gasto previsto y VF venta
// comprometida. El saldo de un producto es la suma de sus filas; no hay
// ningun campo de saldo que mirar.
//---------------------------------------------------------------------------
User Function AxZY1()

	Local oxBrw := Nil
	Local axCol := {}

	Private cCadastro := "Compra Anticipada - Movimientos"

	axCache := {}

	//-- El primer acceso crea la tabla fisica si todavia no existe.
	ChkFile("ZY1", .F.)

	dbSelectArea("ZY1")
	ZY1->(dbSetOrder(1))

	AAdd(axCol, FWBrwColumn():New())
	axCol[1]:SetData({|| xCusEst()})
	axCol[1]:SetTitle("Costo unit. previsto")
	axCol[1]:SetType("N")
	axCol[1]:SetSize(TamSX3("ZY1_CUSTUN")[1])
	axCol[1]:SetDecimal(TamSX3("ZY1_CUSTUN")[2])
	axCol[1]:SetPicture(PesqPict("ZY1", "ZY1_CUSTUN"))

	oxBrw := FWMBrowse():New()
	oxBrw:SetAlias("ZY1")
	oxBrw:SetDescription(cCadastro)
	oxBrw:SetMenuDef("AXCANT")
	oxBrw:SetColumns(axCol)
	oxBrw:DisableDetails()
	oxBrw:Activate()

Return .T.

/*/{Protheus.doc} MenuDef
Solo Buscar y Visualizar.

@type static function
@return array, opciones del menu
/*/
Static Function MenuDef()

	Local axRot := {}

	ADD OPTION axRot TITLE "Buscar"     ACTION "AxPesqui" OPERATION 1 ACCESS 0
	ADD OPTION axRot TITLE "Visualizar" ACTION "AxVisual" OPERATION 2 ACCESS 0

Return axRot

/*/{Protheus.doc} xCusEst
Costo unitario previsto que se muestra en cada fila. No se graba en ningun lado.

   CF y FP  el costo estimado del producto HOY: (valor CF + valor FP) / cantidad
            CF, el mismo que calcula U_CACOSTO. Es igual en todas las filas del
            producto, porque las filas guardan totales: la CF lo que se paga por
            la FOB, la FP lo que cuesta cada gasto. Cambia cada vez que llega un
            gasto nuevo, y por eso no se guarda en la fila.
   VF       el costo CONGELADO en la venta, ZY1_CUSTUN: el que tenia el producto
            cuando se grabo el pedido. Es el unico costo unitario que se graba.

Se calcula una sola vez por producto mientras la pantalla esta abierta: cada
U_CACOSTO es una consulta, y el browse pide el valor en cada fila que dibuja.

@type static function
@return numeric, costo unitario en moneda 1
/*/
Static Function xCusEst()

	Local cxProd := ""
	Local nxCos  := 0
	Local nxPos  := 0

	If AllTrim(ZY1->ZY1_TIPO) == "VF"
		Return ZY1->ZY1_CUSTUN
	EndIf

	cxProd := ZY1->ZY1_PROD

	nxPos := aScan(axCache, {|x| x[1] == cxProd})

	If nxPos > 0
		Return axCache[nxPos][2]
	EndIf

	If FindFunction("U_CACOSTO")
		nxCos := U_CACOSTO(cxProd)
	EndIf

	AAdd(axCache, {cxProd, nxCos})

Return nxCos
