# Assets Requeridos — Camisetas Basti

La colección y la cancha usan los recursos locales del catálogo.

## 1. Tipografía y portada

La función `Stadium.type` usa la familia redondeada del sistema. Los títulos usan `Stadium.headline`. El repositorio no incluye los dos archivos Nunito de la primera propuesta. No se necesita descargar fuentes. La portada de estadio creada para la app está en `Resources/Assets.xcassets/MatchNight.imageset`, sin datos de usuario ni peticiones de red.

---

## 2. Sonidos (Sounds/)

Crear o conseguir 4 archivos `.m4a` (AAC, mono o stereo, ~0.5-2 segundos cada uno).

| Archivo | Uso | Duración sugerida | Volumen |
|---------|-----|-------------------|---------|
| `tap.m4a` | Tap en cualquier botón | 0.1s | Corto, percusivo (pop/plop) |
| `success.m4a` | Ficha descubierta | 1.0s | Alegre, campana/chime ascendente |
| `celebrate.m4a` | Camiseta completada | 2.0s | Fanfarria, aplausos cortos, confetti sound |
| `error-soft.m4a` | Acción inválida (V2) | 0.3s | Bump suave, no scary |

**Dónde poner:** `CamisetasBasti/Sounds/*.m4a`

**Importante:** Agregar a `Build Phases > Copy Bundle Resources`.

---

## 3. App Icon (Assets.xcassets/AppIcon.appiconset/)

Crear un icono cuadrado con fondo crema `#FEF9E7` y una camiseta estilizada.

**Tamaños requeridos (iOS):**

| Nombre | Tamaño | Uso |
|--------|--------|-----|
| `Icon-20@2x.png` | 40×40 | Notificaciones iPad |
| `Icon-20@3x.png` | 60×60 | Notificaciones iPhone |
| `Icon-29@2x.png` | 58×58 | Settings iPad |
| `Icon-29@3x.png` | 87×87 | Settings iPhone |
| `Icon-40@2x.png` | 80×80 | Spotlight iPad |
| `Icon-40@3x.png` | 120×120 | Spotlight iPhone |
| `Icon-60@2x.png` | 120×120 | App Store iPhone |
| `Icon-60@3x.png` | 180×180 | App Store iPhone |
| `Icon-76@2x.png` | 152×152 | App Store iPad |
| `Icon-83.5@2x.png` | 167×167 | App Store iPad Pro |
| `Icon-1024.png` | 1024×1024 | App Store Connect |

**Contents.json:** Xcode genera esto automáticamente al arrastrar el 1024×1024 si usas `New iOS App Icon` asset.

---

## 4. Launch Screen

`Resources/Info.plist` usa `UILaunchScreen` con el color `LaunchBackground` y el recurso `LaunchImage`. Luego se muestra `SplashView` y el inicio.

---

## 5. Colores en Assets.xcassets (opcional pero recomendado)

Para evitar hardcodear hex en SwiftUI, crear `Colors.xcassets`:

| Nombre | Hex |
|--------|-----|
| `Background` | `#FEF9E7` |
| `TextPrimary` | `#3D2A1F` |
| `TextSecondary` | `#7A4E1B` |
| `AccentOrange` | `#FF7B3D` |
| `AccentYellow` | `#FFC93C` |
| `AccentSky` | `#6BCBFF` |
| `AccentGrass` | `#7DDB8B` |
| `ShirtGray` | `#D9D5CE` |
| `SuccessGreen` | `#7DDB8B` |

---

## Checklist de integración

- [ ] Crear proyecto Xcode `.xcodeproj` con target iOS 16+
- [ ] Agregar todos los archivos `.swift` a `Compile Sources`
- [ ] Agregar `.ttf`, `.m4a` a `Copy Bundle Resources`
- [ ] Agregar `AppIcon` asset catalog
- [ ] Verificar que `Info.plist` tiene `UIAppFonts` correcto
- [ ] Probar en simulador iPad Air (Landscape)
- [ ] Ejecutar tests: `Cmd+U`
- [ ] Profile de memoria con Instruments
- [ ] Archive + Validate App para App Store Connect
