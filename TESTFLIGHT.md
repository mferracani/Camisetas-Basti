# TestFlight Checklist

## Estado del proyecto

- Abrir en Xcode: `CamisetasBasti.xcodeproj`
- Scheme: `CamisetasBasti`
- Target: iPad only
- Orientacion iPad: landscape left/right
- Bundle ID actual: `com.camisetasbasti.app`
- Version: `1.0.0`
- El proyecto conserva el valor local `3`. Para TestFlight, el script asigna el número elegido al archivo mediante `CURRENT_PROJECT_VERSION`.
- App icon: incluido en `Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png`

## Primer gol · 1.0.0 (22) · 28 de diciembre de 2026

- `main` y `origin/main` en `6cb8557` al archivar y al enviar. Se verificaron los controles de procedencia y del Mundial, la firma con `codesign` y el SHA-256 del ejecutable.
- El 28 de diciembre se reutilizó el archivo del 26 de diciembre sin recompilar. Se exportó con Xcode 27.3 y `manageAppVersionAndBuildNumber=false` para mantener el número 22.
- A las 13:34 de Argentina, Xcode confirmó la carga y el inicio del procesamiento. El aviso ITMS-90725 sobre el SDK 26.4 no impidió esta entrega. Para cargas desde abril de 2027 Apple indica usar el SDK 27 o posterior.
- A las 13:37 de Argentina, TestFlight confirmó por correo que Camisetas Basti 1.0.0 (22) está disponible para probar en iPad con iPadOS 16 o posterior. Se conservaron los grupos existentes y no se envió la app a revisión pública.
- Archivo y evidencia local en `build/TestFlight/` bajo los nombres `CamisetasBasti-build22-worldcup.xcarchive`, `archive22.log`, `sha256-22.txt`, `ExportOptions-22.plist` y `upload22-20261228-133204.log`. Están excluidos de Git.

## Libre · 1.0.0 (21) · 25 de diciembre de 2026

- Origen verificado en `main` y `origin/main` en `1308153`. La build incluye el código de Libre de `e4de8d5`. El control de procedencia y los marcadores del Mundial pasaron antes de archivar.
- Se ejecutó `scripts/archive-testflight.sh 21`. Firma verificada con `codesign`. El archivo contiene el identificador `com.camisetasbasti.app`, la versión 1.0.0 y la compilación 21 para iPad.
- Xcode confirmó la carga el 25 de diciembre a las 21:08, hora argentina. El aviso sobre el SDK 27 para futuras cargas desde abril de 2027 no impidió este envío.
- TestFlight confirmó por correo a las 21:11, hora argentina, que la 1.0.0 (21) está disponible para probar en iPad con iPadOS 16 o posterior. El aviso ITMS-90725 de esta entrega corresponde al SDK.
- Archivo y comprobantes locales en `build/TestFlight/CamisetasBasti-build21-worldcup.xcarchive`, `build/TestFlight/archive21.log` y `build/TestFlight/upload21.log`. No se incluyen en Git.

## Antes de archivar

1. Usar exclusivamente un checkout limpio de `main`, sincronizado con `origin/main`.
2. Ejecutar `scripts/archive-testflight.sh <build-number>` con el próximo número disponible. El script valida la rama, la sincronización y las opciones del Mundial en Torneos.
   Para validar solamente la procedencia sin archivar: `RELEASE_PREFLIGHT_ONLY=1 scripts/archive-testflight.sh <build-number>`.
3. En Xcode, seleccionar el target `CamisetasBasti`.
4. Entrar a `Signing & Capabilities`.
5. Activar `Automatically manage signing`.
6. Seleccionar el Apple Developer Team correcto.
7. Si App Store Connect rechaza el Bundle ID actual, cambiar `PRODUCT_BUNDLE_IDENTIFIER` en `project.yml` y regenerar con `xcodegen generate`.

## Archive

1. Seleccionar destino `Any iOS Device (arm64)` o un device real.
2. Usar `Product > Archive`.
3. Cuando termine, abrir Organizer.
4. Validar el archive.
5. Subir con `Distribute App > App Store Connect > Upload`.

## Notas

- El proyecto no usa backend, login, tracking ni ads.
- El contenido y progreso son locales.
- Verificar el número que registra Apple después de exportar. El plist de exportación permite a Xcode ajustar la numeración.
- Si `xcodebuild archive -allowProvisioningUpdates` falla con `PLA Update available`, aceptar el Program License Agreement pendiente en Apple Developer para el Team `Q2TG5FA7M7` y volver a correr el archive.

## Antecedentes de distribución

- Builds `12` y `13` subidos el 2026-07-17 desde un checkout de trabajo que excluia `wc26` de `SIMULAR TORNEO`; no sirven para validar la funcionalidad del Mundial.
- El incidente motivó el control de procedencia de `main` antes de archivar.

- Build `11` subido a App Store Connect/TestFlight el 2026-07-16 desde commit `852ee85`.
- App Store Connect lo muestra como `Finalizado` y `Lista para enviar`.
- Nota: el archive local quedo con `CFBundleVersion = 3`, pero el export uso `manageAppVersionAndBuildNumber = true` y App Store Connect registro el upload como `CFBundleVersion = 11`.

Comandos usados:

```bash
xcodebuild archive -project CamisetasBasti.xcodeproj -scheme CamisetasBasti -configuration Release -destination generic/platform=iOS -archivePath build/TestFlight/CamisetasBasti-build3-worldcup.xcarchive -allowProvisioningUpdates
xcodebuild -exportArchive -archivePath build/TestFlight/CamisetasBasti-build3-worldcup.xcarchive -exportPath build/TestFlight/export-worldcup -exportOptionsPlist ExportOptions-TestFlight.plist -allowProvisioningUpdates
```

- Build `2` subido a App Store Connect/TestFlight el 2026-06-20 con:

```bash
xcodebuild archive -project CamisetasBasti.xcodeproj -scheme CamisetasBasti -configuration Release -destination generic/platform=iOS -archivePath build/TestFlight/CamisetasBasti.xcarchive -allowProvisioningUpdates
xcodebuild -exportArchive -archivePath build/TestFlight/CamisetasBasti.xcarchive -exportPath build/TestFlight/export -exportOptionsPlist ExportOptions-TestFlight.plist -allowProvisioningUpdates
```

## Ultimo archive local

- Build `3` archivado correctamente el 2026-07-16 en:

```bash
build/TestFlight/CamisetasBasti-build3-worldcup.xcarchive
```

- Build `3` archivado correctamente el 2026-06-20 en:

```bash
build/TestFlight/CamisetasBasti-build3.xcarchive
```
