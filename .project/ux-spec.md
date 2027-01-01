# UX Spec — Torneo simulado

## Primer gol

Mati quiere que Basti pueda jugar sin leer y marcar durante el primer minuto. Aprobado por Mati después de ver el esquema. Estos flujos reemplazan los controles de V3 para los partidos jugados. Los demás recorridos siguen igual.

### Plan de jerarquía

1. Previa de partido rápido o cruce de torneo. Primero camisetas, después JUGAR como acción principal y por último dificultad y SIMULAR.
2. En cancha se ve primero el jugador marcado con la pelota, luego el botón del remate y después la dirección hacia el arco. El marcador y el radar son referencias secundarias.
3. Reusar Stadium.headline para títulos y resultado, Stadium.type para acciones y detalles. Tres niveles. En Fácil los dibujos explican cada acción.
4. Reusar StadiumBackdrop, StadiumBack, StadiumButton, ShirtView, FootballBadge, palanca y radar. Agregar selector de dos camisetas, marca de dirección y dos dibujos de acción porque deben entenderse sin leer.
5. Escala local de espacios de 8, 16, 24 y 32 pt. Separar icono y nombre por 8, acciones por al menos 16 y grupos por 24 o 32. Mantener centros y áreas táctiles en iPad horizontal y ventana compacta.
6. FÁCIL usa Stadium.lime para el remate, Stadium.ice para pase y Stadium.ink para siluetas. Mantener marcas de selección y formas aun en escala de grises.
7. Verificar saque, pase, pelota dividida, robo, festejo, pausa, penales, empate y final. Sin carga ni conexión. Respetar Reducir movimiento y sonido.

### 1. Elegir y jugar

~~~
┌──────────────────────────────────────────────────────────────────────────────┐
│ [←]                         ELEGÍ TU EQUIPO                                  │
│                                                                              │
│       [✓ CAMISETA A →]        [ A ⇄ B ]         [← CAMISETA B ]              │
│           ARGENTINA             AMBOS                FRANCIA                 │
│           [CAMBIAR]                                 [CAMBIAR]                │
│                                                                              │
│                         [★ FÁCIL ✓] [🎮 NORMAL]                              │
│                         [▶ JUGAR  ] [ SIMULAR ]                              │
└──────────────────────────────────────────────────────────────────────────────┘
~~~

PARTIDO RÁPIDO → previa → JUGAR. FÁCIL y una camiseta ya elegidos. La elección inicial respeta el favorito del torneo. Tocar las dos camisetas juntas activa AMBOS y marca los dos lados. Tocar una sola vuelve a equipo fijo. CAMBIAR elige rival o club en amistosos. TORNEOS → cruce → misma previa sin CAMBIAR. SIMULAR mantiene el recorrido anterior.

### 2. Conducir y rematar

![Esquema de controles de Fácil con Francia atacando a la izquierda](primer-gol.svg)

El esquema aísla la posición de los controles. En el juego se conservan los futbolistas animados y la perspectiva de V3. [Revisión en simulador](primer-gol-revision.md).

~~~
┌──────────────────────────────────────────────────────────────────────────────┐
│ [▼ A   0 – 0   B]  03′                                                 [Ⅱ]  │
│                                                                              │
│                       ▼ →                                                    │
│   ├┐                 (A) •                                            ┌┤    │
│   ├┘                              A                  B                └┤    │
│                                                                   ╭─────╮    │
│       ( ◎ )                                          ╭─────╮      │ ⚽➜▥ │    │
│                               · RADAR ·              │ ●➜● │      ╰─────╯    │
│                                                      ╰─────╯                 │
└──────────────────────────────────────────────────────────────────────────────┘
~~~

Los símbolos representan dibujos. En Fácil el pulgar izquierdo mueve y regula el paso. A la derecha, dos jugadores unidos por una flecha para pase y una pelota entrando en la red para tiro. Áreas de al menos 96 y 120 pt respectivamente. Tocar dispara al apoyar el dedo, incluso sin mover la palanca. El tiro busca un hueco y ajusta fuerza a distancia. En un lateral ambos botones reponen hacia un compañero. La cámara conserva izquierda y derecha. Marca, aro y flecha distinguen jugador y arco rival. El mismo lado lleva marca en el tanteador.

Con equipo fijo sin pelota, las posiciones pasan a cambio de jugador (flechas) y quite (escudo), con apoyo defensivo automático en Fácil. En Normal se conserva la puntería y la carga manual. Se agrega una tercera acción para pase al hueco o centro y presión en defensa. El recorrido exterior de la palanca controla el pique para evitar un cuarto botón.

### 3. Seguir la pelota

