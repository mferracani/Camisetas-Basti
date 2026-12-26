# Primer gol · diagnóstico de la build 21

## Qué se probó

Mati contó que Basti intentó jugar y no logró marcar. Para investigar la causa se tomó el motor Swift de `fc96837`, que corresponde a la versión distribuida. Se ensayaron 100 semillas por lado para cada uno de tres umbrales de remate. Cada ejecución termina al marcar el equipo controlado o al llegar a los 60 segundos efectivos. Se usaron las mismas semillas del 1 al 100 en cada condición, por lo que las seis series permiten comparar los mismos escenarios.

El jugador mantiene la dirección horizontal hacia el arco. Sin pique, presión ni selección del palo. Cuando tiene la pelota e ingresa en la franja indicada por la distancia horizontal a la línea de gol, pide tiro con la potencia equivalente a una pulsación de 100 ms. Si vuelve a recibir, puede repetir después de 700 ms. Las otras reposiciones se resuelven con un pase. Es una prueba de lógica con entradas sintéticas, sin interacción con la pantalla ni estimación de la probabilidad de éxito de un niño.

| Desde | Equipo | Partidos con tiro | Tiros | Atajadas | Partidos con gol antes de 60 s |
|---|---|---:|---:|---:|---:|
| 35 m | Local | 100 | 293 | 247 | 1 |
| 35 m | Visitante | 100 | 230 | 200 | 0 |
| 25 m | Local | 100 | 297 | 244 | 2 |
| 25 m | Visitante | 100 | 220 | 180 | 1 |
| 16 m | Local | 100 | 265 | 263 | 0 |
| 16 m | Visitante | 99 | 193 | 191 | 0 |

En total, 4 de 600 partidos con gol del equipo controlado. Desde 16 metros el arquero atajó 454 de 458 remates. Acercarse todavía más al arco no soluciona la dificultad. En `LiveBall.shoot` el rumbo horizontal equivale a apuntar al centro. Cerca del arco la dispersión es mínima y en `LiveTactics.keeperVelocity` el arquero anticipa la trayectoria. El tiempo que el niño sostiene el botón también determina la potencia en `LiveSession`.

## Qué revela la pantalla actual

Revisión de las capturas previas de iPad horizontal de 10 y 13 pulgadas en `build/Libre`. Son observaciones sobre la versión distribuida. La revisión completa de la nueva interfaz requiere su propio diseño, implementación y capturas.

| Criterio | Estado actual | Evidencia |
|---|---|---|
| Foco de la acción de gol | ❌ | Pique es el círculo de mayor tamaño y el único de relleno luminoso. Tiro compite con otros tres. |
| Comprensión sin lectura | ❌ | El aviso del saque requiere leer. El significado de mantener un botón se explica en la pausa. |
| Movimiento y acciones en grupos separados | ✅ | La palanca queda a la izquierda y el arco de acciones a la derecha en ambos tamaños. |
| Selección de equipo fijo | ✅ | En la previa se distinguen las camisetas y una marca de selección. |
| Identificación de ambos equipos al cambiar de dueño | ❌ | La build 21 mantiene un único equipo controlado durante el partido. |
| Tamaño mínimo de acciones | ✅ | Los controles tienen un mínimo de 56 pt en el código y en la prueba de interfaz anterior. |
| Estados de carga remota y validación de campos | N/A | No hay red ni campos editables durante el partido. |

## Repetición

Desde la raíz de esta copia local, ejecutar `sh build/PrimerGol/base21/repetir.sh`. Usa los tres archivos del motor de la revisión indicada mediante `git show`, tipos mínimos de apoyo y Swift 6 optimizado. El programa, las salidas y el comando quedan bajo `build/PrimerGol/base21`, fuera de Git. Dos ejecuciones produjeron la misma tabla.

## Comparación táctil de referencia

Se compiló en Debug el código de `fc96837` sin modificaciones del juego. En Xcode 26.4.1 con iPad de 10.ª generación simulado e iOS 26.4.1 pasaron las 28 pruebas de `LiveMatchTests` y `LibreUITests/testQuickMatchMoveShootPauseAndLeave`. El recorrido verificó la presencia y el tamaño de los cuatro botones de la interfaz anterior y la presencia del radar, movió la palanca, mantuvo tiro durante 440 ms, pausó, cambió el sonido, reanudó y salió. No mide facilidad de gol con un toque. Informe local en `build/PrimerGol/base21/xcode.json` y siete capturas de bienvenida a pausa en la misma carpeta.

## Repetición con Fácil

En el mismo entorno, `sh build/PrimerGol/facil/repetir.sh` compila los tres archivos Swift del motor de esta rama. Usa las mismas entradas, con la orden de tiro al tocar, sin carga. El ensayo por lado mantiene la selección fija durante el partido. Las medianas corresponden al tiempo efectivo del partido. Se contabilizan los remates hasta el primer gol o hasta 60 segundos.

| Desde | Equipo | Partidos con gol antes de 60 s | Remates | Mediana del primer gol |
|---|---|---:|---:|---:|
| 35 m | Local | 100/100 | 122 | 3,15 s |
| 35 m | Visitante | 100/100 | 123 | 3,15 s |
| 25 m | Local | 100/100 | 109 | 4,05 s |
| 25 m | Visitante | 100/100 | 108 | 4,05 s |
| 16 m | Local | 100/100 | 104 | 4,83 s |
| 16 m | Visitante | 100/100 | 104 | 4,83 s |

Los 600 partidos necesitaron 670 remates. Entre los intentos fallidos se registraron 22 atajadas y 5 bloqueos. La misma comparación con Normal y la potencia corta original produjo una tabla idéntica a la de la build 21, incluidos los 4 de 600 partidos con gol. No es una estimación de la capacidad de un niño.

Pruebas adicionales fuera de esos 600 partidos:

- Tocando tiro desde el centro o más cerca, 94 de 100 partidos por lado tuvieron gol antes del minuto. Rematar desde lejos sigue siendo más difícil.
- En AMBOS se probaron cuatro series de 100 semillas, alternando el equipo inicial y la inclinación de la palanca. Se avanzó 3,4 s con vector normalizado (±1, ±0,35), se soltó por un tercio de segundo y se tocó tiro una vez. La primera versión perdía la pelota en ambas series con inclinación positiva al cruzar la línea del central. Al acortar el toque del conductor cerca del defensor, cada serie dio 94 goles en el primer remate. Total de 376/400.
- Otras 100 partidas automáticas con cambios de rumbo, pases y tiros, 50 por dificultad en AMBOS, terminaron con tanteador consistente. En cada paso durante el juego se comprobó que el dueño efectivo fuera el seleccionado y que el equipo no cambiara durante una pelota sin dueño. Los 780 cambios durante el juego en Fácil y los 2435 en Normal excluyen los saques.
