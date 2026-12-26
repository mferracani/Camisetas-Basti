# Revisión de la previa y de Fácil

[Plan de jerarquía y flujos](ux-spec.md#primer-gol) · [Esquema inicial](primer-gol.svg) · [Pruebas](qa-checklist.md)

Revisión de la interfaz con los criterios de `Skills-Mati/skills/ui-composition-criteria/SKILL.md`. Se revisaron capturas renderizadas por SwiftUI y Canvas, el video del amistoso y las superficies de toque del iPad simulado. Las referencias numéricas corresponden a los adjuntos de XCTest. Las diferencias respecto del dibujo inicial conservan el estadio, la perspectiva y los jugadores animados de Libre.

| Criterio | Estado | Evidencia |
|---|---|---|
| Grupos distinguibles de lejos | ✅ | Capturas 30 y 31 a 640 px. Posiciones de camisetas, palanca, tiro y pase distinguibles incluso en miniatura. |
| Foco y tres primeras referencias | ✅ | Pelota con su jugador, tiro y dirección. La flecha cambia de sentido entre 31 y 34. |
| Tipografía | ✅ | Títulos, acciones y datos con Stadium.headline y Stadium.type. En cancha se conserva el marcador. |
| Títulos de sección autónomos | N/A | La previa tiene una elección central y la cancha carece de secciones. |
| Énfasis reservado | ✅ | Selección y JUGAR en la previa. En la cancha se destaca el tiro junto con el jugador activo. |
| Sin textos de ayuda | ✅ | En Fácil el saque ya no exige leer instrucciones. Los pictogramas sustituyen el texto de acción y la pausa se centra en reanudar. |
| Espaciado | ✅ | Previa con 8 pt dentro de selectores y 16 entre acciones. Se usan las dimensiones adaptativas de Libre para el campo y la geometría circular de los controles. |
| Agrupación por proximidad | ✅ | Los botones a la derecha quedan juntos y separados del radar. |
| Contenedores necesarios | ✅ | El radar y el marcador tienen fondo para contrastar con el césped. La selección rodea la camiseta. |
| Alineación | ✅ | Eje central de radar y cancha. Marcador y pausa en la misma franja. |
| Ancho compacto | ✅ | En el menor iPad simulado se ven los dos equipos, las opciones, JUGAR y SIMULAR a la vez, sin scroll. No se verificó una ventana arbitraria de macOS. |
| Componentes conocidos y nuevos | ✅ | Se conservan palanca, radar, botones de estadio y uniformes. Los pictogramas y el selector de dos camisetas se justifican en el plan. |
| Variantes del sistema | ✅ | Ambos reutiliza ShirtView con el número del partido para evitar el fondo de las miniaturas del álbum. Sin modificación de ShirtView. |
| Una acción dominante por área | ✅ | JUGAR destaca en la previa. Tiro domina sobre pase en la cancha. |
| Acciones destructivas | ✅ | Pausa → SALIR → SALIR SIN GUARDAR. El recorrido de interfaz también comprueba el regreso a la previa. |
| Controles reconocibles y accesibles | ✅ | Iconos distintos, contorno y relleno. XCTest accede a palanca, tiro, pase y pausa. Falta una escucha de VoiceOver en hardware. |
| Acciones junto al objeto y salida visible | ✅ | Flecha junto al portador, pausa en el extremo superior. |
| Estructura consistente | ✅ | Se conservan las esquinas, el radar y la posición del marcador de Libre. |
| Nombres, comportamiento y patrones | ✅ | El mismo selector sirve para amistoso, liga, Mundial y copa. Ataque, defensa, pausa, festejo y saque conservan sus referencias. |
| Idioma | ✅ | Nombres y acciones en castellano y mayúsculas. Indicaciones de accesibilidad en español. |
| Estados | ✅ | Fase inicial, cambio de posesión, pelota suelta, gol, pausa y regreso, resultado, empate y penales. Los controles se retiran al terminar la jugada. |
| Vacío y carga | N/A | El partido opera localmente con equipos ya definidos. |
| Errores de campo | N/A | Sin ingreso de datos. |
| Respuesta al contacto | ✅ | El toque modifica el botón y dispara el tiro al recibir touchesBegan. La prueba unitaria verifica el remate antes de avanzar el reloj y antes de soltar. No se midió latencia física del panel. |
| Textos largos y listas | N/A | La cancha usa abreviaturas y dos equipos. La previa adapta el nombre a una línea. Se conservan el catálogo y sus pruebas de selección. |
| Finalidad del movimiento | ✅ | La palanca sigue al dedo. El cambio de dueño actualiza la marca, y el festejo devuelve la atención al gol. |
| Duración y aceleración | N/A | Sin transiciones nuevas temporizadas. Contacto y cambio de control inmediatos. El festejo de 1,65 s ya existente es una fase de juego. |
| Movimiento reducido | ✅ | La cámara reducida conserva las mismas posiciones de mundo, sin adelanto ni estela del tiro. Se comprueba en el recorrido diagonal de visitante con el ajuste de prueba de Debug. |
| Tamaño y separación | ✅ | Mínimo de 120 pt para tiro y 96 para pase. XCTest comprueba los tamaños y que sus rectángulos no se cruzan en el iPad de 10.ª generación. El resto conserva un mínimo de 56 pt. |
| Contraste y forma | ✅ | Con los colores opacos de Stadium, los pictogramas oscuros sobre lima y celeste superan 12 a 1. El aro, el triángulo, el subrayado y la dirección identifican la jugada sin depender del color. |
| Etiquetas de campo persistentes | N/A | Sin formularios. |

**Excepciones y verificación pendiente.** El partido se revisó en el simulador. ❌ Falta observar en un iPad físico si Basti reconoce por sí mismo las acciones y el cambio de camiseta y llega cómodo a los botones. La medición de goles de prueba no reemplaza esa observación.
