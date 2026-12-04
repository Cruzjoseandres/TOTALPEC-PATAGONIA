#include 'protheus.ch'
#include 'parmtype.ch'

/*
===============================================================================
 Programa : MA330FIM
 Autor    : Erick Etcheverry                              Fecha : 11/08/2026
 Desc.    : Punto de entrada del Recalculo de Costo Medio (MATA330).

            Se ejecuta al terminar TODO el recalculo, sin parametros. El
            estandar lo llama asi (MATA330.PRX, linea 1615):

               // P.E. utilizado para executar rotinas apos o recalculo.
               If lMA330Fim
                   ExecBlock("MA330FIM",.F.,.F.)
               EndIf

            Desde aca se dispara U_AtuCusCie(), que revaloriza las lineas de
            factura de VENTA FUTURA del periodo recien cerrado con el costo
            del cierre. Colgarlo de este punto y no de un job agendado hace
            que el orden -primero el cierre, despues la revalorizacion- quede
            garantizado por construccion, sin depender de a que hora corra
            nada.

 Uso      : TOTALPEC

 Periodo  : U_AtuCusCie() no recibe parametros: los toma de aca.
               desde  MV_ULMES + 1  (dia siguiente al cierre anterior)
               hasta  MV_PAR01      (fecha limite del cierre en curso,
                                     grupo de preguntas MTA330)
            Mismo patron que usan otros clientes en este mismo punto.

 Parametro: MV_XATUCIE  "S" = ejecuta la revalorizacion (default)
                        cualquier otro valor la saltea.
            Es un interruptor para poder desactivarla desde el Configurador
            si un cierre viene con problemas, sin tener que sacar el fuente
            del RPO ni recompilar en el medio de un cierre de mes.

 ATENCION :
  - Si el ambiente YA TIENE un MA330FIM compilado en el RPO haciendo otra
    cosa, este fuente lo PISA. En ese caso no hay que compilar este: hay que
    agregar la llamada a U_AtuCusCie() dentro del que ya existe. Antes de
    subirlo, confirmar en el RPO si el punto de entrada ya esta ocupado.
  - Este punto de entrada corre DENTRO del cierre. Nada de lo que se cuelgue
    aca debe abrir ventanas ni esperar al operador: por eso U_AtuCusCie() se
    llama sin el parametro visual y todo el detalle va al log.
  - Un error aca no debe abortar el cierre. La llamada va protegida con
    Begin Sequence / Recover: si algo falla, se registra en la consola y el
    cierre termina normalmente.
===============================================================================
*/

user function MA330FIM()

	Local bErrOld := Nil
	Local oErro   := Nil
	Local cAtuCie := AllTrim(Upper(SuperGetMV("MV_XATUCIE", .F., "S")))

	ConOut("MA330FIM - inicio (" + DtoC(dDataBase) + " " + Time() + ")")

	//---------------------------------------------------------------------
	// Revalorizacion de las facturas de venta futura del periodo cerrado.
	//---------------------------------------------------------------------
	If cAtuCie != "S"

		ConOut("MA330FIM - revalorizacion de venta futura DESACTIVADA (MV_XATUCIE = " + cAtuCie + ")")

	ElseIf !FindFunction("U_AtuCusCie")

		// ATUCUSVF todavia no esta en el RPO. No es un error del cierre:
		// se avisa y se sigue.
		ConOut("MA330FIM - U_AtuCusCie no esta en el RPO. No se revalorizo venta futura.")

	Else

		bErrOld := ErrorBlock({|e| Break(e) })

		Begin Sequence
			U_AtuCusCie()
		Recover Using oErro
			ConOut("MA330FIM - ERROR en U_AtuCusCie: " + ;
			       IIf(ValType(oErro) == "O", oErro:Description, "no informado"))
			ConOut("MA330FIM - el cierre continua. Revisar el log de ATUCUSVF.")
		End Sequence

		ErrorBlock(bErrOld)

	EndIf

	ConOut("MA330FIM - fin (" + Time() + ")")

Return .T.
