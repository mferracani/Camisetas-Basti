# Aprender jugando · candidata 23

Rama local `basti/juego-23` desde GitHub `513bda1`. Sin cambios en el alta, la previa ni el guardado. No se publicó. El número 23 se pasa a Xcode como CURRENT_PROJECT_VERSION, igual que en el flujo de distribución del repositorio. Comprobar disponibilidad antes de archivar.

## Para Basti

- Partido rápido → Ambos → Jugar. Empujá la palanca hacia la flecha y tocá la pelota verde para patear. Cuando cambia la camiseta que lleva la pelota, cambia la dirección del ataque.
- Con un rival cerca, el escudo naranja hace que ese rival vaya a buscar la pelota. Si la toca primero, ahora lo manejás a él. Si llega por atrás y choca primero, hay falta. En el área se patea desde el punto del penal. Afuera se puede patear o pasar.
- «Mirá la raya cuando sale la pelota. Esperá del lado del tilde y después corré. Si ya estabas del otro lado y vas a buscar la pelota, sale la bandera».
- En la tanda, pelota para patear y mano para atajar. Tocá una flecha.

## Decisiones

Se usa la regla de [fuera de juego de IFAB](https://www.theifab.com/laws/latest/offside/) adaptada al motor 2D. Se toma el punto del jugador al salir la pelota, el segundo rival más cercano al arco, la pelota y la mitad de cancha. El jugador en línea queda habilitado. No hay infracción por posición sola. El control o una disputa activa del receptor en el contacto dispara el indirecto. Un rival que controla limpia la foto. Rebotes en el palo y bloqueos sin control conservan la referencia del atacante. El primer envío de lateral, córner o saque de arco está exento. El motor no arbitra obstrucción visual al arquero ni partes del cuerpo por separado.

En Fácil se conserva el tiro al apoyar. El escudo activa al rival más cercano dentro de 6 m durante hasta 0,85 s. Se exige contacto por detrás con el cuerpo antes de llegar al balón. Se protege al arquero con la pelota en su área. La falta usa la posición del conductor, incluyendo la línea de 16,5 m. En el indirecto queda pase. En penal reglamentario queda tiro. En Normal, Ambos ofrece el escudo en lugar de hueco solo con un rival cerca y sin interrumpir una carga en curso.

## Evidencia reproducible

Ejecutar `bash scripts/compare-live.sh` en la raíz. Usa los tres modelos Live originales y los actuales con las mismas definiciones compartidas. En cada escenario se avanza, se suelta durante 20 pasos y se bifurca el mismo estado. Se cuenta recepción de un compañero distinto en 120 pasos y gol propio en 90, a 60 pasos por segundo. Se incluyen en el denominador los casos que perdieron la pelota antes de rematar.

| Escenarios en Fácil y Ambos | Recepciones 22 → candidata | Goles 22 → candidata |
| --- | --- | --- |
| 400, cuatro trayectorias de 204 pasos, inclinación ±0,35 y semillas 1 a 100 | 200 → 400 | 376 → 376 |
| 1.050, ambos lados, 21 inclinaciones, 25 duraciones de 60 a 300 pasos, semilla 1 | 886 → 936 | 895 → 895 |

El segundo ensayo pasa de 84,4 % a 89,1 % de pases completos. El primero repite posiciones, duplicar allí las recepciones no equivale a duplicar la calidad general. Sin medición del disfrute, tiempo de reacción o FPS de Basti.

Sonido generado localmente. Se eliminó la síntesis de silbato y sus llamadas en juego y simulación. Gol de 4,2 a 5,4 s, 460 a 840 palmadas sintetizadas, segunda respuesta de la tribuna, impacto y siete golpes de bombo. Pico PCM normalizado de 0,56 a 0,74. Verificar volumen percibido y equilibrio en parlantes reales.

## Plan de jerarquía y revisión

[Plan previo en seis puntos](ux-spec.md#aprender-jugando--plan-de-jerarquía). Prioridad para jugador y pelota, luego tiro y dirección. Reusar palanca, radar, botones y tipografía Stadium. Nuevas marcas de campo para explicar la posición en el momento del pase. Revisión en horizontal con capturas de XCUITest y renders Canvas desde jugadas reales.

| Grupo | Checklist |
| --- | --- |
| Jerarquía | ✅ Grupos distinguibles al reducir la captura. ✅ Foco en pelota, tiro y dirección. ✅ Tipos Stadium en marcador, acciones y gol. N/A títulos de sección. ✅ Acentos funcionales. ✅ Sin tutorial ni etiquetas de apoyo nuevas. |
| Espacio | ✅ Escala 8 y 16 para grupos nuevos. ✅ Distancia interior menor a separación entre acciones. ✅ Sin tarjetas. ✅ Centros alineados con arco de controles. ❌ Sin captura del iPad mini, solo A16 y revisión geométrica al mínimo. |
| Componentes | ✅ Reutilización y símbolos específicos documentados. ✅ Estilos del juego. ✅ Una primaria y hasta dos secundarias. ✅ Salida destructiva con confirmación existente. ✅ Botones reconocibles con etiqueta de accesibilidad. |
| Relación | ✅ Controles junto al juego y pausa visible. ✅ Mismo esqueleto de partido. ✅ Consistencia de acciones y gestos. ✅ Español. |
| Estados | ✅ Saque, posesión, disputa, interrupción, festejo y reposición. N/A vacío, carga y formularios. N/A errores de campos. ❌ Respuesta al apoyar comprobada en lógica, sin medición de latencia física menor a 100 ms. N/A listas o nuevas cadenas extensas. |
| Movimiento | ✅ Guía al arco, contacto y festejo. ✅ Cámara de salida de 300 ms. Excepción deliberada para la foto educativa de 1,55 s y la pausa de falta de 1 s, con reloj detenido. ✅ Reducir movimiento mantiene indicadores estáticos y elimina vibración de red y transición de cámara. |
| Accesibilidad | ✅ Nuevas acciones de 68 pt o más. ✅ Contraste de tinta sobre sol 10,6 a 1, hielo 12,4 y lima 15,6. Formas distintas. N/A etiquetas de formulario. |