~~~
  A con pelota       Pase o rebote        Recupera B          Recupera A
  ▼ A   0–0   B      ▼ A   0–0   B        A   0–0   B ▼       ▼ A   0–0   B
     (A)• →            (A)  · •             ← •(B)                (A)• →
  PASE   TIRO        PASE   TIRO          PASE   TIRO         PASE   TIRO
~~~

En AMBOS el mando sigue al nuevo dueño al controlar la pelota o recibir un saque. Un roce, un vuelo o un rebote conservan el lado. No se dispara una acción vieja al recuperar. La palanca sigue al dedo mientras dure la jugada, sin invertir los ejes. Al cortar el juego se limpia el gesto. En equipo fijo nunca se pasa al rival.

### 4. Pausa, gol y cierre

~~~
  [Ⅱ] O FONDO             GOL                       FINAL
  [▶ SEGUIR]              ESCUDO A  1 – 0           A  1 – 1  B   EMPATE
  [♫] [SALIR]             ↓ SAQUE B                 [↻] [←]   O   [✓]
                          ← •(B)                    COPA → [↖] [↑] [↗]
~~~

Pausa o segundo plano limpia las entradas. Reanudar requiere un toque nuevo. Gol congela las acciones, muestra escudo, marcador y festejo breve, y entrega el saque a quien lo recibió. Empate válido salvo en eliminatoria. En penales AMBOS patea para cada lado con arquero automático. Con equipo fijo se ataja y se patea. Revancha conserva la configuración. En torneo se guarda una sola vez al confirmar.

Iconos con nombre accesible, pausa y selectores de 56 pt o más. Feedback de contacto inmediato y transiciones de 100–300 ms, con cambio estático si se reduce el movimiento. Las acciones se ocultan en pausa y festejo. No hay campos, estados de red ni esperas de carga. Si se interrumpe la app se conserva la pausa durante la sesión. Datos necesarios para el siguiente rol tras aprobación de UX: dificultad, selección, dueño efectivo, lado de saque, jugador activo, sentido de ataque y estado del gesto. Sin cambios en el álbum.

## V3 · Libre · 25 de diciembre de 2026

**Tesis visual.** La camiseta que elegís en el vestuario pasa a la cancha. El mismo escudo identifica tu lado en el marcador y el festejo. El césped y la pelota ocupan el centro. Los pulgares tienen las esquinas inferiores. La referencia es una transmisión deportiva con identidad propia de Basti.

### 1. Llegar a jugar

~~~
┌─ INICIO ──────────────────────────┐  ┌─ TORNEOS ───────────────────────────────┐
│ CAMISETAS BASTI                   │  │ ← MUNDIAL 2026       [PARTIDOS] [MANUAL]│
│                                   │  │ [GRUPOS] [LLAVES]     [SIMULAR TODO]    │
│ [PARTIDO RÁPIDO]   camiseta       │  │                                         │
│ [TORNEOS]          y pelota       │  │ GRUPO A    MEX  VS  RSA   [▶]           │
│                                   │  │            KOR  1–0  CZE               │
│ [PINTAR]   [ÁLBUM]    [JUEGOS]    │  │ CLUBES     [COPA]  [LIGA]              │
└───────────────────────────────────┘  └─────────────────────────────────────────┘

┌─ PREVIA ──────────────────────────────────────────────────────────────────────┐
│ [←]                         ELEGÍ TU EQUIPO                                   │
│                                                                               │
│         CAMISETA LOCAL           VS           CAMISETA VISITANTE              │
│       [✓ ARGENTINA →]                            [← FRANCIA]                  │
│        [CAMBIAR]                                  [CAMBIAR]                   │
│                          [▶ JUGAR]   [SIMULAR]                                │
└───────────────────────────────────────────────────────────────────────────────┘
~~~

- **Amistoso.** Inicio → PARTIDO RÁPIDO → previa. Tocá CAMBIAR en cualquiera de los lados para elegir una selección o club por país y escudo. El rival ya seleccionado queda inhabilitado. Tocá una camiseta para elegir tu lado. JUGAR arranca el partido, SIMULAR conserva la transmisión. Volver o terminar deja todos los torneos intactos.
- **Torneos.** Inicio → TORNEOS → PARTIDOS → cruce disponible → misma previa, con equipos fijos. Se puede jugar con el visitante. En liga se preselecciona el favorito si participa. La flecha marca el arco rival. Al volver se conserva la competencia. MANUAL elige resultados y la acción masiva completa los pendientes. Se mantienen el sorteo, la edición del Mundial, las llaves y las fechas de liga.
- **Colección.** PINTAR → país → equipo → local o visitante → lienzo → ficha. ÁLBUM conserva progreso y filtros. JUEGOS conserva los accesos actuales. El inicio y los menús usan un fondo de estadio, tipografía deportiva y acentos de camiseta. Las vistas de colección comparten cabecera e iconos y preservan una superficie tranquila para el dibujo.

