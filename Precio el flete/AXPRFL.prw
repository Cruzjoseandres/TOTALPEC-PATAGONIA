#Include 'Protheus.ch'
#Include 'ParmType.ch'
#Include 'RWMAKE.CH'

/*
=============================================================================
=== Programa = AXPRFL  = Autor = ERICK ETCHEVERRY = Fecha = 11/09/2026    ===
=============================================================================
=== Desc.    = Mantenimiento de los seis maestros del desarrollo de       ===
===          = Composicion de Precio y Flete (MIT044 - TOTALPEC):         ===
===          =                                                            ===
===          =   U_AxZAA   ZAA  Canales de venta                          ===
===          =   U_AxZAB   ZAB  Jerarquia de cliente                      ===
===          =   U_AxZAC   ZAC  Categoria de credito                      ===
===          =   U_AxZAD   ZAD  Tipos de camion                           ===
===          =   U_AxZAE   ZAE  Rutas de entrega                          ===
===          =   U_AxZAF   ZAF  Distancias                                ===
===          =                                                            ===
===          = Son seis rutinas separadas y no una con parametro porque   ===
===          = cada opcion del menu llama a una funcion sin argumentos.    ===
===          =                                                            ===
=== Uso      = Compilar DESPUES de U_InsPrFl() y U_CriaTbPF(): hasta      ===
===          = que las tablas no existen, AxCadastro no tiene que abrir.  ===
===          = Registrar cada una en el menu de SIGAFAT segun el paso 06  ===
===          = del documento de implantacion.                             ===
===          =                                                            ===
=== Ojo      = AxCadastro alcanza porque los seis son maestros planos, sin ===
===          = tabla hija. Las validaciones -rango del porcentaje, tipo    ===
===          = 1 o 2, que el peso final no sea menor que el inicial- ya    ===
===          = viven en el X3_VALID de cada campo, asi que se aplican aca  ===
===          = sin escribir una linea mas.                                ===
=============================================================================
=== Cliente  = TOTALPEC S.A.                                              ===
=============================================================================
*/

//---------------------------------------------------------------------------
// ZAA - Canales de venta.
// Se vincula al vendedor por A3_XCANAL. Aporta su porcentaje a la
// composicion del precio.
//---------------------------------------------------------------------------
User Function AxZAA()

	AxCadastro("ZAA", "Canales de Venta")

Return .T.

//---------------------------------------------------------------------------
// ZAB - Jerarquia de cliente.
// Se vincula al cliente por A1_XJERARQ. Reemplaza a la tabla generica Z2,
// que no podia llevar el porcentaje ni el tipo.
//---------------------------------------------------------------------------
User Function AxZAB()

	AxCadastro("ZAB", "Jerarquia de Cliente")

Return .T.

//---------------------------------------------------------------------------
// ZAC - Categoria de credito.
// Se vincula al cliente por A1_XCATCR. Reemplaza a la tabla generica Z1.
//---------------------------------------------------------------------------
User Function AxZAC()

	AxCadastro("ZAC", "Categoria de Credito")

Return .T.

//---------------------------------------------------------------------------
// ZAD - Tipos de camion.
// El rango de peso es lo que permite proponer el camion solo a partir del
// peso bruto del pedido. Los rangos NO deben solaparse: si un peso cae en
// dos camiones gana el primero del indice, y el resultado pasa a depender
// del orden de carga, que no es un criterio.
//---------------------------------------------------------------------------
User Function AxZAD()

	AxCadastro("ZAD", "Tipos de Camion")

Return .T.

//---------------------------------------------------------------------------
// ZAE - Rutas de entrega.
// Junto con el camion y la distancia forma la clave de la tarifa Z21.
//---------------------------------------------------------------------------
User Function AxZAE()

	AxCadastro("ZAE", "Rutas de Entrega")

Return .T.

//---------------------------------------------------------------------------
// ZAF - Distancias.
// El rango de kilometros cumple el mismo papel que el de peso en la ZAD.
//---------------------------------------------------------------------------
User Function AxZAF()

	AxCadastro("ZAF", "Distancias")

Return .T.
