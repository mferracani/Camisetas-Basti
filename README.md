# Camisetas Basti

App de fútbol y colección de camisetas para iPad en horizontal. Los partidos, el catálogo y el progreso funcionan sin conexión.

## Jugar

- **Partido rápido** abre un amistoso. Usá **Cambiar** para elegir los rivales, tocá la camiseta que querés controlar y elegí **Jugar** o **Simular**. La revancha arranca 0–0 y conserva los equipos.
- **Torneos** abre el Mundial. Desde el selector de competencia podés pasar a una copa de clubes o una liga corta. En **Partidos**, tocá un cruce disponible para abrir la misma previa. **Manual** permite resolver los cruces con los escudos. En el Mundial podés combinar resultados jugados y simulados. **Simular todo** conserva los que ya cerraste y completa los pendientes hasta llegar a 104, incluido el tercer puesto.
- **Pintar** y **Álbum** conservan los dibujos y las camisetas descubiertas. **Juegos** mantiene los dos accesos de la versión anterior en estado «Próximamente».

### Jugar en Fácil

**FÁCIL** ya viene seleccionado en la previa. Para manejar un solo equipo, tocá su camiseta. Para jugar de los dos lados, tocá **AMBOS**, el botón con las dos camisetas. Después tocá **JUGAR**.

- Mové la palanca izquierda hacia la flecha del jugador marcado. El aro identifica a quién manejás y el subrayado del marcador señala su equipo.
- El botón verde con pelota y red patea al tocarlo. Probá avanzar tres segundos y tocar una vez. El jugador ajusta potencia y dirección. El arquero todavía puede atajar.
- El botón celeste con dos jugadores busca un compañero para pasarle la pelota. En un lateral los dos botones sacan hacia un compañero.
- Con una sola camiseta, al defender aparecen el escudo para quitar y las flechas para cambiar de jugador. Tus compañeros también ayudan a recuperar.
- En **AMBOS**, el control cambia cuando el rival se queda con la pelota o le toca sacar. Una pelota suelta mantiene el lado. La cámara conserva la orientación del campo y la flecha indica el nuevo arco rival.

### Jugar en Normal

Elegí **NORMAL** en la misma previa para apuntar y cargar el tiro manualmente. Usá el borde de la palanca para picar. El tercer botón permite pasar al hueco o, al mantenerlo, centrar. En defensa sirve para presionar. La guía está disponible en la pausa.

### Resultado

Se juegan 99 segundos efectivos. La pausa detiene el reloj. Salir antes de terminar deja el cruce pendiente. El resultado se confirma al volver al torneo. En eliminatorias empatadas hay penales. Con una sola camiseta alternás tiro y atajada. En **AMBOS** pateás para cada equipo y los arqueros atajan solos. La revancha conserva la configuración.

## Proyecto y arquitectura

Abrí `CamisetasBasti.xcodeproj` en Xcode, seleccioná el esquema `CamisetasBasti` y un simulador de iPad en horizontal. El destino configurado en `project.yml` es iPadOS 16 o superior, Swift 6. El proyecto de Xcode ya incluye los fuentes y recursos. No requiere paquetes externos.

| Archivo | Responsabilidad |
|---|---|
| [MatchRoom](Views/MatchRoom.swift) | Previa compartida, cambio de lado y entrega única del resultado. |
| [LiveMatch](Models/LiveMatch.swift), [LiveBall](Models/LiveBall.swift) y [LiveTactics](Models/LiveTactics.swift) | Motor a 60 pasos por segundo, contactos, remates, reposiciones, penales y juego colectivo. |
| [LiveSession](Services/LiveSession.swift) y [LiveControls](Views/LiveControls.swift) | Reloj de pantalla, gestos simultáneos, cargas, pausa y sonido. |
| [LivePlayfield](Views/LivePlayfield.swift), [LivePitch](Views/LivePitch.swift) y [LiveStadium](Views/LiveStadium.swift) | Cancha, cámara y radar sobre una misma instantánea. Dibujo de futbolistas compartido con la simulación. |
| [TournamentSimulatorView](Views/TournamentSimulatorView.swift) | Cruces, liga, marcadores, llaves y transmisión automática. |
| [ProgressStore](Services/ProgressStore.swift) | Progreso local de la colección en UserDefaults. La liga conserva su guardado por país. Los amistosos, el Mundial y la copa permanecen en memoria durante la sesión correspondiente. |

## Verificación local

En Xcode usá **Product → Test**. En Terminal, ejecutá este comando desde la carpeta del proyecto. Reemplazá solo `iPad (10th generation)` si tu simulador tiene otro nombre.

```sh
xcodebuild -project CamisetasBasti.xcodeproj -scheme CamisetasBasti -configuration Debug -destination 'platform=iOS Simulator,name=iPad (10th generation)' -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

Para aislar el juego, antes de la última palabra del comando agregá `-only-testing:CamisetasBastiTests/LiveMatchTests` y `-only-testing:CamisetasBastiUITests/LibreUITests`. Las pruebas de interfaz usan el simulador seleccionado y pueden guardar progreso local de pintura y liga. Usá un simulador de prueba.

Los casos rápidos de UI acortan el reloj con `LIBRE_QA_DURATION` en Debug. Los recorridos de Fácil pueden fijar la semilla con `LIBRE_QA_SEED` para repetir una misma jugada. El caso `testFullFriendlyAndRematch` juega con el reloj normal. Las mediciones de dibujo del simulador sirven para encontrar problemas y requieren validación en un iPad físico.

Ver [producto](PRD.md), [controles](.project/ux-spec.md), [estado](.project/state.md) y [pruebas](.project/qa-checklist.md).
