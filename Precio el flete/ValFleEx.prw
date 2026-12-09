#include "totvs.ch"

/*/{Protheus.doc} ValFleEx
Calcula el costo de flete desde el maestro de depositos (NNR) segun
el tipo de entrega y la moneda seleccionada en el Pedido de Venta.

@type user function
@author Marco Melgar / Jose Cruz
@since 22/07/2025
@version 2.0

@param cDepDesti, Character, Codigo del deposito destino (M->C5_XDEPDES)
@param cRecogAlm, Character, Modalidad de entrega (M->C5_XRECALM: '2' = Envio a destino)

@return nRetorno, Numeric, Valor calculado del flete asignado a C5_XFRETE

@table SC5, NNR
@see MATA410
@obs Invocada reactivamente por los disparadores SX7 sobre C5_XDEPDES (seq 501)
     y C5_MOEDA (seq 503) bajo la condicion M->C5_XRECALM == "2".

@example
    // Ejecucion estandar mediante disparador:
    U_ValFleEx(M->C5_XDEPDES, M->C5_XRECALM)
/*/
User Function ValFleEx(cDepDesti, cRecogAlm)
    Local aArea    := GetArea()
    Local nRetorno := 0.00
    Local nCosto   := 0.00

    // FLETE NUEVO ENCENDIDO: NO TOCAR C5_XFRETE.
    //
    // Desde el pase de Precio y Flete la tarifa de C5_XFRETE la calcula el motor
    // nuevo -camion + ruta + distancia, Z21_PRECO-, no el maestro de depositos.
    //
    // SE DEVUELVE EL VALOR QUE YA TIENE EL CAMPO, NO CERO. A esta funcion la
    // llaman los disparadores 501 -C5_XDEPDES- y 503 -C5_MOEDA-, que GRABAN lo
    // que devuelve: un cero aca le borraria la tarifa al pedido cada vez que el
    // vendedor toca el deposito destino o la moneda.
    //
    // Con MV_XFLECOM en "N" el calculo de abajo corre intacto: es el volver
    // atras del pase, el mismo interruptor que usa M410AGRV.
    If AllTrim(SuperGetMV("MV_XFLECOM", .F., "N")) == "S"
        nRetorno := IIf(Type("M->C5_XFRETE") == "N", M->C5_XFRETE, 0)
        RestArea(aArea)
        Return nRetorno
    EndIf

    If !Empty(cDepDesti) .And. !Empty(cRecogAlm) .And. cRecogAlm == "2"
        nCosto := Posicione("NNR", 1, xFilial("NNR") + cDepDesti, "NNR_XFRETE")

        If M->C5_MOEDA == 2
            nRetorno := Round(nCosto * M->C5_TXMOEDA, 2)
        Else
            nRetorno := Round(nCosto, 2)
        EndIf
    EndIf

    RestArea(aArea)
Return nRetorno
