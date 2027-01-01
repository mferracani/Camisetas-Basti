# Backend Spec — Camisetas Basti

## Libre · Contrato local · 25 de diciembre de 2026

- Un único acceso a la previa recibe los dos equipos, el lado inicial y si se requiere desempate. Solo el amistoso puede cambiar los rivales. Simular sigue creando un único `MatchSimulation`. Jugar crea un `LiveMatch` efímero sin marcador ni jugadas futuras.
- El mundo usa metros sobre 105 × 68. Veintidós jugadores mantienen posición, velocidad, orientación, zancada y estado de contacto. La pelota tiene posición, velocidad, altura, último toque y eventual dueño. Las órdenes de dirección, carrera, presión y acciones puntuales son independientes. Los toques se cancelan al pausar, perder la escena o cambiar de fase.
- El motor avanza en pasos fijos de 1/60 s con un reloj monotónico. El dibujo y el radar leen la misma instantánea. Hay una sola posesión, las colisiones se comprueban en el recorrido de la pelota y los goles al cruzar la línea. Un generador local con semilla permite reproducir las decisiones del rival en pruebas.
- Un remate largo que deja de picar y baja de 14 m/s pasa a ser pelota suelta. Se puede controlar con cualquiera de los dos equipos. El rival anticipa la trayectoria, los compañeros disputan los rebotes sin receptor y el arquero puede recoger una pelota lenta cerca de su arco. La elección de dirección del jugador activo prevalece incluso si es quien está más cerca. El arquero que la toma dentro del área detiene su impulso antes de salir.
- Una tanda independiente conserva cada tiro y la dirección del arquero. El tanteador se actualiza al impacto y el ganador se decide por ventaja inalcanzable o al cerrar una pareja. El resultado reglamentario se conserva. El amistoso y los grupos admiten un ganador nulo. Solo un cruce eliminatorio necesita el ganador para pasar de fase.
- Confirmar el final emite una vez el marcador al dueño del cruce. Salir antes no lo emite. Conservar `ShortLeague.record` y su guardado, `FixtureScore` para el Mundial y el resultado de llave existente para la copa. El amistoso no escribe. Sin nuevas claves de progreso ni migración, SDK, fuentes remotas o permisos.
- El Mundial usa 72 partidos de grupos y 32 de eliminación. M103 toma a los perdedores de M101 y M102 y M104 toma a los ganadores. Una semifinal empatada sin ganador de tanda todavía no provee esos equipos. El campeón depende solo de M104. Cruces del [fixture de AFA](https://www.afa.com.ar/4806/posts/en-breve-se-dara-a-conocer-el-calendario-de-partidos-definitivo-de-la-copa-mundial-2026) y horario del [calendario de FIFA](https://www.fifa.com/es/mens/worldcup/canadamexicousa2026/articles/calendario-fixture-mundial-2026-partidos-fechas?searchOverlay=1), expresado en hora argentina. No se precargan resultados reales.
- En el Mundial, confirmar manualmente al mismo ganador mantiene el marcador y la tanda. Al cambiar el ganador, `WorldCup2026Fixture.pickWinner` compara los participantes ronda por ronda. Descarta únicamente los resultados que queden asociados a equipos distintos, incluidos los dos cruces de medalla si cambia una semifinal.
- En la copa, `TournamentSeedPlan` reparte los clubes entre las dos mitades del cuadro. Para los tamaños del catálogo, cada cruce inicial tiene al menos un participante y los pases libres avanzan automáticamente. `TournamentBracket` valida el cruce de origen antes de aplicar un resultado. Cada ganador alimenta una única plaza de la ronda siguiente. Jugar en distinto orden conserva los resultados de las ramas independientes. Cambiar el clasificado invalida el camino afectado hasta la final.
- La liga mantiene la fecha de origen, su guardado local por país y el empate reglamentario. El resumen de un amistoso ofrece revancha con el mismo par de equipos y marcador nuevo.
- Handoff a SwiftUI y QA tras revisión de privacidad. Las pruebas de ambos lados, la pausa, la recuperación, las reposiciones, la definición y el avance se registran en [QA](qa-checklist.md).

## Contrato incremental: juego colectivo — 2026-09-07

Pedido de Mati después de probar la build: variar jugadas y hacer que los jugadores disputen la pelota y se muevan como un equipo. Se conserva `MatchSimulation` y sus acciones/resultado. `MatchPlayPattern` identifica la intención de una secuencia (pared, pase al espacio, cambio de frente, banda, contraataque o conducción); `MatchBeat.playPattern` es metadato efímero para el relato. Los destinos se eligen con posiciones actuales, presión, línea de pase y apoyos, y se resuelven antes de construir el caché de movimiento. Un pase puede fallar por intercepción; un quite necesita aproximación y contacto antes de transferir posesión. No agrega datos persistidos ni controles tácticos. Handoff: SwiftUI Engineer implementa y QA valida la geometría real, continuidad, ritmo y resultado.

## Contrato incremental: motion natural — 2026-09-07

`MatchMotionTimeline` es un caché inmutable de curvas por beat/jugador, longitudes recorridas y orientaciones. Se crea junto con `MatchSimulation` y se conserva en el modal. `MatchPlayerMotion` expone orientación, velocidad, fase de zancada y giro para dibujar. No contiene estado de reproducción mutable: muestrear a 30/60/120 Hz o buscar otro instante no cambia la trayectoria.

`MatchPresentationFrame` incorpora poses, giro del balón y alturas de la estela. La pelota comparte puntos de contacto con la trayectoria de los jugadores y conserva continuidad entre posesión, vuelo y recepción. El resultado, beats, duración, persistencia, catálogo y llaves no se alteran. Sin red ni dependencias nuevas.

## Contrato incremental: Liga Argentina 2026

- `CAMI_DATA.teams["arg"]` contiene los 30 clubes oficiales LPF 2026, con IDs únicos y dos kits locales por club.
- `TournamentSeedPlan` conserva 16 plazas para catálogos de hasta 16 equipos y genera 32 plazas para catálogos mayores.
- Para 30 equipos inserta dos `nil` determinísticos, uno en cada mitad, que `TournamentBracket` resuelve como pases libres.
- No se agrega red, backend, persistencia nueva ni dependencia externa.

## Contrato incremental: pelota parada (2026-09-07)

Extensión efímera de `MatchSimulation`, sin migración ni persistencia nueva. `MatchSetPiece` distingue `freeKick` y `penalty`; `MatchBeat.setPiece` es opcional y conserva la firma de `.shot(shooter:outcome:)`. `MatchAction` agrega `.foul(carrier:defender:)` y `.setPieceSetup(taker:kind:)`. Los goles de pelota parada reemplazan oportunidades existentes, no se suman al resultado calculado. El penal no admite bloqueo de un defensor. La presentación congela la pelota durante preparación, y comparte el umbral de impacto 0.78 con marcador y relato. La selección de camisetas usa sólo kits originales del catálogo, nunca colores sintéticos.

> Especificación de datos local, persistencia, assets y sonidos para app iOS/macOS nativa (SwiftUI). No hay backend remoto. Todo vive en el dispositivo.

---

## 1. STACK

| Capa | Tecnología | Versión mínima |
|------|-----------|----------------|
| Plataforma | iOS / iPadOS / macOS | 16+ / 16+ / 13+ |
| Framework UI | SwiftUI | — |
| Framework complementario | UIKit (CALayer, AVAudioPlayer, UIBezierPath) | — |
| Persistencia | UserDefaults + Codable | — |
| Sonidos | AVAudioPlayer | — |
| Assets | Bundle Resources (vectores nativos, fuentes, sonidos) | — |
| Build tool | Xcode | 15+ |

**Sin backend remoto. Sin auth. Sin APIs. Sin base de datos remota.**

---

## 2. MODELO DE DATOS (SWIFT)

### 2.1 Estructura estática (contenido empaquetado)

Estos datos nunca cambian en runtime. Viven en `CAMI_DATA.swift` como constantes.

```swift
// MARK: - Country

struct Country: Codable, Identifiable, Hashable {
    let id: String       // ej: "arg", "eng", "esp", "ita", "fra", "ger"
    let name: String     // ej: "ARGENTINA"
    let flagColors: [String]  // Hex array para renderizar bandera nativamente
    let emoji: String    // ej: "🇦🇷"
}

// MARK: - Team

struct Team: Codable, Identifiable, Hashable {
    let id: String       // ej: "boca", "mci"
    let name: String     // ej: "BOCA JUNIORS"
    let short: String    // ej: "BOCA" — nombre corto para grids pequeños
    let home: Kit
    let away: Kit
    let crest: Crest
}

// MARK: - Kit

struct Kit: Codable, Hashable {
    let pattern: Pattern
    let colors: [String] // Hex array ["#0A2A6C", "#FFD700"]
}

// MARK: - Pattern

enum Pattern: String, Codable, CaseIterable {
    case solid
    case stripesV = "stripes-v"
    case stripesH = "stripes-h"
    case hoops
    case splitV = "split-v"
    case splitD = "split-d"
    case sashD = "sash-d"
    case sashH = "sash-h"
    case sashHThin = "sash-h-thin"
    case sashHThick = "sash-h-thick"
    case sashV = "sash-v"
    case sashVFat = "sash-v-fat"
    case sleevesW = "sleeves-w"
    case splitVBlueClaret = "split-v-blue-claret"
}

// MARK: - Crest

struct Crest: Codable, Hashable {
    enum Shape: String, Codable {
        case round, shield, diamond
    }
    let shape: Shape
    let text: String       // ej: "CABJ"
    let colors: [String]   // [fill, stroke]
}
```

### 2.2 Estructura mutable (progreso del usuario)

Estos datos cambian durante el uso de la app y se persisten en `UserDefaults`.

```swift
// MARK: - ShirtProgress

struct ShirtProgress: Codable, Equatable {
    let key: String        // Composite: "{countryId}.{teamId}.{kit}"
                           // ej: "arg.boca.home"
    var status: Int        // 0 = locked (gris)
                           // 1 = partial (pintada parcialmente)
                           // 2 = complete (descubierta)
    var revealPct: Double? // 0.0 ... 1.0. Último % revelado (para reanudar)
}

// MARK: - GamesStats

struct GamesStats: Codable, Equatable {
    var guessPlayed: Int = 0
    var memoryPlayed: Int = 0
    var guessWon: Int = 0
}

// MARK: - AppState (root de persistencia)

struct AppState: Codable {
    // Progreso por camiseta
    var progress: [String: ShirtProgress] = [:]
    
    // Progreso global
    var totalStars: Int = 0
    
    // Última visita (para reanudar)
    var lastCountryId: String? = nil
    var lastTeamId: String? = nil
    
    // Recompensas
    var trophies: [String: Bool] = [:]   // countryId -> true si desbloqueado
    var stickers: [String: Bool] = [:]   // teamId -> true si desbloqueado
    
    // Stats de juegos
    var gamesPlayed: GamesStats = GamesStats()
    
    // Metadata
    var contentVersion: Int = 1
    var onboardingCompleted: Bool = true  // Siempre true (sin onboarding)
}
```

### 2.3 Clave compuesta para progreso

```
{countryId}.{teamId}.{kit}

ejemplos:
- "arg.boca.home"      → Boca Juniors, camiseta titular
- "arg.boca.away"      → Boca Juniors, camiseta suplente
- "eng.mci.home"       → Manchester City, camiseta titular
- "esp.fcb.away"       → Barcelona, camiseta suplente
```

### 2.4 Helpers de progreso

```swift
extension AppState {
    /// Calcula cuántas camisetas descubiertas tiene un país
    func discoveredShirts(for countryId: String, teams: [Team]) -> Int {
        var count = 0
        for team in teams where team.home != nil || team.away != nil {
            let homeKey = "\(countryId).\(team.id).home"
            let awayKey = "\(countryId).\(team.id).away"
            if progress[homeKey]?.status == 2 { count += 1 }
            if progress[awayKey]?.status == 2 { count += 1 }
        }
        return count
    }
    
    /// Calcula cuántas camisetas descubiertas tiene un equipo
    func discoveredShirts(for countryId: String, teamId: String) -> Int {
        let homeKey = "\(countryId).\(teamId).home"
        let awayKey = "\(countryId).\(teamId).away"
        var count = 0
        if progress[homeKey]?.status == 2 { count += 1 }
        if progress[awayKey]?.status == 2 { count += 1 }
        return count
    }
    
    /// Total posible de camisetas por país
    static let shirtsPerCountry = 20  // 10 equipos × 2 camisetas
    
    /// Total posible global
    static let totalShirts = 120      // 6 países × 10 equipos × 2 camisetas
}
```

---

## 3. PERSISTENCIA (USERDEFAULTS)

### 3.1 Estrategia

| Aspecto | Decisión |
|---------|----------|
| Mecanismo | `UserDefaults` con `JSONEncoder` / `JSONDecoder` |
| Key principal | `"com.camisetasbasti.appstate"` |
| Actualización | Inmediata al completar cada camiseta (no batch) |
| Backup | Automático por iCloud (UserDefaults incluido en backups) |
| Migración | Por `contentVersion` en `AppState` |

### 3.2 Implementación de ProgressStore

```swift
import Foundation

final class ProgressStore: ObservableObject {
    static let shared = ProgressStore()
    private let defaults = UserDefaults.standard
    private let key = "com.camisetasbasti.appstate"
    
    @Published var state: AppState
    
    private init() {
        self.state = Self.load()
    }
    
    // MARK: - Load
    
    private static func load() -> AppState {
        guard let data = UserDefaults.standard.data(forKey: "com.camisetasbasti.appstate"),
              let state = try? JSONDecoder().decode(AppState.self, from: data) else {
            return AppState()
        }
        return state
    }
    
    // MARK: - Save
    
    func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
        defaults.synchronize() // Forzar escritura inmediata
    }
    
    // MARK: - Convenience
    
    func setShirtComplete(countryId: String, teamId: String, kit: String) {
        let key = "\(countryId).\(teamId).\(kit)"
        state.progress[key] = ShirtProgress(key: key, status: 2, revealPct: 1.0)
        state.totalStars += 1
        
        // Check trofeo por país
        let discovered = state.discoveredShirts(for: countryId, teams: CAMI_DATA.teams(for: countryId))
        if discovered == AppState.shirtsPerCountry {
            state.trophies[countryId] = true
        }
        
        // Check sticker por equipo
        let teamDiscovered = state.discoveredShirts(for: countryId, teamId: teamId)
        if teamDiscovered == 2 {
            state.stickers[teamId] = true
        }
        
        save()
    }
    
    func resetShirt(countryId: String, teamId: String, kit: String) {
        let key = "\(countryId).\(teamId).\(kit)"
        state.progress[key] = ShirtProgress(key: key, status: 0, revealPct: 0.0)
        state.totalStars = max(0, state.totalStars - 1)
        save()
    }
    
    func setShirtPartial(countryId: String, teamId: String, kit: String, pct: Double) {
        let key = "\(countryId).\(teamId).\(kit)"
        state.progress[key] = ShirtProgress(key: key, status: 1, revealPct: pct)
        save()
    }
    
    // MARK: - Reset everything (parental gate)
    
    func resetAll() {
        state = AppState()
        save()
    }
}
```

### 3.3 Migración de contenido

```swift
extension ProgressStore {
    /// Llamar al iniciar la app después de cargar state
    func migrateIfNeeded(currentContentVersion: Int) {
        guard state.contentVersion < currentContentVersion else { return }
        
        // Estrategia: preservar progreso de keys existentes,
        // inicializar a 0 las nuevas keys
        // (esto sucede automáticamente porque AppState.progress
        //  es un diccionario sparse — keys faltantes = status 0)
        
        state.contentVersion = currentContentVersion
        save()
    }
}
```

---

## 4. ASSETS BUNDLE

### 4.1 Estructura de Resources

```
Camisetas.app/
├── Info.plist
├── Assets.xcassets/
│   └── (vacío o solo app icon)
├── Nunito/
│   ├── Nunito-ExtraBold.ttf      (weight 800)
│   ├── Nunito-Black.ttf          (weight 900)
│   └── OFL.txt                   (licencia)
└── Sounds/
    ├── tap.m4a                   (botón)
    ├── success.m4a               (acierto)
    ├── celebrate.m4a             (completar camiseta)
    └── error-soft.m4a            (fallo suave)
```

### 4.2 Registro de fuente

En `Info.plist`:
```xml
<key>UIAppFonts</key>
<array>
    <string>Nunito-ExtraBold.ttf</string>
    <string>Nunito-Black.ttf</string>
</array>
```

En SwiftUI:
```swift
.font(.custom("Nunito-Black", size: 28))
```

### 4.3 Sonidos

| Archivo | Evento | Duración estimada | Volumen |
|---------|--------|------------------|---------|
| `tap.m4a` | Tap en cualquier botón | 50-100ms | 0.7 |
| `success.m4a` | Acierto en ADIVINAR | 300-500ms | 0.8 |
| `celebrate.m4a` | Completar camiseta / trofeo país | 800-1200ms | 0.9 |
| `error-soft.m4a` | Fallo suave en ADIVINAR | 200-300ms | 0.6 |

### 4.4 Implementación de SoundManager

```swift
import AVFoundation

final class SoundManager {
    static let shared = SoundManager()
    
    private var players: [String: AVAudioPlayer] = [:]
    private let volume: Float = 0.7
    
    enum Sound: String {
        case tap = "tap"
        case success = "success"
        case celebrate = "celebrate"
        case errorSoft = "error-soft"
    }
    
    private init() {
        preloadAll()
    }
    
    private func preloadAll() {
        for sound in Sound.allCases {
            load(sound)
        }
    }
    
    private func load(_ sound: Sound) {
        guard let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "m4a") else {
            print("⚠️ Sound not found: \(sound.rawValue).m4a")
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = volume
            player.prepareToPlay()
            players[sound.rawValue] = player
        } catch {
            print("⚠️ Failed to load sound: \(sound.rawValue)")
        }
    }
    
    func play(_ sound: Sound) {
        guard let player = players[sound.rawValue] else { return }
        player.currentTime = 0
        player.play()
    }
    
    func playCelebrate() {
        play(.celebrate)
    }
    
    func playTap() {
        play(.tap)
    }
    
    func playSuccess() {
        play(.success)
    }
    
    func playError() {
        play(.errorSoft)
    }
}

extension SoundManager.Sound: CaseIterable {}
```

### 4.5 Configuración de sesión de audio

```swift
import AVFoundation

func configureAudioSession() {
    do {
        try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try AVAudioSession.sharedInstance().setActive(true)
    } catch {
        print("⚠️ Failed to configure audio session: \(error)")
    }
}
```

> **Importante:** `.ambient` permite que la música del sistema continúe sonando y respeta el switch de silencio del dispositivo.

---

## 5. DATA ESTÁTICA (CAMI_DATA)

### 5.1 Contrato

```swift
enum CAMI_DATA {
    static let countries: [Country] = [
        Country(id: "arg", name: "ARGENTINA", flagColors: ["#75AADB", "#FFFFFF", "#75AADB"], emoji: "🇦🇷"),
        Country(id: "eng", name: "INGLATERRA", flagColors: ["#FFFFFF", "#CE1124"], emoji: "🏴󠁧󠁢󠁥󠁮󠁧󠁿"),
        Country(id: "esp", name: "ESPAÑA", flagColors: ["#AA151B", "#F1BF00", "#AA151B"], emoji: "🇪🇸"),
        Country(id: "ita", name: "ITALIA", flagColors: ["#008C45", "#F4F5F0", "#CD212A"], emoji: "🇮🇹"),
        Country(id: "fra", name: "FRANCIA", flagColors: ["#0055A4", "#FFFFFF", "#EF4135"], emoji: "🇫🇷"),
        Country(id: "ger", name: "ALEMANIA", flagColors: ["#000000", "#DD0000", "#FFCE00"], emoji: "🇩🇪"),
    ]
    
    static let teams: [String: [Team]] = [
        "arg": [ /* 10 equipos */ ],
        "eng": [ /* 10 equipos */ ],
        "esp": [ /* 10 equipos */ ],
        "ita": [ /* 10 equipos */ ],
        "fra": [ /* 10 equipos */ ],
        "ger": [ /* 10 equipos */ ],
    ]
    
    static func teams(for countryId: String) -> [Team] {
        teams[countryId] ?? []
    }
    
    static func team(countryId: String, teamId: String) -> Team? {
        teams(for: countryId).first { $0.id == teamId }
    }
    
    static func country(id: String) -> Country? {
        countries.first { $0.id == id }
    }
}
```

### 5.2 Mapeo de nombres de colores (hex → español)

```swift
enum ColorName {
    static let map: [String: String] = [
        "#FFFFFF": "BLANCO",
        "#0A2A6C": "AZUL",
        "#FFD700": "AMARILLO",
        "#E2272F": "ROJO",
        "#FFE600": "AMARILLO",
        "#1A1A1A": "NEGRO",
        "#74ACDF": "CELESTE",
        "#C8102E": "ROJO",
        "#A50044": "GRANATE",
        "#004D98": "AZUL",
        "#FEBE10": "DORADO",
        "#CB3524": "ROJO",
        "#EE2523": "ROJO",
        "#0067B1": "AZUL",
        "#D9001A": "ROJO",
        "#F18E00": "NARANJA",
        "#005EB8": "AZUL",
        "#0BB363": "VERDE",
        "#6CABDD": "CELESTE",
        "#DA291C": "ROJO",
        "#EF0107": "ROJO",
        "#034694": "AZUL",
        "#7A003C": "GRANATE",
        "#86C5FF": "CELESTE",
        "#1BB1E7": "CELESTE",
        "#003399": "AZUL",
        "#12A0D7": "CELESTE",
        "#8E1F2F": "GRANATE",
        "#F2A93B": "DORADO",
        "#87CEEB": "CELESTE",
        "#5B2D88": "VIOLETA",
        "#2FAEE0": "CELESTE",
        "#DC052D": "ROJO",
        "#0066B2": "AZUL",
        "#FDE100": "AMARILLO",
        "#E32219": "ROJO",
        "#DD0741": "ROJO",
        "#65B32E": "VERDE",
        "#1D9053": "VERDE",
        "#CE1124": "ROJO",
        "#7FE3D9": "TURQUESA",
        "#FCBF49": "DORADO",
        "#0055A4": "AZUL",
        "#EF4135": "ROJO",
        "#FFCE00": "AMARILLO",
    ]
    
    static func name(for hex: String) -> String {
        map[hex.uppercased()] ?? "COLOR"
    }
    
    static func names(for colors: [String]) -> String {
        colors.prefix(2).map { name(for: $0) }.joined(separator: " Y ")
    }
}
```

---

## 6. SCAFFOLDING PROPUESTO

```
Camisetas/
├── App/
│   ├── CamisetasApp.swift          // @main, configureAudioSession
│   └── Info.plist                  // UIAppFonts, orientations
│
├── Views/
│   ├── SplashView.swift
│   ├── HomeView.swift
│   ├── CountriesView.swift
│   ├── TeamsView.swift
│   ├── TeamDetailView.swift
│   ├── PaintView.swift             // UIViewRepresentable + CALayer mask
│   ├── FichaView.swift
│   ├── AlbumView.swift
│   ├── GamesView.swift
│   ├── GuessView.swift             // V1
│   ├── MemoryView.swift            // V1
│   └── RewardsView.swift           // V1
│
├── Components/
│   ├── BigKidButton.swift          // Botón grande con sombra
│   ├── BackButton.swift            // Círculo 64pt con flecha
│   ├── ProgressStars.swift         // Estrellas de progreso
│   ├── ShirtView.swift             // Camiseta vectorial nativa
│   ├── CrestView.swift             // Escudo vectorial nativo
│   ├── FlagView.swift              // Bandera vectorial nativa
│   ├── ConfettiView.swift          // CAEmitterLayer o particles
│   ├── AlbumCell.swift             // Celda del álbum
│   └── HelpOverlay.swift           // Modal de ayuda en PINTAR
│
├── Models/
│   ├── Country.swift
│   ├── Team.swift
│   ├── Kit.swift
│   ├── Crest.swift
│   ├── Pattern.swift
│   ├── ShirtProgress.swift
│   ├── AppState.swift
│   └── GamesStats.swift
│
├── Data/
│   ├── CAMI_DATA.swift             // 60 equipos estáticos
│   └── ColorName.swift             // hex → español
│
├── Services/
│   ├── ProgressStore.swift         // UserDefaults + Codable
│   └── SoundManager.swift          // AVAudioPlayer
│
├── Utils/
│   └── ShirtPath.swift             // UIBezierPath de silueta de camiseta
│
└── Resources/
    ├── Nunito/
    │   ├── Nunito-ExtraBold.ttf
    │   ├── Nunito-Black.ttf
    │   └── OFL.txt
    └── Sounds/
        ├── tap.m4a
        ├── success.m4a
        ├── celebrate.m4a
        └── error-soft.m4a
```

---

## 7. SILUETA DE CAMISETA (PATH)

```swift
import UIKit

enum ShirtPath {
    /// Path maestro de camiseta en viewBox 240×280
    static let path = UIBezierPath()
    
    static func create() -> UIBezierPath {
        let path = UIBezierPath()
        // M 60 28
        path.move(to: CGPoint(x: 60, y: 28))
        // L 92 14
        path.addLine(to: CGPoint(x: 92, y: 14))
        // C 100 30, 140 30, 148 14
        path.addCurve(to: CGPoint(x: 148, y: 14),
                      controlPoint1: CGPoint(x: 100, y: 30),
                      controlPoint2: CGPoint(x: 140, y: 30))
        // L 180 28
        path.addLine(to: CGPoint(x: 180, y: 28))
        // L 220 56
        path.addLine(to: CGPoint(x: 220, y: 56))
        // L 200 96
        path.addLine(to: CGPoint(x: 200, y: 96))
        // L 178 86
        path.addLine(to: CGPoint(x: 178, y: 86))
        // L 178 252
        path.addLine(to: CGPoint(x: 178, y: 252))
        // C 178 262, 172 268, 162 268
        path.addCurve(to: CGPoint(x: 162, y: 268),
                      controlPoint1: CGPoint(x: 178, y: 262),
                      controlPoint2: CGPoint(x: 172, y: 268))
        // L 78 268
        path.addLine(to: CGPoint(x: 78, y: 268))
        // C 68 268, 62 262, 62 252
        path.addCurve(to: CGPoint(x: 62, y: 252),
                      controlPoint1: CGPoint(x: 68, y: 268),
                      controlPoint2: CGPoint(x: 62, y: 262))
        // L 62 86
        path.addLine(to: CGPoint(x: 62, y: 86))
        // L 40 96
        path.addLine(to: CGPoint(x: 40, y: 96))
        // L 20 56
        path.addLine(to: CGPoint(x: 20, y: 56))
        // Z (close)
        path.close()
        return path
    }
    
    /// Escalar path a cualquier tamaño manteniendo aspect ratio
    static func scaledPath(to size: CGFloat) -> UIBezierPath {
        let originalSize: CGFloat = 240
        let scale = size / originalSize
        let path = create()
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        path.apply(transform)
        return path
    }
}
```

---

## 8. VERSIONADO DE CONTENIDO

```swift
enum ContentVersion {
    static let current = 1
    
    /// Llamar en CamisetasApp.init o .onAppear de Splash
    static func migrate(store: ProgressStore) {
        store.migrateIfNeeded(currentContentVersion: current)
    }
}
```

**Reglas de migración:**
- Si `state.contentVersion == current`: sin cambios.
- Si `state.contentVersion < current`: actualizar a `current`, preservar todo el progreso existente. Las nuevas camisetas (keys que no existen en `progress`) se consideran automáticamente `status: 0`.
- Si `state.contentVersion > current`: situación anómala (rollback de app). Preservar progreso, actualizar `contentVersion` a `current`.

---

## 9. CHECKLIST TÉCNICO PRE-IMPLEMENTACIÓN

- [ ] Xcode 15+ instalado
- [ ] Proyecto SwiftUI App creado (iOS + macOS)
- [ ] Target iPadOS 16+, macOS 13+
- [ ] Fuente Nunito agregada a Bundle + Info.plist
- [ ] Sonidos .m4a agregados a Bundle
- [ ] Orientación iPad bloqueada a landscape
- [ ] `ProgressStore` singleton implementado
- [ ] `SoundManager` singleton implementado
- [ ] `configureAudioSession()` llamado al iniciar
- [ ] `CAMI_DATA` con los 60 equipos completos
- [ ] `ShirtPath` con silueta exacta
- [ ] `ColorName` cubre todos los hex usados en data
- [ ] Modelos `Codable` con tests de encode/decode
- [ ] `UserDefaults` guarda y recupera `AppState` sin pérdida
- [ ] Botón RESET oculto implementado (5 taps en escudo)

---

## 10. HANDOFF A SWIFTUI ENGINEER

Los contratos de arriba son la fuente de verdad. El engineer puede empezar con:

1. **Scaffolding:** crear carpetas `Views/`, `Components/`, `Models/`, `Data/`, `Services/`, `Utils/`, `Resources/`.
2. **Modelos:** copiar los structs de la sección 2.
3. **Data:** crear `CAMI_DATA.swift` con los 60 equipos del prototipo (`data.jsx`).
4. **Servicios:** implementar `ProgressStore` y `SoundManager`.
5. **Utils:** crear `ShirtPath` y `ColorName`.
6. **Components:** empezar por `BigKidButton`, `BackButton`, `ShirtView`.
7. **Views:** Splash → Home → Countries → Teams → TeamDetail → Paint → Ficha → Album.

**Puntos de atención:**
- `PaintView` requiere `UIViewRepresentable` con `CALayer` máscara o `Canvas` con `BlendMode.clear`. Es la vista más compleja.
- `ShirtView` renderiza vectores nativos, no imágenes. Cada patrón (stripes, sash, split, etc.) es un `Shape` o `Path` diferente.
- `UserDefaults` debe guardar **inmediatamente** al completar cada camiseta (niño puede cerrar la app en cualquier momento).
- Sonidos deben respetar el silencio del dispositivo (`.ambient` + switch de silencio).

---

*Backend Spec generado desde PRD.md y ux-spec.md · Estado: APROBADO / IMPLEMENTADO*

## 11. CONTRATO LOCAL — SIMULACIÓN DE PARTIDOS V2 (2026-08-22)

La simulación es efímera y 100% local. No agrega persistencia, red, analytics ni datos del usuario.

### Modelos

- `MatchSimulation`: agrupa un único `MatchSimulationResult` y su timeline `[MatchBeat]`.
- `MatchBeat`: intervalo normalizado, acción, posesión antes/después, pelota inicial/final y posiciones iniciales/finales de ambos equipos.
- `MatchAction`: `kickoff`, `carry`, `pass`, `pressure`, `duel`, `interception`, `tackle`, `shot`, `restart`, `finalWhistle`.
- `MatchShotOutcome`: `goal`, `saved`, `wide`, `blocked`.
- `PitchPoint`: coordenadas normalizadas de cancha.
- `MatchPitchLayout`: clamp de jugadores, separación visual corregida por aspecto e interpolación sin superposiciones.

### Invariantes

- `MatchSimulation` se crea una sola vez por modal y se conserva unido en `@State`; resultado y beats nunca se regeneran por separado.
- `beat[n].ballEnd == beat[n+1].ballStart`.
- Las posiciones finales de un beat son las posiciones iniciales del siguiente.
- `possessionAfter` coincide con `possessionBefore` del beat siguiente.
- Hay 11 posiciones válidas por equipo, con índices `0...10` (corregido contra `state.md` y el modelo implementado).
- Todos los jugadores permanecen dentro de `x: 0.04...0.96` y `y: 0.16...0.84`.
- El dueño de una acción controlada empieza sobre la pelota; el dueño final queda protegido por el resolver de separación.
- Sólo un `shot(.goal)` suma al marcador y la cantidad de esos eventos coincide con `MatchSimulationResult`.

### Aleatoriedad y tests

- Producción usa `SystemRandomNumberGenerator`.
- Tests inyectan un `RandomNumberGenerator` con semilla para obtener timelines reproducibles.
- La API previa `makeResult(home:away:)` se mantiene para no afectar bracket, Mundial ni penales.
- Archivo fuente: `Models/MatchSimulation.swift`.

**Handoff actual:** QA / release. El contrato de datos local y la implementación SwiftUI están completos; no requiere migración de contenido ni de `UserDefaults`.

### Presentación de partidos (2026-09-07)

`MatchPresentation` deriva un `MatchPresentationFrame` de los beats y el progreso: jugadores, pelota, altura, opacidad y estela. Es una proyección efímera para dibujar y probar la misma timeline; no modifica resultados ni agrega datos persistidos. `shotImpactProgress = 0.78` unifica impacto, marcador y feedback. Handoff a SwiftUI y QA dentro del contrato local aprobado.

### Corrección de fluidez (2026-09-07)

`MatchTimelineBuilder` asigna tiempo según desplazamientos, conserva remates/resultados y evita recepciones lejanas artificiales. `MatchMotionTimeline` precalcula velocidad de crucero, curvas de cruce, orientación y zancada; se construye una vez por partido. `MatchPlaybackClock` es efímero, usa CADisplayLink y un único tiempo monotónico para todo el modal. Sin nueva persistencia ni migraciones. Duración normal estable de 110 s dentro del rango aprobado, Reduce Motion 100 s y tanda 70 s. Detalle y evidencia: `.project/match-running-fluidity-2026-09-07.md`.

## Aprender jugando
Instantánea efímera de línea, balón y posiciones al toque. Conservar hasta intervención, control o reposición. Reusar out y ready para libre, penal e indirecto. Tanda separada. Efectos PCM locales. Sin cambios de esquema. Handoff a SwiftUI.

## Tarjetas
Estado por jugador y aviso transitorio durante la interrupción. Sorteo independiente del azar deportivo. Se conserva la identidad de cada puesto y se filtran los expulsados. Datos efímeros del partido, sin modificar torneos, perfiles ni guardado.

## Cambios · 25
MatchChanges local por partido. El rol táctico sigue en el mismo índice y la identidad de plantel cambia. Cada tarjeta conserva lado, índice de plantel e infracción en memoria. Sin persistencia ni servicios nuevos.
