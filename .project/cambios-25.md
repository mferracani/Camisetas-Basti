# Cambios y tarjetas · 1.0.0 (25)

Desde 0ca47fd. [Plan de jerarquía](ux-spec.md#cambios--plan-de-jerarquía). Dos flechas arriba abren una pausa segura. En Ambos se inicia con el equipo controlado y se puede cambiar de escudo. Elegir camiseta de cancha y suplente compatible, confirmar o volver. El primer suplente es arquero. Se conservan los cinco cambios sin reingreso por lado del simulador de torneos.

## Resultados reproducibles
En 5.000 faltas comunes con semillas 1 a 5.000 se observaron 498 amarillas y cero rojas directas. En 5.000 graves hubo 993 amarillas y 51 rojas directas. La probabilidad de amarilla pasa de 25 % a 10 % en comunes y de 44 % a 20 % en graves. La roja directa baja de 6 % a 1 % en graves. Cada segunda amarilla suma una amarilla y una expulsión. Con siete jugadores se mantienen las faltas sin tarjetas adicionales.

`BASE=0ca47fd SCENARIOS=scripts/SeasonLive.swift bash scripts/compare-live.sh` reproduce 100 partidos por dificultad y versión, semillas 1 a 100, 99 segundos de juego, Ambos, pases, avance, quite y remate programados. No se colocaron jugadores para provocar faltas. Los tiempos de interrupción cambian qué acciones coinciden con la posesión. Es una muestra simulada, no una medición de Basti.

| Modo y build | Faltas | Amarillas por partido | Expulsiones por partido | Partidos con tarjeta | Goles |
|---|---:|---:|---:|---:|---:|
| Fácil 24 | 348 | 0,94 | 0,03 | 58 | 1253 |
| Fácil 25 | 344 | 0,36 | 0 | 30 | 1209 |
| Normal 24 | 397 | 1,06 | 0,08 | 67 | 117 |
| Normal 25 | 372 | 0,39 | 0,01 | 32 | 115 |

`BASE=0ca47fd bash scripts/compare-live.sh` compara pases y tiros independientes con entradas iguales. Ambas versiones suman 376 goles y 400 pases completos en 400 recorridos diagonales y 895 goles y 936 pases en 1.050 variados.

## Evidencia y revisión de interfaz
Antes en la 24 [falta](tarjetas-24/43.jpg) y [reposición](tarjetas-24/44.jpg). Después en la 25 [marcador](cambios-25/50.jpg), [amarilla](cambios-25/43.jpg), [tiro libre](cambios-25/44.jpg), [banco argentino](cambios-25/51.jpg), [entrada de Lautaro](cambios-25/52.jpg) y [banco francés](cambios-25/53.jpg). Capturas de XCUITest en iPad A16 horizontal.

| Área | Verificación |
|---|---|
| Jerarquía | ✅ Grupos visibles en miniatura. ✅ Equipo, camisetas y confirmar. ✅ Tipografía Stadium y estilos heredados del banco. ✅ Títulos breves por columna. ✅ Acentos de selección y rojo reservado a expulsión. ✅ Sin tutorial nuevo. |
| Espacio | ✅ Escala del juego. ✅ Distancias internas menores que entre columnas. ✅ Fondo oscuro sobre césped para contraste. ✅ Columnas y filas alineadas. ❌ Sin captura en iPad mini, se conserva desplazamiento vertical adaptativo. |
| Componentes | ✅ Banco, escudo y camisetas reutilizados. ✅ Sin duplicar componentes. ✅ Confirmar como primaria. ✅ Cambio irreversible con confirmación y cancelar disponible. ✅ Iconos con etiquetas accesibles. |
| Relación | ✅ Confirmar junto al resumen, volver arriba. ✅ Mismo banco que torneos. ✅ Patrón de selección compartido. ✅ Español y nombres en mayúsculas. |
| Estados | ✅ Sin selección, selección, incompatibilidad, cambio y banco agotado. N/A carga remota. N/A errores de campos. ✅ Respuesta directa al tocar, sin medición física de latencia. ✅ Planteles de 16 y nombres largos, capacidad de banco de 5 a 0 en lógica. |
| Movimiento | ✅ Orientación por flechas y actualización por conteo. ✅ Entrada de 220 ms y contador de 180 ms. ✅ Reducir movimiento elimina las transiciones nuevas. El aviso permanece 1,45 s para reconocer los dorsales sin bloquear controles. |
| Accesibilidad | ✅ Objetivos de al menos 52 pt. ✅ Texto claro sobre tinta y oscuro sobre selección, marca de expulsión y flechas distintas. N/A etiquetas de formulario. ❌ Sin verificación física de VoiceOver, sonido o comprensión infantil. |
