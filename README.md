# Camisetas Basti

App de fútbol y colección de camisetas para iPad en horizontal. Los partidos, el catálogo y el progreso funcionan sin conexión.

## Jugar

- **Partido rápido** abre un amistoso. Usá **Cambiar** para elegir los rivales, tocá la camiseta que querés controlar y elegí **Jugar** o **Simular**. La revancha arranca 0–0 y conserva los equipos.
- **Torneos** abre el Mundial. Desde el selector de competencia podés pasar a una copa de clubes o una liga corta. En **Partidos**, tocá un cruce disponible para abrir la misma previa. **Manual** permite resolver los cruces con los escudos. En el Mundial podés combinar resultados jugados y simulados. **Simular todo** conserva los que ya cerraste y completa los pendientes hasta llegar a 104, incluido el tercer puesto.
- **Pintar** y **Álbum** conservan los dibujos y las camisetas descubiertas. **Juegos** mantiene los dos accesos de la versión anterior en estado «Próximamente».

### Libre

La palanca de la izquierda mueve al jugador en 360°. El recorrido del pulgar regula la velocidad. La flecha de arriba indica el arco rival. El radar muestra tu equipo con círculos, al rival con cuadrados y la pelota en naranja. Si el jugador que elegiste queda fuera de cámara, una flecha con su número indica dónde está.

| Posición en el arco de botones | Con pelota | Sin pelota |
|---|---|---|
| Arriba | **Tiro** al soltar. Mantené para cargar y apuntá hacia arriba o abajo con la palanca. | **Quite** cuando estés cerca de la pelota. |
| Diagonal | **Hueco** al espacio. Mantené para centrar. | **Presión** mientras mantengas el dedo. |
| Abajo a la izquierda | **Pase** al pie en la dirección elegida. Al sacar del medio sin dirección, el pase corto va al compañero de al lado. | **Cambiar** de defensor. También podés tocarlo en la cancha. |
| Abajo a la derecha | **Pique** mientras mantenés el dedo. | **Pique** sigue en el mismo lugar. |

Para empezar, mové la palanca en diagonal y mantené **Pique**. Cuando te acerques al área, levantá el pulgar derecho de **Pique**, mantené **Tiro** y soltalo al apuntar con la izquierda. Podés consultar los controles desde la pausa.

Cada partido de Libre dura 99 segundos efectivos. La pausa muestra la guía y detiene el reloj. Si salís sin terminar, el cruce queda pendiente. El resultado de cancha se confirma al volver al torneo. En eliminatorias empatadas se alternan tiro y atajada. La tanda se guarda aparte.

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

Los casos rápidos de UI acortan el reloj con `LIBRE_QA_DURATION` en Debug. El caso `testFullFriendlyAndRematch` juega con el reloj normal. Las mediciones de dibujo del simulador sirven para encontrar problemas y requieren validación en un iPad físico.

Ver [producto](PRD.md), [controles](.project/ux-spec.md), [estado](.project/state.md) y [pruebas](.project/qa-checklist.md).
