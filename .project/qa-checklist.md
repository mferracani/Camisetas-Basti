# QA Checklist — Camisetas Basti

## Primer gol · Fácil y Ambos

[Plan y flujo](ux-spec.md#primer-gol) · [Checklist visual](primer-gol-revision.md) · [Comparación reproducible](primer-gol-base.md#repetición-con-fácil) · [Seguridad](security-review.md)

- Referencia de GitHub `fc96837` y rama local `codex/feat-primer-gol`. Motor `8a1a947` y controles `6b89037`. Xcode 26.4.1, Swift 6, simuladores iOS 26.4.1 en horizontal, datos de catálogo.
- Casos unitarios nuevos en `LiveMatchTests`. Verifican un toque sin carga, ambos sentidos, saque tras cada gol, rebote, recuperación efectiva A→B→A, limpieza de órdenes al pausar, corte de una carga de Normal, palanca sostenida después de una atajada, carreras diagonales, cambios en las tres reposiciones y turnos de penales.
- Recorridos de interfaz. En `testEasyScoresForBothTeamsWithSingleTaps` se seleccionan las dos camisetas, se arrastra la palanca durante 3,4 s hacia cada arco y se toca tiro una sola vez en cada ataque. Se comprueban el 1–0 de Argentina, el saque de Francia, su empate y el saque de Argentina. El reloj es el real de 99 s. La semilla 1 fija la variación del disparo en Debug. No se cargan posiciones, resultado ni goles en la app.
- `testBothTeamsFollowRealSavesAndKeepTheBallAcrossPause` toca tiro desde el centro. El mando sigue en Argentina en vuelo. Francia retiene, se hace una pausa y al reanudar se remata hacia el otro arco. Argentina recupera. `testEasyDiagonalWithFixedVisitorAndReducedMotion` sale de Ambos, elige Francia, corre en diagonal y anota de un toque. Al sacar Argentina conserva el mando francés en defensa. La cámara reducida se activa mediante argumento de pruebas en Debug.
- Las regresiones incluyen partido completo y revancha en Normal, suspensión, selector de clubes, penales de copa, empate en liga, Mundial con 104 cruces, simulación, banco de suplentes, álbum, pintura y navegación. Pasaron sin omisiones los lotes `partidos` (34 unitarias y 8 de UI) y `regression` (133 unitarias y 13 de UI). Durante la revisión se corrigieron la interferencia del pique con la carga de Normal y los robos repetidos en el avance diagonal. Se repitieron los casos afectados.
- Resultado acumulado sin duplicar casos, 135 unitarias y 22 recorridos de interfaz aprobados. En el código final los lotes `final10` (iPad de 10.ª generación, 36 unitarias de partido y 4 recorridos) y `final13` (iPad Pro de 13 pulgadas M4, 135 unitarias y 2 recorridos) pasaron sin omisiones. Se repitieron los dos goles y la diagonal del visitante en ambos tamaños. Cada lote tiene su informe de Xcode en `build/PrimerGol/<lote>/xcode.json`. El video de `final10` está en `build/PrimerGol/Facil-Argentina-Francia.mp4`. Los adjuntos de XCTest y los scripts comparativos son locales y quedan fuera del repositorio.
- Se compiló Release para dispositivo arm64 sin firma durante QA. Tras integrar en `main`, se verificó la firma del archivo 1.0.0 (22) y se completó la [carga a TestFlight](../TESTFLIGHT.md). La prueba con Basti y la respuesta del panel físico siguen pendientes.

## Partidos jugables V3 · Libre · 25 de diciembre de 2026

Rama `codex/feat-partidos-jugables` desde `882b99a`. Xcode 26.4.1, Swift 6 y simuladores en horizontal. Para repetir, ver [Verificación local](../README.md#verificación-local). Usar un simulador de prueba. La prueba de camiseta completa la de Boca y la liga modifica el guardado del simulador.

### Juego, controles y resultados

- [x] 127 unitarias en verde. Las 28 de `LiveMatchTests` verifican que el saque espere la orden, que el mismo arranque admita retroceso, conducción o tiro, el manejo independiente de palanca y acciones, el primer toque al receptor indicado, la carga al soltar, el cambio de defensor, el quite con distancia y el enfriamiento. Se cubren intercepción, rebote, postes, pelota que cruza la línea, tiro al final, reposiciones y definición por pares.
- [x] La palanca y el arco tienen superficies de toque independientes. Las pruebas comprueban que pausar cancele la carga, que mantener presión al recuperar no se convierta en pase y que elegir un jugador no lo mueva hasta recibir dirección. Hay casos para las posiciones de cámara y radar y la indicación del jugador fuera del campo visible en ambos tamaños.
- [x] La copa se completa en dos órdenes de juego en los seis países del catálogo, con 166 cruces en total. Se comprueba el pase libre y que no se duplique un resultado ni se borre la otra rama. En el Mundial, M103 y M104 se resuelven con los equipos correctos. Cambiar una semifinal manualmente invalida ambos partidos de medalla y conserva la otra semifinal. Elegir al ganador vigente preserva el marcador y la tanda.
- [x] Compilación Release sin firma para el destino genérico iOS (arm64) y para simulador (arm64 y x86_64). Los plist y el archivo del proyecto son válidos. La única advertencia de compilación observada corresponde a la omisión de metadatos de App Intents. La app no usa ese framework. Ver [revisión de seguridad](security-review.md).

### Interfaz y rendimiento en iPad horizontal

- [x] Corrida completa final en el simulador iPad Pro de 13 pulgadas con iPadOS 26.4.1. Pasaron 146 de 146 casos, 127 unitarios y 19 de interfaz, sin omitidos ni fallos esperados. Se revisaron capturas de ambos tamaños. Los totales por destino se pueden consultar en los resúmenes de Xcode exportados a `build/Libre/Pruebas` en esta Mac.
- [x] Simulador de 10ª generación con iPadOS 26.4.1. La primera pasada en verde cubrió 123 pruebas unitarias y 19 de interfaz. Tras el ajuste de los remates largos se repitió Libre en este tamaño, con sus 28 unitarias y 6 de interfaz en verde. En la versión Release instalada se verificó la bienvenida y se comparó el ejecutable con el compilado para simulador.
- [x] Se esperó la entrada de la bienvenida y la apertura del álbum antes de tocar el filtro de país. La prueba pinta la local de Boca, vuelve al inicio y comprueba esa camiseta completada junto con las de otros equipos. Se corroboraron la copa argentina de 30 clubes, los penales en la simulación, la repetición, el banco, la pausa y el segundo plano.
- [x] El amistoso de extremo a extremo usa el reloj de 99 segundos y verifica ataque, defensa, final y revancha 0–0. Resuelve las coordenadas de los botones al sacar para que un gesto en curso sobreviva al silbato final. Los casos con reloj breve usan una variable exclusiva de Debug. Comprueban el cambio de rival, la interrupción sin resultados parciales, el visitante en el Mundial y su marcador después de simular todo, la tanda de la copa y el empate de liga en la misma fecha.
- [x] En el simulador de 10 pulgadas, con el motor final, se registraron 24 ventanas de 240 intervalos, con una media de 55,4 cuadros/s y 2,35 ms de dibujo por actualización. En el de 13 pulgadas, 17 ventanas con una media de 40,5 cuadros/s y 2,91 ms. `MatchRenderProbe` mide el comienzo y la duración de la operación de dibujo del Canvas en Debug. Las medias dependen de la carga de la Mac. No miden presentaciones de la GPU del iPad.

### Pruebas adicionales del motor

Ejecuciones locales con `swiftc -O`, los tres archivos `Models/Live*.swift` y tipos de apoyo mínimos. Son escenarios deterministas sin interfaz, separados del total de XCTest. Las tres series se repitieron con `sh build/Libre/Pruebas/verificar-motor.sh` y coincidieron los resultados. El material de reproducción de estas series está en la carpeta local de evidencias de esta Mac, excluida de Git. Los casos de regresión que cubren los hallazgos forman parte de `LiveMatchTests`.

- 96 partidos de 99 segundos con cuatro secuencias de órdenes, 24 por secuencia y ambos lados de la cancha. Conducir recto sin presionar dio un acumulado de 4 goles a favor y 62 en contra. Con pique y defensa activa fueron 18 y 16. Con cambios de dirección, 43 y 4. Alternando pases y remates, 49 y 18. Son comportamientos programados para comprobar que las decisiones cambian el juego. No miden la dificultad para un niño.
- 1.024 partidos alternando lado, eliminación o empate permitido y entregas de tiempo a 30, 60, 120 Hz o irregulares. Se verificaron posiciones y velocidades finitas, 22 jugadores, pertenencia del seleccionado, reloj, registro de goles y resultado reglamentario y de tanda. Todos cerraron, con 6.495.826 avances del reloj de prueba. Hubo laterales, córners, saques de arco, postes, atajadas, bloqueos y penales.
- En esa exploración apareció un remate muy largo que seguía marcado como tiro aun cuando rodaba lento. Se corrigieron la anticipación de la intercepción, el control de pelotas lentas, la disputa entre compañeros y rivales y la salida del arquero. En una serie dirigida de 400 remates desde ambos arcos, el percentil 95 del tiempo hasta recuperar o detener el juego pasó de 7,52 a 3,83 s. El máximo pasó de 9,10 a 4,63 s. En 92 de 400 jugadas la pelota quedaba suelta a menos de 3 m/s durante más de medio segundo. La serie final registró 0 de 400. Estas cifras describen exclusivamente esa prueba de remates largos.

### Prueba física y aceptación

- [ ] Mati y Basti, en iPad real, probar con ambos pulgares la diagonal, pique, tiro al soltar y cambio de defensor. Probar otro saque por la banda, centro, pérdida, quite y segundo plano. Revisar alcance, sensibilidad, ritmo y comprensión sin leer la guía.
- [ ] Confirmar controles con VoiceOver, efectos y silencio, Reducir movimiento, navegación en modo avión y estabilidad durante varios partidos. Verificar 60 cuadros/s con Instruments en equipo físico. La tasa de dibujo del simulador es orientativa.
- [ ] La evaluación subjetiva de la mejora y la autorización de distribución quedan fuera de la verificación local.

**Recomendación de QA.** Lista para prueba física con observaciones de rendimiento y ergonomía. Sin fallos bloqueantes en la verificación local. Los videos muestran una sesión de desarrollo anterior al último ajuste de remates largos. La captura `build/Libre/saque-final.png` corresponde a la corrida final de Libre en 10 pulgadas.

**Incidencia local de Simulator.** Al finalizar la grabación, el primer dispositivo temporal de 10 pulgadas quedó en estado de apagado pendiente. No se encontraron procesos activos de grabación y la eliminación individual agotó su tiempo de espera. No se reiniciaron los servicios compartidos. Las pruebas finales de 10 pulgadas y la instalación de Release se hicieron en un simulador independiente, `Basti Libre iPad 10`.

## Línea de base de Libre · 25 de diciembre de 2026

Antes de cambiar Swift, revisión de `882b99a` en Xcode 26.4.1 con iOS Simulator 26.4, configuración Debug y sin firma.

- Pasaron 96 pruebas unitarias. En el iPad de 10ª generación, `testWorldCupMatchPlaysToCompletionAndSavesGroupScore` reprodujo el partido automático México 2–1 Sudáfrica completo y comprobó la coincidencia del resultado al cerrar.
- Pasaron las dos pruebas de pausa con el iPad Pro de 13 pulgadas en horizontal. Se comprobó que la repetición recupera el instante oficial y que la sustitución de Messi por Lautaro conserva la pausa.
- Fallaron las cuatro pruebas antiguas de entrada y colección. En las grabaciones, `testHomeButtonsHaveMinimumSize`, `testBackButtonNavigation` y `testAlbumScreenLoads` quedaron en la bienvenida porque tocan sin esperar a que se habilite la entrada. `testCriticalFlowSplashToPaint` llegó al inicio, pero buscó una etiqueta con el emoji al final. Ninguna alcanzó el lienzo. Xcode también informa la falta de los dos archivos Nunito declarados en Info.plist.
- La vista previa reproducible de Argentina y Francia con `--match-preview --motion-diagnostics` registró 17 ventanas de 240 intervalos en iPad Pro de 13 pulgadas simulado. Promedio de las tasas por ventana de 43,1 cuadros/s y tiempo medio de dibujo de 2,51 ms. La medida corresponde al Canvas en Debug durante una sesión con otras pruebas, no a los cuadros presentados por la GPU de un iPad físico.
- La pantalla original de partido usa dos franjas fuera de la cancha para marcador, relato y acciones. En el simulador de 13 pulgadas iniciado en vertical se observaron bandas negras del sistema. Validar el juego con orientación horizontal real del simulador.

## Ritmo y pelota · 14 de diciembre de 2026

- [x] 74 XCTest de lógica y presentación en paquete aislado en macOS, incluidos tres casos nuevos. Se cubren aceleración y cadencia, recepciones anticipadas sin salto, continuidad después de recuperaciones y salida visible por ambos arcos en 16 partidos. Se mantienen los límites de velocidad y separación.
- [x] Revisión de secuencias generadas con SwiftUI a 60 cuadros por segundo. Misma contra antes y después, remate afuera, saque de arco, centro y gol. Es una reproducción local, sin medición de rendimiento del dispositivo.
- [x] Análisis sintáctico de la app y verificación Swift 6 para iOS Simulator del modelo y dibujo de cancha en Debug y Release. Para comprobar tipos de la app completa se usó una copia temporal con alias del property wrapper SwiftUI.State porque el entorno impidió ejecutar la macro de Xcode. El alias no integra el código del proyecto.
- [ ] En iPad, confirmar el ritmo real y los apoyos, especialmente en paredes y recuperaciones. Ver la salida por ambos arcos en cámara general y pelota parada. Repetir desde AFUERA hasta el saque. Probar pausa, cambios, audio, segundo plano y Reducir movimiento. Confirmar resultado y avance único de la llave.

## Incremento juego colectivo — 2026-09-07

- [x] 81 unitarios sin fallos: paredes con devolución adelantada, pases en movimiento, líneas de intercepción, contraataques con apoyos, variedad y duelos ganados/perdidos; regresiones de kits, marcador, pelota parada y persistencia.
- [x] Velocidad de posiciones realmente dibujadas en 27 partidos y continuidad del caché en doce semillas; límites originales conservados, sin relajar tests.
- [x] Seis XCUITests sin fallos: relatos tácticos, gol normal/Reduce Motion, pausa/reanudación, tiros libres/penales, tanda/cierre y partido completo con resultado persistido en fixture.
- [x] Build Release para iOS Simulator correcto; harness táctico de QA ausente del ejecutable Release.
- [x] Video normal de la app real en iPad Pro 13 (M5) Simulator: `build/match-dynamic-play/partido-dinamico-2026-09-07.mp4`.
- [ ] Revisión perceptual con Mati/Basti y GPU/temperatura en iPad físico.

Evidencia final: `/private/tmp/camisetas-dynamic-final.xcresult` (81 + 6), `/private/tmp/camisetas-dynamic-release.log`; detalle en `match-dynamic-play-2026-09-07.md`. Sin commit, push, merge ni nueva carga a TestFlight en este incremento.

## Distribución TestFlight build 16 — 2026-09-07

- [x] `main` limpio, sincronizado en `9d780a3`; preflight oficial de Mundial correcto.
- [x] Archive de `1.0.0 (16)` firmado y exportado con destino App Store Connect.
- [x] Xcode confirmó la carga exitosa y el estado inicial de procesamiento.
- [ ] Confirmar en App Store Connect que Apple finalizó el procesamiento; recién entonces habilitar el grupo interno que corresponda.
- [ ] Smoke manual en iPad de Reduce Motion y revisión perceptual de las carreras; el test automatizado no reemplaza esta instancia.

## Integración Git — 2026-09-07

- [x] Reejecución pre-merge: 76 unitarios sin fallos, en `/private/tmp/camisetas-premerge-20260907-unit.xcresult`.
- [x] Build Release para iOS Simulator correcto, en `/private/tmp/camisetas-premerge-20260907-release.log`.
- [x] Verificación completa anterior: 76 unitarios y cinco XCUITests, 81/81, en `/private/tmp/camisetas-running-fluidity-final.xcresult`; no se presentan los cinco de UI como reejecutados durante el merge.
- [x] Código probado en `35ff0eb`; el merge `9853908` sólo agrega `AGENTS.md`. Ramas publicadas, integración fast-forward a `main` y SHA remoto comprobado.
- [ ] QA de dispositivo físico y gaps manuales indicados en la corrección de carreras. No se realizó archive ni upload a TestFlight.

## Incremento motion natural — 2026-09-07

- [x] 74 unit tests, 0 fallos; incluye curvas/velocidad y zancada continuas, pausas reales, independencia del refresco y contacto del balón con el caché multijugada.
- [x] 22 jugadores legibles, separación dentro de cada equipo y continuidad renderizada en ocho semillas completas.
- [x] Reduce Motion sin giro, altura ni estela; conserva resultados e impacto.
- [x] Cuatro XCUITests: goles/Reduce Motion; tiro libre/penal en tres momentos normales y reducidos; tanda/cierre; partido completo y persistencia del resultado en fixture.
- [x] Reejecución posterior al refinamiento final del pateador: 74 unitarios + XCUITest de tanda/cierre, sin fallos.
- [x] Build Debug de pruebas y build Release para iOS Simulator, sin firma.
- [x] Inspección y grabaciones de la app real en iPad Pro 13 (M5); XCUITests en iPad A16, horizontal.
- [x] Muestreo del caché: promedio ~8 ms por 120 frames (~0,06 ms/frame) en test de Simulator. No mide Canvas/GPU ni certifica 60 FPS en hardware.
- [ ] FPS, temperatura, batería y legibilidad de la silueta compacta en iPad físico con Basti.

Evidencia: `/private/tmp/camisetas-motion-verification.xcresult` (74 + 4), `/private/tmp/camisetas-motion-final.xcresult` (74 + 1) y `match-natural-motion-2026-09-07.md`.

## Incremento Liga Argentina 2026 — 2026-09-07

- [x] Los 30 clubes oficiales LPF 2026 existen una sola vez en `CAMI_DATA.teams["arg"]`.
- [x] Los 30 clubes quedan sembrados en una llave de 32 plazas con dos pases libres.
- [x] Las ligas de 16 equipos mantienen el formato existente.
- [x] XCUITest abre `SIMULAR TORNEO`, selecciona Argentina y encuentra los 30 clubes.
- [x] Suite unitaria completa: 67 tests, 0 fallos.
- [x] Build Release para iOS Simulator correcto.
- [ ] Smoke manual en iPad físico.


## Incremento: camisetas y pelota parada — 2026-09-07

- [x] 139 equipos jugables / 278 kits cubiertos por selección explícita; todas las combinaciones conservan un kit original, sin recolor sintético.
- [x] Tests de rayas, damero, bandas, mitades, mangas, V y tres colores; referencias erróneas desasociadas sin borrar assets ni progreso.
- [x] 64 unit tests sin fallos: resultado determinista, continuidad, preparación/barrera, penal desde punto correcto, arquero en línea y mismo impacto en movimiento normal/reducido.
- [x] XCUITest de tiro libre y penal en preparación/remate/desenlace, con y sin Reducir movimiento.
- [x] XCUITest de gol y marcador con Reducir movimiento.
- [x] XCUITest de tanda: pelota en vuelo antes del gol, desenlace y cierre a Home.
- [x] Inspección real en Simulator iPad Pro 13: barrera y penal; grabación de dos jugadas normales en `build/match-kits-set-pieces/tiro-libre-y-penal.mp4`.
- [x] Reejecución final del partido completo desde fixture y persistencia del resultado: MEX 0–RSA 1, cierre y fixture no rejugable; 126.782 segundos.
- [x] Build Release final de este incremento (generic iOS Simulator, sin firma).
- [ ] Validación en iPad físico con Basti, FPS y autenticación de temporada de todas las camisetas heredadas.

Cuatro pruebas de interfaz focales pasaron: tres de presentación (100.675 segundos) y una del partido completo (126.782 segundos). El primer intento que informó cero tests se descarta; los resultados válidos están en `ui-verified.xcresult` y `final-tests.xcresult`. Límites/fuentes: `match-kits-set-pieces-2026-09-07.md` y `kit-audit-2026-09-07.md`.

**Fecha:** 2026-04-29
**QA Engineer:** Agent Kit QA
**Plataforma:** iOS 16+ / iPadOS 16+ / macOS 13+
**Orientación principal:** iPad Landscape
**Público objetivo:** Niños de 4 años

---

## 1. Flujo Crítico (Smoke Test)

| # | Paso | Criterio de aceptación | Estado |
|---|------|------------------------|--------|
| 1.1 | Abrir app | Splash muestra camiseta gris que se pinta sola en ~1.5s | ⬜ |
| 1.2 | Tap en splash | Transición suave a HomeView | ⬜ |
| 1.3 | Home: tap "JUGAR" | Navega a CountriesView con 6 países visibles | ⬜ |
| 1.4 | Seleccionar país | Navega a TeamsView con 10 equipos del país | ⬜ |
| 1.5 | Seleccionar equipo | Navega a TeamDetailView con home/away selector | ⬜ |
| 1.6 | Tap "PINTAR" | Navega a PaintView con camiseta gris + barra 0% | ⬜ |
| 1.7 | Pintar con dedo | La camiseta se revela; barra de progreso aumenta | ⬜ |
| 1.8 | Alcanzar 85% | Confetti + sonido celebrate; navega a FichaView | ⬜ |
| 1.9 | Ficha: tap "SEGUIR" | Vuelve a TeamDetailView; kit ahora tiene check verde | ⬜ |
| 1.10 | Home: tap "ÁLBUM" | Muestra grid de camisetas con estado correcto | ⬜ |

**Resultado esperado:** 10/10 pasos ✅ para aprobar build.

---

## 2. Usabilidad Infantil (4 años)

### Targets táctiles

| Elemento | Tamaño mínimo requerido | Estado |
|----------|------------------------|--------|
| Botón "JUGAR" | 200×104pt | ⬜ |
| Botón "ÁLBUM" | 160×80pt | ⬜ |
| Tarjeta de país | 120×140pt | ⬜ |
| Tarjeta de equipo | 100×120pt | ⬜ |
| Botón "PINTAR" | 200×104pt | ⬜ |
| Botón Back | 64×64pt | ⬜ |
| Botón repintar (🔄) | 56×56pt | ⬜ |
| Área de pintura | Mínimo 300×350pt | ⬜ |

### Feedback inmediato

| Acción | Feedback esperado | Estado |
|--------|-------------------|--------|
| Tap cualquier botón | Sonido "tap" + animación de presión | ⬜ |
| Pintar en camiseta | Sonido continuo (V2) + progreso visual | ⬜ |
| Completar camiseta | Sonido "celebrate" + confetti + vibración (V2) | ⬜ |
| Repintar (🔄) | Reset inmediato a 0% | ⬜ |
| Seleccionar kit en TeamDetail | Anillo naranja alrededor del seleccionado | ⬜ |

### Texto legible

| Requisito | Criterio | Estado |
|-----------|----------|--------|
| Todo en MAYÚSCULAS | Verificado en todas las vistas | ⬜ |
| Fuente Nunito Black cargada | Sin fallback a system font | ⬜ |
| Tamaño mínimo 11pt para labels | Verificado en AlbumCell/TeamCard | ⬜ |
| Tamaño 18pt+ para botones principales | Verificado | ⬜ |
| Alto contraste | Texto marrón (#3D2A1F) sobre crema (#FEF9E7) | ⬜ |

---

## 3. PaintView — Funcionalidad Core

| # | Escenario | Pasos | Resultado esperado | Estado |
|---|-----------|-------|-------------------|--------|
| 3.1 | Pintar normal | Deslizar dedo por la camiseta | Pixels se revelan; % sube | ⬜ |
| 3.2 | Pintar rápido | Movimientos rápidos del dedo | No se pierden strokes | ⬜ |
| 3.3 | Pintar fuera de área | Tocar fuera de la silueta | No afecta progreso; no crashea | ⬜ |
| 3.4 | Progreso persistente | Pintar 50%, salir, volver a entrar | Muestra 50% (o estado guardado) | ⬜ |
| 3.5 | Repintar | Tap en 🔄 | Reset a 0% inmediato | ⬜ |
| 3.6 | Completar | Pintar hasta 85%+ | Confetti + navigate a Ficha | ⬜ |
| 3.7 | Ghost finger | Esperar 3s sin pintar (si 0%) | Aparece 👆 animado | ⬜ |
| 3.8 | Múltiples touches | Intentar con 2 dedos simultáneos | Solo registra 1 (isMultipleTouchEnabled=false) | ⬜ |
| 3.9 | Performance | Pintar durante 30s seguidos | FPS > 55; sin lag | ⬜ |

---

## 4. Progreso y Persistencia

| # | Escenario | Pasos | Resultado esperado | Estado |
|---|-----------|-------|-------------------|--------|
| 4.1 | Guardado automático | Completar camiseta → home → album | Camiseta aparece en color con check | ⬜ |
| 4.2 | Kill app | Pintar 30% → kill app → reabrir | Vuelve a PaintView con 30% | ⬜ |
| 4.3 | Reset individual | Repintar camiseta ya completada | Vuelve a 0%; estrella se resta | ⬜ |
| 4.4 | Reset total | 5 taps en escudo favorito | Confirmar reset → todo vuelve a 0 | ⬜ |
| 4.5 | Trofeo país | Completar las 20 camisetas de un país | Trofeo aparece en GamesView | ⬜ |
| 4.6 | Sticker equipo | Completar home + away de un equipo | Sticker desbloqueado | ⬜ |

---

## 5. Audio

| # | Escenario | Resultado esperado | Estado |
|---|-----------|-------------------|--------|
| 5.1 | Tap en botón | Suena "tap.m4a" | ⬜ |
| 5.2 | Completar camiseta | Suena "celebrate.m4a" | ⬜ |
| 5.3 | Ficha aparece | Suena "success.m4a" | ⬜ |
| 5.4 | Silencio del dispositivo ON | Ningún sonido suena (modo ambient) | ⬜ |
| 5.5 | Volumen bajo | Sonidos se escuchan proporcionalmente | ⬜ |
| 5.6 | Auriculares conectados | Sonidos salen por auriculares | ⬜ |
| 5.7 | Archivo .m4a faltante | App no crashea; sonido simplemente no suena | ⬜ |

---

## 6. Orientación y Dispositivos

| Dispositivo | Orientación | Estado |
|-------------|-------------|--------|
| iPad Pro 12.9" | Landscape | ⬜ |
| iPad Air | Landscape | ⬜ |
| iPad mini | Landscape | ⬜ |
| iPad (base) | Landscape | ⬜ |
| iPhone 15 Pro Max | Portrait | ⬜ |
| iPhone SE | Portrait | ⬜ |
| macOS (Designed for iPad) | Ventana adaptable | ⬜ |

**Nota:** En portrait los grids pueden mostrar 2-3 columnas en lugar de 3-4. Verificar que no haya overflow.

---

## 7. Edge Cases

| # | Escenario | Resultado esperado | Estado |
|---|-----------|-------------------|--------|
| 7.1 | Doble tap rápido en botón | No navega 2 veces | ⬜ |
| 7.2 | Tap durante transición de confetti | Ignorado; sin crash | ⬜ |
| 7.3 | Memoria baja (simulado) | UserDefaults se guarda; no se pierde progreso | ⬜ |
| 7.4 | Modo oscuro del sistema | App mantiene tema claro (fondo crema) | ⬜ |
| 7.5 | Texto dinámico grande (AX) | Layout no se rompe; scroll funciona | ⬜ |
| 7.6 | VoiceOver activado | Labels descriptivos en botones principales | ⬜ |
| 7.7 | Sin fuentes Nunito instaladas | Fallback a system bold (aceptable pero no ideal) | ⬜ |

---

## 8. Rendimiento

| Métrica | Target | Herramienta | Estado |
|---------|--------|-------------|--------|
| Tiempo de lanzamiento | < 2s | Xcode Instruments | ⬜ |
| Uso de memoria (peak) | < 150MB | Xcode Memory Graph | ⬜ |
| FPS en PaintView | > 55fps | Xcode FPS Gauge | ⬜ |
| Tamaño de bundle | < 50MB | App Thinning Report | ⬜ |
| Binary size (ipa) | < 30MB | Organizer | ⬜ |

---

## 9. Tests Automatizados

| Suite | Archivo | Casos | Estado |
|-------|---------|-------|--------|
| Unit — ProgressStore | `ProgressStoreTests.swift` | 12 tests | ✅ Pass 2026-08-22 |
| Unit — PaintEngine | `PaintEngineTests.swift` | 10 tests | ✅ Pass 2026-08-22 |
| Unit — MatchSimulation | `MatchSimulationFactoryTests.swift` | 11 tests de motor + 3 de fixture | ✅ Pass 2026-08-22 |
| UI — Critical Flow | `CamisetasBastiUITests.swift` | 4 tests | ⚠️ No incluidos en el scheme actual; no cubren torneo |

**Comando para ejecutar:**
```bash
xcodebuild test -scheme CamisetasBasti -destination 'platform=iOS Simulator,name=iPad Air'
```

---

## 10. Simulación de partidos v2

### Cobertura automatizada

- [x] Misma semilla produce el mismo resultado y timeline.
- [x] Continuidad de pelota, jugadores, posesión y progreso entre beats.
- [x] Pases y recuperaciones de ambos equipos en todas las semillas probadas.
- [x] Presencia de remate afuera, atajada y bloqueo.
- [x] Goles de timeline iguales al marcador final.
- [x] Separación entre compañeros corregida por aspecto en `t = 0, 0.25, 0.5, 0.75, 1`.
- [x] Jugadores dentro del área jugable durante los reinicios.
- [x] Dueño de cada acción controlada ubicado sobre la pelota al comenzar.
- [x] Distribución ponderada favorece al equipo fuerte sin eliminar sorpresas.
- [x] Tanda de penales alterna 5 remates por equipo y respeta al ganador.

### Smoke visual en iPad (A16) horizontal — 2026-08-22

- [x] Navegación `Splash → Home → SIMULAR TORNEO → Partidos → partido`.
- [x] 6 jugadores por equipo, camiseta distinguible y pelota rastreable.
- [x] Pases, presión y duelo sin saltos de pelota.
- [x] Remate afuera visible, con feedback dentro de la cancha y posterior saque de arco.
- [x] Marcador, minuto, banda de relato y panel final legibles sin recortes.
- [x] VoiceOver recibe un único resumen de minuto, marcador y jugada; la cancha no expone 12 elementos decorativos.
- [ ] Ejecutar smoke manual específico con `Reduce Motion` antes del próximo TestFlight.
- [ ] Agregar un XCUITest determinístico del flujo torneo → partido → `CERRAR` → avance de llave.

---

## 11. Assets Faltantes (Bloqueantes para Submit)

| Asset | Ubicación | Estado |
|-------|-----------|--------|
| Nunito-Black.ttf | `Fonts/Nunito-Black.ttf` + Info.plist `UIAppFonts` | 🔴 Faltante |
| Nunito-Bold.ttf | `Fonts/Nunito-Bold.ttf` + Info.plist `UIAppFonts` | 🔴 Faltante |
| tap.m4a | `Sounds/tap.m4a` | 🔴 Faltante |
| success.m4a | `Sounds/success.m4a` | 🔴 Faltante |
| celebrate.m4a | `Sounds/celebrate.m4a` | 🔴 Faltante |
| error-soft.m4a | `Sounds/error-soft.m4a` | 🔴 Faltante |
| App Icon (1024×1024) | `Assets.xcassets/AppIcon.appiconset` | 🔴 Faltante |
| Launch Screen | `LaunchScreen.storyboard` o SwiftUI | 🔴 Faltante |

---

## Resumen de Aprobación

| Categoría | Items | Aprobados | Estado |
|-----------|-------|-----------|--------|
| Flujo crítico | 10 | 0 | ⬜ |
| Usabilidad infantil | 16 | 0 | ⬜ |
| PaintView | 9 | 0 | ⬜ |
| Progreso | 6 | 0 | ⬜ |
| Audio | 7 | 0 | ⬜ |
| Orientaciones | 7 | 0 | ⬜ |
| Edge cases | 7 | 0 | ⬜ |
| Rendimiento | 5 | 0 | ⬜ |
| Tests unitarios | 36 casos | 36 | ✅ |
| UI automatizada de torneo | 1 flujo requerido | 0 | ⚠️ Pendiente |
| Assets | 8 | 0 | 🔴 |

**Veredicto provisional:** ⬜ **NO APROBADO para submit** — faltan assets esenciales (fuentes, sonidos, icono, launch screen).

**Una vez agregados los assets:** Ejecutar tests y completar checklist manual.

## Iteración de partidos — 2026-09-07

- [x] Debug y Release para Simulator compilan; 48 tests unitarios pasan en iPad (A16), iOS 26.4.
- [x] Continuidad de pelota al soltar/recibir y entre beats; separación de 22 jugadores; altura y estela coherentes.
- [x] Gol termina dentro de la red y conserva continuidad con la reposición.
- [x] Primer remate dentro del primer 30% sobre 24 semillas, sin cambiar la duración total.
- [x] XCUITest de navegación normal, partido completo, cierre y guardado del marcador en zona.
- [x] XCUITest de gol antes/después de impacto y mismo resultado con Reduce Motion.
- [x] Revisión visual de jugadores, estadio y festejo; captura adicional en iPad de 13 pulgadas.
- [ ] Validación con Basti y medición de rendimiento en dispositivo físico.
- [ ] Pendiente previo: prueba completa de avance de llave en eliminación directa y VoiceOver manual.

Evidencia y comandos: `.project/match-experience-2026-09-07.md`. No se ejecutó toda la suite UI heredada. El bloqueo de pantalla de la Mac limitó el control manual final de Simulator; los XCUITests sí completaron. Esta verificación no equivale a aprobación de submit ni publicación.

---

## Handoff

Próximo paso: **SwiftUI Engineer / Product Manager**
- Agregar assets faltantes (fuentes, sonidos, iconos)
- Generar proyecto Xcode `.xcodeproj` con targets correctos
- Correr tests con `Cmd+U`

## Corrección de carreras y fluidez — 2026-09-07

- [x] 76 unitarios y 5 XCUITests focales, 81 pruebas sin fallos.
- [x] Velocidad de curva y de posiciones resueltas, 27 partidos deterministas; sin picos de separación fuera del límite del test.
- [x] Continuidad de poses, gait, balón, contactos e impacto; 22 jugadores y límites del campo.
- [x] Reloj monotónico, pausas, seek y fotogramas demorados; UI real en segundo plano cinco segundos y reanudación.
- [x] Tiros libres y penales: preparación, remate, resultado y marcador sin goles anticipados; equivalencia con Reduce Motion.
- [x] Tanda: impacto y cierre. Partido completo MEX–RSA: navegación, 110 s de juego, cierre y resultado persistido en la zona (129.501 s de test total).
- [x] Build Release para Simulator y `git diff --check` correctos.
- [x] Video real y revisión de secuencia de movimiento en iPad Pro 13 M5; muestra de cadencia de Canvas sin otras pruebas/compilación.
- [ ] FPS/GPU y temperatura en iPad físico; validación perceptual con Mati/Basti.
- [ ] Gaps previos: VoiceOver manual y flujo completo de avance de eliminación directa, no añadidos por este cambio.

Reporte: `.project/match-running-fluidity-2026-09-07.md`. Resultado verificable: `/private/tmp/camisetas-running-fluidity-final.xcresult`. Esto no autoriza publicación ni submit.

## Aprender jugando · candidata 23
[Plan, comparación y checklist de interfaz](juego-23.md). Mac mini, simulador iPad A16, horizontal, sin pruebas paralelas. Compilación Debug para simulador con CURRENT_PROJECT_VERSION=23. Verificación de tipos Swift 6 para arm64-apple-ios16.0 con SDK de dispositivo y sin DEBUG. Sin firma de distribución, instalación física ni publicación.

- Primera tanda completa de 140 pruebas unitarias en verde. Tras agregar la verificación de escenas desde saque, 42 pruebas LiveMatchTests en verde incluyendo la nueva. Son 141 casos unitarios únicos en lotes, sin sumar dos veces los repetidos.
- XCUITest sobre la entrada real de partido rápido. Fácil predeterminado, Ambos y Jugar. Gol en ambas direcciones con un toque, atajadas y recuperación con pausa, diagonal con visitante fijo y movimiento reducido, escudo visible al acercarse y cambio de equipo. Capturas de QA locales en build/Juego23.
- testPlayableRuleScenesFromKickoff usa el motor sin prefijar sanciones ni posiciones. Desde saque con semilla 1, correr 115 o 305 pasos derecho, soltar 18 y tocar quite. La primera jugada genera libre y la segunda penal. Para offside correr 430 pasos a 58 % en dirección (1, −0,8) normalizada, soltar 20 y pasar. Se guardan renders del campo en los adjuntos XCTest.
- Una corrida intermedia reinició la app de prueba durante el caso diagonal, sin diagnóstico de causa. La tanda de copa también detectó la pérdida del rótulo de rol. Se recuperaron PATEÁ y ATAJÁ junto al símbolo y se volvieron a ejecutar los casos. Sin extrapolar FPS ni respuesta física desde el simulador.
- Copa con tanda desde el cuadro de clubes, botones direccionales para patear y atajar, resultado del desempate y avance de llave aprobados por testCupPlaysShootoutWithBothRolesAndAdvances. Cinco recorridos distintos de interfaz en total.

## Tarjetas · candidata 24
[Plan de jerarquía](ux-spec.md#tarjetas--plan-de-jerarquía). iPad A16 en horizontal. Las dos primeras imágenes son capturas de XCUITest. Las otras son renders SwiftUI de jugadas del motor.

- ✅ 48 LiveMatchTests y 2 pruebas de interfaz sin fallos. Partido rápido → Ambos → Jugar en Fácil. [Amarilla al 8 de Francia](tarjetas-24/43.jpg) → [tiro libre argentino con dos acciones](tarjetas-24/44.jpg). Otro recorrido terminó 1 a 1 con toques simples.
- ✅ [Advertencia](tarjetas-24/Card-yellow.jpg), [dos amarillas al mismo jugador](tarjetas-24/Card-secondYellow.jpg) y [roja directa](tarjetas-24/Card-red.jpg). Pruebas de infractores distintos, penal y gol a ambos lados, pausa, revancha, equipo reducido, saques, offside y tanda.
- ✅ Mil contactos comunes con falta dieron 748 sin tarjeta y 252 amarillas. Mil graves dieron 498 sin tarjeta, 442 amarillas y 60 rojas. Semillas repetibles. El quite limpio no consume el sorteo.
- ✅ scripts/compare-live.sh reprodujo los resultados de la [23](juego-23.md) en las mismas series sin faltas. En 400 casos hubo 400 pases completos y 376 goles. En 1.050 hubo 936 pases completos y 895 goles. Esto mide regresión de pases y tiros, no dificultad tras una roja.
- ✅ Release sin firma para dispositivo con CURRENT_PROJECT_VERSION=24. Info.plist de com.camisetasbasti.app 1.0.0 (24), familia 2. Registros locales en build/Tarjetas24.
- ❌ Pendientes iPad físico, comprensión de Basti y VoiceOver real. Sin archivo firmado ni distribución. Comprobar número disponible al autorizar la subida.

### Checklist de composición
- ✅ Jerarquía y relación. Camiseta y tarjeta centradas durante la interrupción, marcador y pausa visibles. Sin instrucciones escritas.
- ✅ Espacio y componentes. Grupos de 8 y 16, margen de 24 a escala del partido. Se reutilizan camiseta, dorsal y tinta. Sin botones adicionales.
- ✅ Estados y movimiento. La señal aparece en 160 ms o sin animación con Reducir movimiento. Dura 1,65 s o 2,2 s para la doble y deja paso a la reposición.
- ✅ Accesibilidad. Símbolos distintos además del color y etiqueta con equipo, número y sanción. N/A formularios, listas, carga y nuevos objetivos táctiles.

## Cambios · 25
✅ 52 LiveMatchTests y 4 XCUITests en iPad A16, sin fallos. Partido rápido → Ambos → Jugar, dos cambios y cancelar, amarilla y tiro libre, gol de cada lado, pausa previa del banco de torneos. 10.000 contactos, 400 partidos y 1.450 recorridos por versión en la comparación de tiros. [Resultados, capturas antes y después y checklist](cambios-25.md). Sin dispositivo físico. Aviso de Xcode sobre futura obsolescencia de UIRequiresFullScreen.