### 2. Jugar con ambos pulgares

**Revisión tras consultar la [galería oficial de iPad](https://apps.apple.com/ar/app/ea-sports-fc-futbol-mobile-27/id1094930513?platform=ipad).** Usar cuatro acciones en arco, con PIQUE más grande abajo a la derecha, PASE a su izquierda, HUECO sobre el pase y TIRO más arriba a la derecha. Radar pequeño en el centro inferior para ubicar a los compañeros fuera de cámara. Los esquemas de posición siguientes prevalecen sobre la primera distribución en rombo.

![Distribución de ataque](libre-ataque.svg)

![Distribución de defensa](libre-defensa.svg)

~~~
┌───────────────────────────────────────────────────────────────────────────────┐
│ [ARG  1  0  FRA  32′]       ARCO RIVAL →                         [Ⅱ]       │
│                                                                               │
│                                   ▾                                           │
│                  ○                10 •                   ○                    │
│                              ○                ○                               │
│                                                                     (TIRO)    │
│        ╭───────╮                                           (HUECO)             │
│        │   ● ↗ │                ┌───┬───┐                                     │
│        ╰───────╯                └───┴───┘                (PASE)     (PIQUE)   │
└───────────────────────────────────────────────────────────────────────────────┘

        CON PELOTA                    SIN PELOTA                   PENALES
                  TIRO                         QUITE
       HUECO                       PRESIÓN                ┌────────┬─────┬──────┐
     PASE        PIQUE          CAMBIAR        PIQUE      │   ↖    │  ↑  │  ↗   │
                                                          └────────┴─────┴──────┘
~~~

- **Izquierda.** Palanca de 360° con base visible que toma el pulgar al tocar su zona. Poco recorrido para conducción corta, más recorrido para correr. Al soltar vuelve al centro. El jugador activo lleva un indicador sobre la cabeza y un aro a los pies. El balón tiene sombra y contraste propios.
- **Derecha.** Cuatro botones grandes con icono, nombre corto y confirmación exterior al dedo. PIQUE se mantiene apretado. PASE va al pie en la dirección indicada, HUECO adelanta la pelota y mantenerlo permite un centro. TIRO al toque o cargado al soltar, con potencia visible. Se apunta con la dirección vertical hacia uno u otro palo. La posición, el ángulo y los rivales afectan el desenlace. Sin palanca se conserva el rumbo del futbolista. En el saque del medio, tocar PASE sin indicar rumbo juega corto al compañero de al lado. Si orientás la palanca, manda tu dirección. Un tiro de primera se cancela si el pase lo recibe otro jugador.
- **Defender.** CAMBIAR elige otro defensor cercano y también se puede tocar un compañero en la cancha para seleccionarlo. PRESIÓN mantenida acerca al defensor al rival. QUITE intenta recuperar si está a distancia. Se puede dejar pasar al atacante para cerrar una línea. PIQUE mantiene su posición. Si el jugador elegido queda fuera de cámara, su número y una flecha indican dónde encontrarlo. Al cambiar la posesión se cancela la carga anterior. El dedo que estaba presionando no puede disparar una nueva acción hasta soltar.
- **Pelota libre.** El receptor puede moverse antes de que llegue el pase. Una intercepción cambia el control al nuevo dueño. Un rebote se disputa en la cancha. En laterales, córners y saque de arco se muestra quién repone y se orienta la salida. En penales se toca izquierda, centro o derecha según indique PATEÁ o ATAJÁ.
- **Cámara.** Vista lateral elevada que sigue la acción y deja ver hacia dónde avanzar. Cancha a pantalla completa. El marcador agrupa minuto, escudos y goles arriba. La franja de relato de la simulación se libera durante el juego. Las manos no deben ocultar al poseedor al llegar a la línea. Gol al cruzar el arco, breve festejo y nuevo saque.

### 3. Interrumpir, terminar y volver

~~~
┌─ PAUSA ────────────────────────────┐   ┌─ FINAL ────────────────────────────────┐
│ [SEGUIR]     [SONIDO]              │   │           ARG  2 – 2  FRA              │
│ [SALIR] → [VOLVER] [SALIR SIN     │   │            PENALES 4 – 3               │
│                    GUARDAR]        │   │      [VOLVER AL TORNEO]                │
└────────────────────────────────────┘   └────────────────────────────────────────┘
~~~

- La pausa incluye un recordatorio de los controles con y sin pelota. Pausa o segundo plano detienen reloj, pelota, gestos y sonido. SEGUIR requiere nuevos toques. Si se abandona el cruce queda pendiente. Al volver desde el final se aplica una sola vez el resultado. Grupos, liga y amistoso admiten empate. En eliminación directa, tanda con cinco por lado, cierre anticipado o muerte súbita por pares. Si se gana la final del torneo se conserva el festejo de campeón.
- En el Mundial, las semifinales alimentan dos cruces independientes. Los ganadores juegan el título (M104) y los perdedores el tercer puesto (M103). Ambos admiten JUGAR, SIMULAR o elección manual. SIMULAR TODO conserva los partidos cerrados. El contador indica la cantidad de partidos completos de los 104.
- En amistosos se ofrece revancha y salida a la previa. La simulación automática sigue teniendo pausa, cambios, sonido y repetición.
- Sin red ni espera de descarga. Si faltan rivales el cruce no se abre. Si una imagen falla, se muestra su escudo dibujado. Los partidos cerrados muestran resultado. Los disponibles se reconocen por su acción de juego.
- **Adaptación.** En iPad de 10 a 13 pulgadas horizontal el campo usa el tamaño disponible. Controles de 56 pt o más sin superposición, preferentemente 72–96 pt en acciones. En espacios menores se reducen márgenes y textos secundarios antes que los controles. Indicadores distinguibles por forma, VoiceOver para acciones y resultado. Con Reducir movimiento se mantiene la respuesta directa, se evitan acercamientos y festejos con destellos. Pulsación inmediata y liberación breve, sin demorar órdenes por la animación.

**Handoff.** Luego de la aprobación de Mati, el diseño de datos debe distinguir el partido en vivo del simulado, conservar los registros de cada competencia y evitar que una salida incompleta avance la llave.

## Iteración de juego colectivo — 2026-09-07

Mati validó la fluidez de la carrera pero rechazó la simulación por repetitiva y aburrida. Dentro del mismo modal aprobado: combinar paredes (pasar y seguir corriendo), pases al espacio, cambios de frente, desbordes y centros, conducciones y contraataques tras recuperar. Quien pierde la pelota presiona o retrocede; quien la gana tiene salida y compañeros que se ofrecen. Los defensores marcan, cubren al compañero que sale y cierran líneas de pase. Los ataques también pueden perderse antes de llegar al remate. Los apoyos tienen funciones y recorridos diferentes, sin desplazar todo el equipo en bloque. La jugada se debe entender mirando cancha/pelota, con el relato como complemento. Se conservan cámara fija, kits, fluidez, duración de 110 s, Reduce Motion y el resultado/avance aprobados.

## Iteración motion natural — 2026-09-07

Pedido explícito de Mati con `ui-art-director`, dentro del modal y gates existentes. Tesis: **perfil, apoyo, contacto y continuación de la carrera**. Trayectorias cúbicas conectadas, orientación corporal gradual, zancada por distancia, piernas/brazos articulados, toques cortos y recepción desde el pie. El arquero conserva la caída y se recupera sin saltar de pose al cambiar la jugada. Jugadores más compactos, sombra anclada y profundidad por posición.

El render de cancha y tanda usa `TimelineView` con intervalo objetivo de 1/60 s; esto reemplaza el refresco visual de 30 Hz indicado en el addendum v2. El reloj lógico sigue a 30 Hz y la presentación interpola como máximo hasta el siguiente tick, sin springs sobre posiciones. Fondo, final y Reduce Motion pausan el render continuo; se conserva el relato accesible único y el impacto `0.78`.

Tanda final: carrera y apoyo continuos, golpe sin rebote, pelota que se achica con la distancia, figura del pateador con shorts/rodillas/botines y aterrizaje del arquero. Sin controles nuevos. Coreografía, evidencia y límites: `match-natural-motion-2026-09-07.md`.

## Incremento Liga Argentina 2026

- Al elegir `ARGENTINA`, la llave suma una columna exterior `RONDA DE 32` en cada lado.
- Los 30 clubes se distribuyen entre 32 plazas y dos plazas se muestran como `LIBRE`.
- La llave admite desplazamiento horizontal para preservar escudos y blancos táctiles legibles en iPad.
- `MUNDIAL 2026` y las ligas de hasta 16 equipos conservan su presentación actual.

## Iteración solicitada: camisetas y pelota parada (2026-09-07)

Mati validó la presentación del partido y pidió fidelidad de camisetas, tiros libres y penales. Extensión de los microeventos existentes, sin pantalla ni interacción nueva:
- Camisetas del partido: conservar el kit titular o suplente real del catálogo; no inventar colores para contraste. Patrones diferentes conservan su geometría, incluida la cuadrícula de Croacia. Contornos e indicadores distinguen lados si los kits auténticos se parecen.
- Tiro libre: falta → pelota quieta y barrera → carrera/remate por arriba o alrededor de la barrera → gol, atajada, afuera o bloqueo → reposición.
- Penal durante el partido: falta → pelota en el punto penal, rivales fuera del área y detrás de la pelota → carrera y disparo → gol, atajada o afuera → reposición. No confundir con la tanda final existente.
- Mantener 22 jugadores, cámara fija, 90–110 segundos y accesibilidad. Reducir movimiento conserva preparación y desenlace, sin salto ni vuelo continuo.
- El marcador cambia una sola vez al impacto del gol, nunca al cobrar la falta. La tanda final mantiene su marcador independiente y usa las mismas camisetas que el partido.

## Objetivo de experiencia
La seccion torneo debe tener dos maneras claras de jugar:

1. **Manual:** Basti toca el escudo/equipo que quiere hacer avanzar.
2. **Simulado:** Basti toca un partido, mira como se juega, ve goles y resultado, y el ganador avanza solo.

La experiencia tiene que sentirse como "jugar un torneo", no como completar una tabla. La clave es que cada avance tenga causa visible: se jugo un partido, hubo resultado, y por eso el equipo paso de fase.

## Estructura de pantalla

### Header
- Titulo: `SIMULAR TORNEO`.
- Subtitulo dinamico segun modo:
  - Manual: `TOCA UN ESCUDO PARA HACERLO AVANZAR`.
  - Simulado: `TOCA UN PARTIDO PARA JUGARLO`.
- Mantener boton volver.

### Controles superiores
- Selector de liga/pais actual.
- Boton `ARMAR LLAVES`.
- Nuevo control segmentado:
  - `Manual`
  - `Partidos`

El modo elegido debe quedar muy claro visualmente. No alcanza con cambiar texto chico: el control segmentado tiene que mostrar estado activo con color/acento.

## Modo Manual
Mantiene el comportamiento actual:
- El usuario toca un equipo dentro de un partido.
- Ese equipo avanza a la siguiente fase.
- Si cambia una fase anterior, se limpian las fases dependientes.

Microcopy recomendado:
- `TOCA UN ESCUDO PARA HACERLO AVANZAR`.

## Modo Partidos

### Regla principal
En modo simulado no se elige un ganador tocando un escudo. Se toca el **partido completo**.

Un partido es jugable si:
- tiene dos equipos cargados;
- todavia no tiene ganador;
- pertenece a la fase activa o a una fase disponible por la progresion de la llave.

### Estados visuales de un partido
- **Pendiente:** dos equipos cargados, sin resultado. Debe verse como accionable.
- **No disponible:** falta algun equipo. Debe verse apagado y no accionable.
- **Jugado:** tiene resultado final y ganador. Debe mostrar marcador chico y resaltar ganador.
- **Siguiente recomendado:** primer partido pendiente disponible. Debe tener un brillo/borde suave para guiar a Basti.

### Comportamiento al tocar un partido
1. Si el partido esta disponible, se abre modal de partido.
2. La llave queda por detras oscurecida.
3. El modal toma foco completo.
4. El partido se juega automaticamente.
5. Al terminar, aparece resultado final y boton `CERRAR`.
6. Al cerrar, se carga el resultado en la llave y el ganador avanza.
7. Si el ganador completa una nueva fase, el proximo partido disponible queda sugerido visualmente.

## Modal de partido

### Layout iPad horizontal
El modal debe ocupar casi toda la pantalla, pero no parecer una alerta chica.

Estructura:
- Top bar de marcador.
- Cancha central vista desde arriba.
- Banda inferior de estado/eventos.

### Top bar de marcador
Debe mostrar:
- escudo local;
- nombre corto local;
- goles local;
- tiempo animado;
- goles visitante;
- nombre corto visitante;
- escudo visitante.

Formato sugerido:
`[escudo] RIVER 1  —  0 RACING [escudo]`

El tiempo puede ser ficticio:
- inicia en `0'`;
- avanza hasta `90'` durante los 90-110 segundos reales;
- si hay goles, el marcador cambia en el momento del evento.

### Cancha
Vista superior, simple y legible:
- pasto verde con lineas blancas;
- area grande, circulo central, arcos;
- jugadores como mini-camisetas compactas;
- pelota visible con contraste;
- equipos diferenciados por color.

No buscar realismo 3D. El objetivo es comprension inmediata.

### Jugadores
- 11 jugadores por equipo en mini-camisetas compactas, con dorsal grande y contrastado; sólo poseedor, receptor y jugador que presiona reciben un énfasis de silueta.
- Local usa color primario de camiseta/equipo.
- Visitante usa color contrastante.
- Si los colores se parecen, usar borde blanco/oscuro o short secundario para distinguir.

### Pelota
- Debe ser el elemento mas facil de seguir despues del marcador.
- Se mueve entre zonas de la cancha.
- En ataque, se acerca al arco.
- En gol, entra al arco y dispara feedback visual.

### Eventos
Estados de evento:
- `ARRANCA EL PARTIDO`
- `ATACA RIVER`
- `REMATE`
- `GOL DE RIVER`
- `ATAJA EL ARQUERO`
- `FINAL DEL PARTIDO`

La banda inferior muestra el evento actual, no una lista larga.

## Motion

Momentos donde la animacion importa:

1. **Apertura del partido**
   - Modal entra con scale/fade suave.
   - Marcador aparece primero, cancha despues.
   - Duracion: 300-450 ms.

2. **Juego en vivo**
   - Pelota se mueve con trayectorias simples.
   - Jugadores se desplazan en pequenos patrones.
   - La camara no se mueve; la cancha queda estable.
   - Evitar animaciones caoticas: Basti tiene que entender donde esta la pelota.

3. **Gol**
   - Marcador hace pulse.
   - Equipo que convierte tiene halo/acento.
   - Texto grande breve: `GOOOL`.
   - Puede haber vibracion/haptic si esta disponible y no molesta.

4. **Final**
   - Se frena la pelota.
   - Resultado final aparece grande.
   - Ganador queda resaltado.
   - Boton `CERRAR` aparece solo al terminar.

5. **Avance en llave**
   - Al cerrar modal, ganador debe "aparecer" en la siguiente fase con una transicion clara.
   - No debe sentirse instantaneo o invisible.

## Resultados

Los resultados deben sentirse futboleros, no completamente random.

Distribucion UX esperada:
- Frecuentes: 0-0, 1-0, 1-1, 2-1, 2-0.
- Menos frecuentes: 3-1, 3-2.
- Raros: 4-0, 4-1, 5-2.

Si hay empate en fase eliminatoria:
- Mostrar como partido empatado hasta el final.
- Resolver con evento simple: `PENALES`.
- El marcador final puede quedar empatado, pero el ganador se define por penales.
- En la llave, avanzar el ganador y mostrar indicador corto: `PEN`.

## Copy

Pantalla:
- Modo Manual: `TOCA UN ESCUDO PARA HACERLO AVANZAR`.
- Modo Partidos: `TOCA UN PARTIDO PARA JUGARLO`.
- Partido no disponible: `FALTA RIVAL`.
- Partido jugado: `FINALIZADO`.

Modal:
- Inicio: `ARRANCA EL PARTIDO`
- Gol: `GOOOL`
- Penales: `SE DEFINE POR PENALES`
- Final: `FINAL DEL PARTIDO`
- Boton final: `CERRAR`

## Responsive

### iPad 12/13 pulgadas horizontal
- Bracket completo visible sin scroll horizontal.
- Modal amplio, cancha protagonista.
- Marcador con nombres cortos y escudos grandes.

### iPad 10 pulgadas horizontal
- Reducir tamanos de crest/nombres antes que comprimir la cancha.
- Mantener cancha legible.
- Si hace falta, abreviar nombres a `short`.
- Modal debe evitar margenes grandes.

## Accesibilidad y reduced motion
- Si `Reduce Motion` esta activo, el partido puede usar menos movimiento continuo y mas estados discretos:
  - posesicion;
  - ataque;
  - remate;
  - gol/final.
- El resultado no debe depender solo del color: usar marcador, texto y resaltado.
- Los botones deben tener area tactil amplia para chico en iPad.

## Tradeoffs
- Se prioriza claridad y diversion por encima de simulacion futbolistica real.
- No se implementa fisica compleja; se simulan momentos narrativos.
- No se agrega sonido obligatorio en MVP para evitar sumar dependencia y QA extra.
- No se oculta el modo manual: queda como alternativa rapida para seguir jugando como hoy.

## Handoff a implementacion
La implementacion deberia crear:
- Estado de modo de torneo: `manual` / `simulated`.
- Modelo de resultado por partido.
- Modelo de simulacion con eventos temporales.
- Modal full-screen de partido.
- Vista de cancha animada offline.
- Actualizacion de bracket al cerrar un partido finalizado.
- Estados visuales por partido: pendiente, no disponible, jugado, recomendado.

## Criterios de aceptacion UX
- Basti puede distinguir modo manual vs modo partidos sin ayuda.
- En modo partidos, tocar un partido abre una simulacion y no selecciona ganador directo.
- Durante el partido se entiende quien juega, cuanto van y cuando hay gol.
- Al terminar, se entiende quien gano.
- Al cerrar, el ganador aparece en la siguiente fase.
- Se puede completar un torneo completo hasta campeon simulado.
- En iPad 10 y 12/13 horizontal no hay elementos cortados, superpuestos ni botones chicos.

## Addendum UX — Realismo narrativo v2 (2026-08-22)

### Principio de interacción

La simulación usa una timeline de microjugadas conectadas. Cada evento empieza exactamente donde terminó el anterior:

`POSESIÓN → PASE / CONDUCCIÓN → PRESIÓN → DUELO / INTERCEPCIÓN → REMATE → REPOSICIÓN`

En ataques por afuera, la secuencia puede ser `DEFENSA → MEDIOCAMPO → EXTREMO → DESBORDE → CENTRO → LLEGADA DEL 9`. El bloque acompaña de forma gradual: no se reposiciona completo de un evento al siguiente.

No se busca física profesional. El realismo surge de que cada cambio tiene causa, continuidad y una consecuencia visible.

### Estados aprobados

- `kickoff`: saque inicial con pateador sobre la pelota.
- `carry`: conducción corta con la pelota controlada.
- `pass`: la pelota sale del pasador, queda libre durante el viaje y llega al receptor.
- `cross`: el extremo desborda y envía un centro curvo al delantero que llega al área.
- `pressure`: un defensor sale al cruce y el resto conserva la forma.
- `duel`: atacante y defensor disputan próximos; el resultado es legible.
- `interception`: el defensor corta la trayectoria antes del receptor.
- `tackle`: el defensor alcanza al portador y sale con la pelota.
- `shot`: resultado diferenciado en gol, atajada, afuera o bloqueo.
- `restart`: saque del medio, salida del arquero, saque de arco o despeje.
- `finalWhistle`: pelota detenida y resultado final.

### Claridad visual

- 11 jugadores por equipo en una formación 4-3-3 compacta, representados como camisetas con números 1-11 de lectura inmediata, sin saturar el iPad 10.
- Aro blanco sólido para quien controla la pelota.
- Aro amarillo punteado para el próximo receptor.
- Aro naranja para el defensor que presiona.
- Trail sólo durante pases largos, centros y remates.
- La pelota permanece por encima de los jugadores y nunca cambia de dueño durante el vuelo.
- El feedback `AFUERA` se mantiene dentro del área visible aunque la pelota termine junto al borde.
- La formación mantiene una separación mínima corregida por la relación 1.72:1 de la cancha, también durante la interpolación y no sólo al final de cada jugada.

### Ritmo y motion

- Partido completo: 90–110 segundos.
- Pases y conducciones: aproximadamente 0,55–1,10 segundos relativos.
- Presiones, duelos e intercepciones: aproximadamente 0,45–0,85 segundos relativos.
- Remate y resolución: aproximadamente 0,90–1,35 segundos relativos.
- Cámara fija y refresco visual a 30 Hz con interpolación continua; no usar springs sobre posiciones actualizadas por timer.
- Al terminar, el timer deja de invalidar la pantalla detrás del panel final.

### Accesibilidad

- Con `Reduce Motion`, la duración no se comprime: se muestran los mismos eventos con posiciones discretas, pelota sin giro y transiciones de etapa sin spring.
- La cancha y los 22 marcadores de jugador son decorativos para VoiceOver.
- La banda inferior expone un único anuncio con minuto, marcador y jugada actual.

### Criterios de aceptación v2

- Ambos equipos completan pases y recuperan la pelota durante cada simulación.
- Cada partido contiene al menos un remate no convertido; la batería determinística cubre afuera, atajada y bloqueo.
- El marcador visible coincide exactamente con los goles de la timeline y el resultado final.
- Los pateadores, portadores y receptores están espacialmente conectados con la pelota.
- Ningún jugador sale del área jugable ni se amontona con un compañero durante una trayectoria.
- Los reinicios no muestran jugadores corriendo detrás del arco ni saltos de pelota visibles.

## Iteración de presentación — Partidos con más vida (2026-09-07)

Pedido de Mati: mejorar una visualización que se percibe tosca, poco animada y aburrida. Se reutiliza el alcance aprobado: el mismo modal, cámara fija, 22 jugadores, partidos de 90–110 segundos, marcador y avance de llave.

- **Jugador:** conserva camiseta y dorsal; agrega cabeza, brazos, piernas y sombra. Zancada ligada al desplazamiento, preparación/contacto al patear, estirada del arquero y salto de festejo. Los jugadores dejan de frenar todos juntos al cambiar de microjugada.
- **Pelota:** un único muestreador conecta pie, vuelo y recepción sin saltos. Sombra sobre el césped y altura en centros/remates; la estela corta sigue la trayectoria real.
- **Cancha:** césped con franjas, arcos con red y tribunas discretas en los bordes. Todos los elementos usan las mismas coordenadas de campo.
- **Momentos:** remates y atajadas se reconocen en la acción. Al entrar un gol, red, jugadores, tribuna, marcador y cartel del equipo reaccionan juntos; el festejo permanece brevemente durante la reposición.
- **Jerarquía:** marcador arriba, cancha protagonista, relato con icono abajo. Sin controles de juego nuevos ni exigencia de lectura adicional.
- **Accesibilidad:** Reduce Motion elimina zancadas, partículas, vuelo en altura y rebotes; mantiene eventos discretos y la misma resolución. El gol nunca se anuncia antes de su entrada al arco.

**Handoff:** SwiftUI Engineer implementa la capa de presentación sobre la timeline existente; QA verifica continuidad renderizada, resultado/cierre/llave y legibilidad en iPad. No requiere nuevas reglas de producto ni persistencia.

### Afinado de carreras — 2026-09-07

Pedido explícito de Mati después de ver la iteración: carreras demasiado rápidas y trabadas. Se mantiene estructura, cámara y kits. La carrera tiene aceleración corta, crucero y frenada, con menos pasos por segundo y curvas laterales para anticipar cruces. Los jugadores de apoyo no se reorganizan a toda velocidad durante un remate. Separación ajustada a la silueta compacta, manteniendo 22 jugadores legibles. Se quitan intercambios redundantes, no goles ni remates; se usa 110 s estables en lugar de sortear velocidad dentro del rango aprobado. Gol/atajada siguen ligados al contacto y al impacto 0.78. El reloj se congela al ir al fondo y retoma sin recuperar tiempo perdido. Reduce Motion conserva sus estados discretos y 100 s. Verificación y handoff: `.project/match-running-fluidity-2026-09-07.md`.

## Aprender jugando · plan de jerarquía
1. Basti juega sin leer. Primero la pelota y el jugador, luego tiro y dirección del arco.
2. Mantener encabezado, Stadium.headline para gol y Stadium.type para marcador. Campo y radar sin nuevos textos.
3. Reusar LiveStick y círculos de LiveControls. Tiro lima, pase hielo y quite sol con escudo y pelota en el tercer hueco cuando se acerca un rival en Ambos.
4. Mantener escala 8/16/24/32 y centros estables. Reducir acciones al reponer. Penal con tiro único, libre con pase o tiro, indirecto con pase.
5. Dibujar en LivePitch la foto del pase, línea, marca y bandera porque el radar no indica el instante del toque. Falta con símbolo de contacto y guía al arco.
6. Tanda con tres direcciones y pelota o manos. Gol con estadio, pausa y silencio respetados. Sin tutorial ni datos remotos.

## Tarjetas · plan de jerarquía
1. Basti tiene que entender quién hizo la falta y si puede seguir. Pausa breve sin pedir una acción.
2. Mantener marcador y pausa arriba. En el centro del campo, camiseta con dorsal y tarjeta como foco. Volver a la reposición existente.
3. Reusar ShirtView, Stadium.ink y tipografía de dorsal. No agregar niveles de texto.
4. Una pieza nueva de arbitraje con símbolos de alerta, dos amarillas y flecha a la roja, o salida directa. No existe esa señal en el catálogo.
5. Espacios internos de 8 y 16 pt, margen de 24. Contraste de símbolo y color, etiqueta de accesibilidad y sin gestos.
6. Falta simple conserva el rayo. Tarjeta, pausa, reanudación y movimiento reducido sin sonidos nuevos. La expulsión quita al jugador de campo y radar.

## Cambios · plan de jerarquía
1. Basti mira la pelota primero. Debajo de cada escudo y abreviatura, dos contadores fijos con miniaturas de tarjeta. La roja cuenta personas expulsadas.
2. Dos flechas junto a pausa abren el banco y detienen el reloj. Se mantienen las acciones inferiores.
3. Reusar MatchBench, FootballBadge, MatchReader, MatchKitStyle y Stadium. Equipo activo por posesión al abrir, elección explícita en Ambos.
4. Equipo y cancelar arriba, salen a izquierda y entran a derecha, confirmar abajo. Dorsal grande, nombre en mayúsculas, icono de selección y voz.
5. Separar iconos 4, filas 8, grupos 16 y secciones 24. Tipos Stadium para contadores, nombres y números.
6. Nuevos contadores y aviso de entrada y salida porque el marcador previo no muestra ese historial. Animación breve sin bloquear y alternativa estática.
7. Sin selección, pareja válida, expulsado, banco agotado, cancelar, confirmar y reanudar sin perder la pelota.
