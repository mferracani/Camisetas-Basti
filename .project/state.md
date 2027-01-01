# Project State

## Fase actual
Cambios · 25 con QA de simulador completo. Ver el último apartado.

## Primer gol · después de la build 21

- Mati informó que Basti, de cinco años, jugó sin poder marcar. Pidió asistencia para que pueda anotar con un toque, dos acciones comprensibles sin leer y control opcional de ambos equipos según la posesión. La build 21 se había aprobado solo con Libre y cuatro acciones.
- La rama `codex/feat-primer-gol` parte de `origin/main` en `fc96837`. Gate 1 de [PRD 4.11](../PRD.md#411-primer-gol--revisión-de-la-build-21) cubierto por la aclaración de Mati transmitida después del diagnóstico en el hilo de origen. Pidió continuar con asistencia en Fácil, control de ambos equipos y conservar Normal sin ayudas.
- Gate 2 ✅ para [flujos y controles](ux-spec.md#primer-gol). Mati respondió «Sí, apruebo los controles. Implementá el modo Fácil y probalo en el simulador para asegurarte de que Basti pueda hacer goles con los dos equipos».
- Datos locales y revisión de diseño. Se reutiliza el [contrato de Libre](backend-spec.md) con el mismo ciclo de vida, entradas y resultado. Dificultad y control de ambos son elecciones efímeras de la previa ya descritas en UX. La posesión corresponde al dueño efectivo, sin persistir ni transmitir jugadas. Sin cambios en permisos, progreso ni esquema local. Handoff a SwiftUI, después seguridad y QA.
- [Diagnóstico de la build 21](primer-gol-base.md). Al avanzar derecho y rematar con potencia de toque corto, el equipo controlado marcó durante el primer minuto en 4 de 600 escenarios sintéticos. Desde 16 m, ningún gol en 200 partidos. Se verificó dos veces sobre la base sin cambios de código.
- Referencia de la build 21 comprobada en iPad 10 simulado con 28 pruebas unitarias y un recorrido de interfaz. Se revisaron el esquema inicial y la [interfaz en simulador](primer-gol-revision.md).
- Gate 3 ✅. Motor `8a1a947` y controles `6b89037`. FÁCIL predeterminado, AMBOS opcional, NORMAL disponible. Tiro al apoyar, avance protegido frente al defensor, apoyo para recibir, dos acciones en Fácil, pique al borde de la palanca en Normal. Se preservan la orientación de cámara, los jugadores y la simulación. Ver [guía](../README.md#jugar-en-fácil) y [seguridad](security-review.md).
- [QA](qa-checklist.md) completada en simuladores iPad 10.ª generación y Pro de 13 pulgadas. Pasaron 135 pruebas unitarias y 22 de interfaz en lotes. Argentina 1–1 Francia en un mismo partido con dos toques de tiro. El ensayo de 600 partidos con equipo fijo dio 600 con gol dentro del minuto, en 670 tiros. En diagonal con AMBOS, 376 de 400 con gol de primer remate. Normal reprodujo la referencia.
- Mati autorizó la entrega con «Sí, integrá a main y subí la build 22 a TestFlight así lo pruebo con Basti». Se integró y sincronizó `6cb8557` con GitHub. El 28 de diciembre se subió el archivo firmado del 26 de diciembre sin recompilar ni cambiar el número. Ver [registro de distribución](../TESTFLIGHT.md).
- Handoff a Mati. Probar Fácil con Ambos en el iPad físico y observar si Basti distingue los botones, alcanza el tiro y puede marcar hacia los dos arcos sin instrucciones.

## Partidos jugables · 25 de diciembre de 2026

- Base local `882b99a`, rama `codex/feat-partidos-jugables`. Mati pidió poder jugar los encuentros, controlar el movimiento a la izquierda y las acciones a la derecha, y mejorar la interfaz y la dinámica.
- Aclaración de Mati tras la propuesta inicial: quiere jugar libremente y pidió estudiar primero las referencias. Se amplió el PRD con conducción continua de 360 grados, juego sin pelota, control del pase y la defensa, pelota suelta, reposiciones y asistencia opcional. La aclaración no se registra como aprobación.
- La aprobación del partido automático no cubre el resultado en vivo bajo control del usuario. El alcance y los criterios de la ampliación están en [PRD, sección 4.10](../PRD.md#410-partidos-jugables--v3--25-de-diciembre-de-2026).
- Gate 1 V3 aprobado por Mati en esta conversación el 25 de diciembre de 2026. «Apruebo el alcance solo con Libre». Se retiró la asistencia opcional.
- UX. Tras revisar la ficha argentina de FC Mobile 27 para iPad a pedido de Mati, se reemplazó el rombo inicial por un arco de cuatro acciones con radar central. Ver [ataque](libre-ataque.svg), [defensa](libre-defensa.svg) y [flujos](ux-spec.md). La galería muestra el ataque. La defensa es una adaptación propia para el alcance de Libre.
- Gate 2 V3 aprobado por Mati en esta conversación tras la segunda revisión. «Sí, implementá los controles en arco con radar».
- Implementación local. Partido rápido y previa común para Mundial, copa y liga. Los dos lados se pueden jugar o simular. La liga sigue guardándose por país. El amistoso y los cruces de copa y Mundial se mantienen en memoria. Solo se entrega un resultado al terminar y volver. Los penales se guardan por separado. La simulación conserva sus cambios y repeticiones.
- Arquitectura. Swift 6, SwiftUI, Canvas y superficies UIKit para los dedos. El motor de Libre calcula posiciones, pelota y contacto a 60 pasos por segundo y comparte una instantánea con la cámara y el radar. No hay migraciones, nuevos paquetes, permisos ni servicios. Ver [contrato](backend-spec.md) y [seguridad](security-review.md).
- Presentación. Nueva portada local, inicio, previa, cancha, resultados y menús de torneo y colección. El álbum identifica cada camiseta por equipo y variante. Continúan disponibles los datos previos. Se usan fuentes del sistema porque los dos archivos Nunito declarados en la base estaban ausentes.
- Correcciones de continuidad. En la copa se distribuyen los pases libres sin cruces vacíos y las ramas pueden jugarse en distinto orden. El Mundial llega a 104 partidos con tercer puesto. Una elección manual que cambia los equipos invalida solo los cruces que ya no corresponden.
- Evidencia local en [QA](qa-checklist.md) y reproducción en el [README](../README.md). En esta Mac, `build/Libre` conserva la guía interactiva, las capturas y dos videos de prueba. La carpeta está excluida de Git y del paquete de la app.
- Gate 3 V3 completado localmente. Datos, SwiftUI, seguridad y QA documentados. En el simulador de 13 pulgadas pasaron las 146 pruebas y en el de 10 se repitieron los 34 casos finales de Libre. Compilación Release sin firma para iPad y simulador. La distribución se realizó después del cierre local con autorización de Mati.
- Handoff de QA a Mati y Basti. Evaluar en el iPad el alcance de los pulgares, la lectura sin ayuda, la dificultad y el disfrute. Validar sonido, VoiceOver, fluidez y temperatura en sesiones consecutivas. Objetivo de 60 cuadros por segundo pendiente de medición física. La aprobación de producto y controles registrada arriba corresponde al alcance y el diseño.

## Gate status · alcance anterior
- [x] Gate 1: PRD aprobado
- [x] Gate 2: UX aprobado
- [x] Gate 3: Build completo

## Movimiento y pelota en juego · 14 de diciembre de 2026

Candidato posterior a la prueba en iPad de la versión 19. Base c03d098, rama `codex/basti-ritmo-y-pelota`.

- Se mantiene el partido automático de 99 segundos. El receptor acelera antes que la marca, la zancada se adapta a la velocidad y la postura anticipa el control. Los pases cortos pueden llegar antes. El primer toque, el giro y los apoyos usan el mismo reloj que la repetición.
- En la cámara del partido, los remates desviados cruzan la línea, pican y siguen visibles fuera de la cancha hasta el corte al saque de arco. En una atajada o un bloqueo, el jugador que recupera mantiene la posesión visible. Se conserva el modo discreto de Reducir movimiento.
- Seguridad y QA registrados en sus documentos. 74 pruebas de macOS en verde, con video comparativo y verificación de tipos del campo para iOS. Pendiente validar la aplicación completa en Xcode y el rendimiento real en iPad. Sin firma ni distribución de esta iteración.

## Remates y escudos · 14 de diciembre de 2026

Candidato de prueba sobre 49a7dae en `codex/copa-basti-camaras`.

- En los pases y remates, la postura toma como referencia el punto de contacto al soltar la pelota. El botín acompaña el golpe sin perseguir el balón en vuelo. Se ajustaron el pie de apoyo, la recepción y la profundidad en las cámaras de penal y tiro libre, y el impacto en la tanda. Sin cambios en el resultado ni en la duración.
- 89 clubes y 64 selecciones con escudo local. Se incorporaron 14 clubes argentinos y 64 selecciones al catálogo de imágenes. Se revisaron los 75 archivos anteriores para mejorar el encuadre y la legibilidad. Los escudos se usan en cancha, cambios, tablas, fixture, fichas y celebración. Hay una alternativa dibujada si la imagen falla. Se mantienen las banderas en los tamaños grandes de selección.
- Verificación local en macOS. 71 pruebas de lógica y presentación sin fallos, incluida la continuidad del punto de impacto. Se validaron 153 PNG distintos, se revisaron renders de SwiftUI y se verificaron tipos con Swift 6 y el SDK de iOS Simulator en Debug y Release. La prueba de carga por UIImage requiere un host iOS.
- El cambio usa recursos incluidos y no agrega accesos de red, datos personales ni permisos. Referencias de imágenes disponibles en el [registro parcial de fuentes](escudos-fuentes.md). Revisar derechos de los escudos antes de distribuir.
- Próximo paso de QA en iPad. Probar en modo avión la carga de imágenes, el audio y la voz, la fluidez, VoiceOver, Reducir movimiento, repetición, vuelta desde segundo plano y avance único del ganador. Sin firma ni distribución.

## Planteles, cambios y liga corta · 14 de diciembre de 2026

Segunda iteración sobre 8bf1552. Candidato para pruebas en iPad.

- La simulación dura 99 segundos en movimiento normal y la tanda 50. Se ajustaron el cuerpo articulado, las manos del arquero, la zancada, los botines y el número de camiseta. El cartel identifica al protagonista en imprenta mayúscula.
- CAMBIOS pausa el reloj y permite elegir el equipo, el jugador que sale y el suplente. Cinco cambios por equipo, con un arquero de reserva. El toque lee el nombre mediante síntesis del sistema. Sin micrófono ni grabación. Los cambios afectan a quienes ejecutan y festejan las jugadas y a sus dorsales. El resultado se sigue generando al iniciar. La repetición usa el plantel correspondiente al instante reproducido.
- LIGA sortea divisiones de cinco o seis clubes del país. Cinco fechas, tres puntos por triunfo y uno por empate. Desempate por diferencia de gol, goles a favor y orden del sorteo. Sube el primero y baja el último en cada frontera. El cuadro de la copa sigue siendo eliminatorio. Persistencia por país en UserDefaults, independiente del álbum.
- Datos de referencia para el 4-3-3 del juego, once y cinco suplentes. Sin sincronización de mercado. Selecciones del Mundial según [FIFA](https://fdp.fifa.org/assetspublic/ce281/pdf/SquadLists-English.pdf), extras según planillas de eliminatorias y Copa Africana. Argentina 2026 e Inglaterra 2026/27 según planteles públicos, con cotejos en clubes y [Premier League](https://www.premierleague.com/en/news/4725682/all-20-premier-league-clubs-squad-numbers-for-202627-season). España, Francia, Alemania e Italia según [FootballSquads](https://www.footballsquads.co.uk/) 2025/26. No se verificó cada dorsal de club en una fuente oficial. Se conserva el arte del álbum. El dibujo de cancha simplifica estampados y tonos.
- QA local. 69 pruebas en paquete aislado macOS, incluidos 153 planteles, 306 camisetas, cambios y calendario. Se simularon 48 temporadas en seis países. Swift 6 con SDK de iOS Simulator en Debug y Release. Se revisaron renders aislados de SwiftUI. Pendientes en dispositivo las pruebas XCUITest, la voz, el audio, el rendimiento y el flujo completo de torneo. Sin distribución.

## Candidato de partido · 14 de diciembre de 2026

Base 6837138. El pedido de ampliar el juego se trabajó sobre la simulación de partido. Se conservan las decisiones vigentes sobre equipos, resultado y duración. Como ampliación de la UX anterior se propone pausa y repetición local. Falta validar la interacción en iPad antes de darla por aprobada o distribuirla.

- Producto y UX. El partido sigue solo. PAUSA detiene la reproducción y SEGUIR la retoma. OTRA VEZ repite hasta seis segundos dentro de la fase actual. VOLVER restaura el momento y la pausa previa. El minuto y el marcador oficiales se mantienen durante la repetición.
- Datos y SwiftUI. Se conserva la generación del resultado. Se modifican las combinaciones de salida, los apoyos, los bloqueos y las posiciones de remate. Los arqueros, el césped, la red y los indicadores se dibujan en el Canvas existente. Se utiliza el mismo reloj, sin almacenamiento adicional.
- Presentación. Se ajustaron desmarques, trayectorias y recepción de pases. La cámara sigue la jugada, pasa detrás del ejecutante en penales y tiros libres y se acerca al goleador en el festejo. La tanda tiene su propia vista. El audio sintetizado sigue los tiempos de contacto y remate. Movimiento reducido mantiene una vista general.
- Privacidad. Revisión del cambio sin nuevas dependencias, permisos, red, cuentas, analítica ni datos personales. El estado de la repetición es efímero.
- QA. Comparación determinista de 1.000 semillas ante Brasil y 1.000 ante Curazao. En las 2.000 se conservaron marcador, ganador, definición por penales, eventos y siguiente valor del generador. Pasaron 55 pruebas de simulación y catálogo en un paquete de prueba de macOS. Verificación de tipos Swift 6 con SDK de simulador. Evaluación visual a ciegas por fotogramas. Sigue habiendo superposiciones puntuales entre rivales.
- Siguiente paso de QA. Ejecutar en iPad el XCUITest de repetición, probar VoiceOver, movimiento reducido, penales, segundo plano y reanudación. Medir cuadros por segundo y comprobar que el cuadro del torneo avanza una sola vez. Comprobar audio y sincronización en dispositivo. Sin distribución ni firma.

## Decisiones tomadas
- Iteración posterior a la prueba de Mati: movimiento individual aceptado; se implementaron paredes, pases al espacio, cambios de frente, gambetas, intercepciones reales, quites y contraataques con apoyos. Los jugadores se desmarcan, dan amplitud, presionan y cubren con roles distintos. Rama `codex/feat-dynamic-match-play`, base `3f6b0d8`, sin commit/publicación nueva. Gates reutilizados dentro del mismo flujo; cámara, kits, duración, resultados y persistencia conservados. Verificación final: 81 unitarios, seis XCUITests y build Release correctos; velocidad y continuidad de posiciones reales, video normal de Simulator y partido completo con resultado guardado. Evidencia y límites: `.project/match-dynamic-play-2026-09-07.md`.
- Distribución TestFlight solicitada por Mati el 2026-09-07: desde `main` limpio y sincronizado en `9d780a3`, el preflight oficial pasó para la versión `1.0.0` build `16`. El archive firmado y la exportación con destino App Store Connect terminaron correctamente; Xcode confirmó “Upload succeeded” y que el paquete quedó procesándose. Archive local: `build/TestFlight/CamisetasBasti-build16-worldcup.xcarchive`. El procesamiento de Apple, disponibilidad para testers y asignación a grupos siguen pendientes; no se los declara completados con la carga.
- Integración Git solicitada por Mati el 2026-09-07: «commit y luego hace push de todos los cambios pendientes y merge». Liga Argentina (`36cd5b6`), motion/fluidez (`35ff0eb`) y reglas del proyecto (`9831774`) integrados y publicados en `main` mediante `9853908`, verificado con `git ls-remote`. Las tres ramas de trabajo también están publicadas. Revalidación previa al merge: 76 unitarios y build Release para Simulator correctos; los cinco XCUITests de la verificación final anterior siguen siendo la evidencia de UI del mismo código. Sin archive, upload ni cambios en TestFlight en esta operación.
- Corrección de fluidez solicitada por Mati: la revisión anterior seguía mostrando carreras rápidas y trabadas. Se corrigieron destinos lejanos de receptores, carreras con aceleración-crucero-frenada y cruces anticipados; reloj único sincronizado con pantalla. Se usa el extremo pausado del rango aprobado: 110 s, sin velocidad aleatoria; Reduce Motion conserva 100 s y tanda 70 s. Se quitan intercambios redundantes entre ataques, sin cambiar los resultados ni su cantidad de goles. Verificado localmente: 76 unitarios, cinco XCUITests y Release correctos; velocidad real de posiciones en 27 semillas, cadencia de Canvas y video de Simulator. Evidencia y límites: `.project/match-running-fluidity-2026-09-07.md`.
- Motion natural solicitado por Mati con `ui-art-director`: trayectorias cúbicas conectadas, zancada por distancia, perfil corporal, apoyos/articulaciones, pelota al pie, vuelo con impulso inicial, sombras y profundidad. Render objetivo 60 Hz sobre el mismo reloj; tanda sin springs, pateador articulado y aterrizaje. Base `36cd5b6` (30 clubes) preservada en `codex/feat-natural-match-motion`. Verificado: 74 unit tests, cuatro XCUITests focales, reejecución final de unitarios/tanda y build Release. Coreografía y evidencia: `.project/match-natural-motion-2026-09-07.md`. No altera resultados, duración ni persistencia.
- Liga Argentina 2026 ampliada a los 30 clubes de Primera División publicados por LPF/AFA. En `SIMULAR TORNEO` usa una llave de 32 plazas, con dos pases libres distribuidos entre ambos lados; las ligas de hasta 16 equipos conservan su llave anterior. Se agregaron 14 clubes al catálogo argentino, manteniendo funcionamiento offline y camisetas estilizadas. Verificación: 67 tests unitarios, un XCUITest focal y build Release correctos. Detalle en `.project/liga-argentina-2026.md`.
- Verificación del incremento camisetas/pelota parada: 139 equipos jugables y 278 kits con selección explícita sin recolor sintético; tiros libres con barrera y penales dentro del partido; mismo kit en tanda final. 64 unit tests y cuatro XCUITests focales pasaron, builds Debug/Release correctos, sin publicar. Fuentes/gaps de camisetas en `.project/kit-audit-2026-09-07.md`; no implica autenticación de temporada de todas las ediciones.
- Iteración siguiente 2026-09-07: Mati aprobó la presentación anterior ("quedo muy bien") y pidió verificar colores/diseños reales de todos los equipos y simular tiros libres y penales. Se continúa dentro del modal y timeline aprobados, sin controles nuevos, física 3D ni cambios de resultado/duración. La fidelidad se verifica sobre las ediciones existentes; una actualización de temporada requiere definir la edición, porque el catálogo mezcla assets sin procedencia.
- Iteración 2026-09-07 solicitada por Mati e implementada: jugadores articulados, movimiento sin frenadas sincronizadas, pelota continua con sombra/altura, estadio y festejos coordinados. Se reutilizaron los gates del flujo aprobado (90–110 segundos, 22 jugadores, cámara fija, offline).
- Ritmo 2026-09-07: arranque de tres pases por equipo para llegar antes al primer remate, conservando resultados y duración total. Gol detrás de línea y camisetas alternativas con contraste. Verificación: 48 tests unitarios y dos XCUITests focales pasaron; detalle y límites en `.project/match-experience-2026-09-07.md`.
- La seccion torneos tendra dos modalidades: avance manual actual y nueva simulacion automatica por partido.
- La simulacion debe funcionar offline y estar optimizada para iPad 10 y 12/13 pulgadas en horizontal.
- Cada partido simulado durara entre 90 y 110 segundos con resultados plausibles y aleatorios.
- UX define un control segmentado Manual/Partidos y modal full-screen de partido con marcador, cancha, eventos y cierre final.
- Implementacion completada: modo Manual/Partidos, modal de partido animado, resultados plausibles, penales y avance automatico del ganador.
- Ajuste de realismo: la simulacion ahora usa pases entre jugadores, remates visibles al arco, pelota entrando al arco y camisetas con colores mas distinguibles.
- Realismo narrativo v2 (2026-08-22): cada partido usa una unica timeline deterministica de saque, conduccion, pases, presion, duelos, intercepciones, quites, remates y reposiciones; la pelota y las posiciones son continuas entre eventos.
- La cancha usa 11 jugadores por equipo en formación 4-3-3, con marcadores compactos numerados; roles visuales de poseedor/receptor/defensor, reacción del arquero y separación corregida por aspecto durante toda la trayectoria.
- Los remates distinguen gol, atajada, afuera y bloqueo; solo los goles de la timeline modifican el marcador y coinciden con el resultado final.
- Resultado y timeline se conservan juntos en un unico `MatchSimulation` para evitar desincronizacion ante reconstrucciones SwiftUI.
- Los reinicios nacen desde posiciones futbolisticas validas, `Reduce Motion` usa estados discretos y VoiceOver recibe un unico relato de minuto, marcador y jugada.
- Ajuste de ritmo (2026-08-24): el partido dura 90-110 segundos, `Reduce Motion` usa 100 segundos y las tandas duran 70 segundos para que cada jugada se lea con mayor claridad.
- Ajuste de cancha (2026-08-24): la simulación muestra 22 jugadores y hace circular el balón por toda la línea de campo; los marcadores se redujeron para sostener lectura realista en iPad.
- Realismo táctico v3 (2026-08-24): las jugadas progresan por líneas (defensa, mediocampo, extremos y 9), la presión y los quites comienzan cerca de la pelota, los jugadores no se rearman de golpe entre beats y los desbordes terminan en centros curvos hacia el delantero. Los marcadores ahora son mini-camisetas con dorsales de mayor tamaño y el solver preserva separación visual durante toda la transición.
- Verificación de realismo táctico v3 (2026-08-24): `MatchSimulationFactoryTests` pasa 15/15 en iPad (A16), incluyendo continuidad de timeline, pases por líneas, presiones locales, centros al 9, tiros afuera y separación de 22 jugadores durante la interpolación.
- Nueva seccion en Mundial 2026: Fixture Mundial con zonas, carga manual de resultados, tablas, mejores terceros y llaves desde 16avos hasta final.
- Build de simulador y suite unitaria pasan: 36 tests, 0 fallos, en iPad (A16) iOS 26.4 el 2026-08-22.
- La simulacion de partidos ahora pondera equipos por calidad/ranking local offline: favoritos tienen mas chances de ganar, pero siguen existiendo empates, penales y sorpresas.
- En llaves, los empates definidos por penales ahora muestran una tanda visual de 5 penales por equipo, alternados, con pateador, pelota viajando al arco, arquero, gol/atajada y tribuna de fondo.
- La vista de llaves del Mundial ahora usa un bracket horizontal simetrico con 16avos/octavos/cuartos/semifinales convergiendo en la final central, copa generada como asset local y celebracion de campeon con confeti y fuegos artificiales.
- El sorteo aleatorio del Mundial permite editar equipos antes de mezclar zonas; Argentina, Brasil, Espana, Francia e Inglaterra quedan fijos y los demas pueden entrar/salir desde una grilla con banderas y nombres en mayusculas.
- Correccion 2026-07-17: los controles `EQUIPOS` y `ALEATORIO` se muestran dentro de `SIMULAR TORNEO > MUNDIAL 2026`, que es el flujo real de juego. Mantienen las simulaciones de partidos y el bracket existente.
- `SIMULAR TORNEO` abre por defecto en `MUNDIAL 2026` y muestra opciones explicitas `ORIGINAL`, `ALEATORIO`, `EQUIPOS` y `SIMULAR TODO` para que el flujo no dependa de descubrir el selector.
- Diagnostico build 13: se archivo desde el checkout `task/project-harness-runner-toggle`, cuyo `TournamentSimulatorView` filtraba `wc26`; por eso TestFlight no mostraba el Mundial aunque la correccion ya estaba en `main`.
- Los releases ahora deben usar `scripts/archive-testflight.sh`, que exige `main` limpio y sincronizado y valida los marcadores funcionales del Mundial antes de archivar.

## Distribución de Libre · 25 de diciembre de 2026

- Mati autorizó integrar y subir Libre. Se avanzó main a `1308153` y se verificó su coincidencia con GitHub. El script de publicación archivó la versión 1.0.0 (21) desde ese commit, con árbol limpio. Xcode confirmó la carga a las 21:08 y TestFlight notificó a las 21:11, hora argentina, que está disponible para probar en el iPad. Ver [TestFlight](../TESTFLIGHT.md).

## Handoffs pendientes
- QA en iPad físico (fluidez/GPU, temperatura y percepción con Mati/Basti) queda pendiente durante la beta. El smoke manual de Reduce Motion no se ejecutó en esta subida; las pruebas automatizadas de Reduce Motion siguen registradas, pero no sustituyen esa revisión perceptual.
- Gaps de alcance preservados: camisetas de temporadas sin referencia y formato oficial de dos zonas del Apertura/Clausura. La Liga Argentina incluye 30 clubes en eliminación directa; no se modificaron esas decisiones para el merge.
- La prueba automática de copa ya cubre el flujo de jugar, cerrar y avanzar. Falta la comprobación física con Reducir movimiento.

### Historial de distribución

- Build 2 subido a App Store Connect/TestFlight el 2026-06-20.
- Build 3 archivado localmente el 2026-06-20 en `build/TestFlight/CamisetasBasti-build3.xcarchive`.
- Build 11 subido a App Store Connect/TestFlight el 2026-07-16 desde commit `852ee85`; App Store Connect lo muestra `Finalizado` y `Lista para enviar`.
- Build 16 cargada a App Store Connect el 2026-09-07 desde `9d780a3`; al cierre de la carga figura procesándose. Reemplaza el bloqueo histórico de firma/documentación de builds 12–15, pero no confirma disponibilidad en TestFlight.

- Build 21 disponible en TestFlight el 25 de diciembre de 2026 desde `1308153`. Sin cambios de grupos de prueba ni envío a revisión pública.

## Aprender jugando · rama basti/juego-23 desde 513bda1
Mati pidió implementar y probar quite, faltas, tiros de un toque, sonido y offside en el partido existente. Se conservan los flujos aprobados de Primer gol con la ampliación solicitada y la delegación de decisiones de producto. Alcance en PRD 4.12, jerarquía en UX, contrato efímero en backend-spec. Sin autorización de distribución. Handoff a SwiftUI, seguridad y QA.

Implementación local y revisión de seguridad completadas en la rama. QA de simulador y comparación en [juego-23](juego-23.md) y [checklist](qa-checklist.md). Handoff a Mati para revisar la candidata antes de decidir integración, archivo y distribución. Probar en iPad físico que Basti descubre el escudo, identifica la bandera, puede patear sin ayuda y disfruta el volumen del festejo.

## Tarjetas · candidata 24
La 23 se distribuyó desde 00d0a9a con autorización de Mati y confirmación de TestFlight del 31/12/2026 a las 13:03 de Argentina. GitHub main sigue en 513bda1. Pedido de Mati para el partido existente en PRD 4.13. Se reutilizan las aprobaciones de Primer gol, la delegación de decisiones y las instrucciones de incorporar tarjetas sin controles. Rama basti/tarjetas-24. Sin autorización de integrar o subir esta versión. Handoff de UX y contrato local a implementación, revisión y QA.

Implementación y revisión de seguridad completas. [QA y evidencia](qa-checklist.md#tarjetas--candidata-24) con 50 pruebas y compilación Release sin firma. Queda para Mati decidir la subida y probar con Basti si reconoce cuándo el jugador debe salir.

## Cambios · 25
24 distribuida en TestFlight desde 0ca47fd el 31/12. GitHub en 513bda1, ancestro directo de la serie. Rama basti/cambios-25. Pedido y delegación de decisiones de Mati para PRD 4.14 sobre el partido aprobado. Pasar de UX y contrato a implementación, seguridad y QA antes de integrar y distribuir.

Implementación y seguridad completas. [QA](cambios-25.md) aprobada en simulador. Autorizada la integración de la serie y carga 25 a TestFlight por Mati. App Store pendiente de acreditar derechos y sesión de distribución.
