import Foundation

/// How "red" suits (hearts/diamonds) are told apart:
/// - `inverted`: the whole red card is inverted - a black face with white
///   markings in light mode, a white face with black markings in dark
///   mode (default)
/// - `outline`: red suit symbols drawn as hollow outlines
/// - `letters`: S/H/D/C letters, red ones on a reversed badge
/// - `filled`: every suit drawn in plain ink
/// - `color`: a traditional deck - hearts and diamonds in red, spades and
///   clubs in ink
public enum SuitStyle: String, CaseIterable, Codable, Sendable {
    case inverted = "INVERTED"
    case outline = "OUTLINE"
    case letters = "LETTERS"
    case filled = "FILLED"
    case color = "COLOR"
    case classic = "CLASSIC"

    public var label: String {
        switch self {
        case .inverted: return "Red suits inverted"
        case .outline: return "Red suits outlined"
        case .letters: return "Suit letters"
        case .filled: return "All suits filled"
        case .color: return "Traditional color"
        case .classic: return "Classic green table"
        }
    }

    /// True when the style draws the red suits in red rather than by shape.
    public var usesRedInk: Bool { self == .color || self == .classic }
}

/// Which appearance the iOS app uses. Stored in the shared settings file
/// so it survives a backup round trip; the e-ink Android build keeps the
/// value but always draws light.
public enum Appearance: String, CaseIterable, Codable, Sendable {
    case system = "SYSTEM"
    case light = "LIGHT"
    case dark = "DARK"

    public var label: String {
        switch self {
        case .system: return "Match system"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

/// How precise the status-bar timer is.
public enum TimerDetail: String, CaseIterable, Codable, Sendable {
    case off = "OFF"
    case minutes = "MINUTES"
    case seconds = "SECONDS"

    public var label: String {
        switch self {
        case .off: return "Hidden"
        case .minutes: return "Minutes"
        case .seconds: return "Seconds"
        }
    }
}

/// Everything the game can do from a hardware keyboard (iPad, Magic
/// Keyboard, or the Android build's physical QWERTY).
public enum KeyAction: String, CaseIterable, Codable, Sendable {
    case left = "LEFT"
    case right = "RIGHT"
    case up = "UP"
    case down = "DOWN"
    case confirm = "CONFIRM"
    case cancel = "CANCEL"
    case draw = "DRAW"
    case toFoundation = "TO_FOUNDATION"
    case undo = "UNDO"
    case hint = "HINT"
    case autoComplete = "AUTO_COMPLETE"
    case newGame = "NEW_GAME"
    case restartDeal = "RESTART_DEAL"
    case menu = "MENU"
    case stats = "STATS"
    case fullRefresh = "FULL_REFRESH"

    public var label: String {
        switch self {
        case .left: return "Move left"
        case .right: return "Move right"
        case .up: return "Move up / extend run"
        case .down: return "Move down / shrink run"
        case .confirm: return "Select / drop"
        case .cancel: return "Cancel selection"
        case .draw: return "Draw from stock"
        case .toFoundation: return "Send to foundation"
        case .undo: return "Undo"
        case .hint: return "Hint"
        case .autoComplete: return "Auto-complete"
        case .newGame: return "New game"
        case .restartDeal: return "Restart deal"
        case .menu: return "Menu"
        case .stats: return "Statistics"
        case .fullRefresh: return "Redraw screen"
        }
    }
}

/// Maps normalized key names to actions. The names match the Android
/// build's (Android `KeyEvent` names minus the `KEYCODE_` prefix) so a
/// backup carries custom bindings across platforms unchanged.
public struct KeyBindings: Codable, Equatable, Sendable {
    public var bindings: [String: KeyAction]

    public init(bindings: [String: KeyAction]) {
        self.bindings = bindings
    }

    public func action(for keyName: String) -> KeyAction? {
        bindings[keyName.uppercased()]
    }

    public func keys(for action: KeyAction) -> [String] {
        bindings.filter { $0.value == action }.keys.sorted()
    }

    /// Bind `keyName` to `action`, taking the key from whichever action
    /// previously owned it.
    public func rebinding(_ action: KeyAction, to keyName: String) -> KeyBindings {
        var copy = bindings
        copy[keyName.uppercased()] = action
        return KeyBindings(bindings: copy)
    }

    public func clearing(_ action: KeyAction) -> KeyBindings {
        KeyBindings(bindings: bindings.filter { $0.value != action })
    }

    public static func defaults() -> KeyBindings {
        KeyBindings(bindings: [
            "DPAD_LEFT": .left, "DPAD_RIGHT": .right, "DPAD_UP": .up, "DPAD_DOWN": .down,
            "J": .left, "L": .right, "I": .up, "K": .down,
            "DPAD_CENTER": .confirm, "ENTER": .confirm, "X": .cancel,
            "SPACE": .draw, "D": .draw, "F": .toFoundation,
            "U": .undo, "Z": .undo, "H": .hint, "A": .autoComplete,
            "N": .newGame, "R": .restartDeal, "M": .menu, "S": .stats, "E": .fullRefresh,
        ])
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    /// Settings-format version, used for forward migrations. Files
    /// written before the field existed decode as 1.
    public var version: Int
    public var drawMode: DrawMode
    /// Kept for cross-platform compatibility with the e-ink Android
    /// build; on iOS it suppresses animations and adds a redraw button.
    public var eInkMode: Bool
    public var suitStyle: SuitStyle
    public var timerDetail: TimerDetail
    public var keyBindings: KeyBindings
    /// iOS: light / dark / follow the system.
    public var appearance: Appearance
    /// iOS: draw the game in the bottom half of the screen, for one-handed
    /// play on a tall phone.
    public var miniPlayer: Bool

    public static let currentVersion = 3

    public init(
        version: Int = 1,
        drawMode: DrawMode = .drawThree,
        eInkMode: Bool = false,
        suitStyle: SuitStyle = .inverted,
        timerDetail: TimerDetail = .minutes,
        keyBindings: KeyBindings = .defaults(),
        appearance: Appearance = .system,
        miniPlayer: Bool = false
    ) {
        self.version = version
        self.drawMode = drawMode
        self.eInkMode = eInkMode
        self.suitStyle = suitStyle
        self.timerDetail = timerDetail
        self.keyBindings = keyBindings
        self.appearance = appearance
        self.miniPlayer = miniPlayer
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        drawMode = try c.decodeIfPresent(DrawMode.self, forKey: .drawMode) ?? .drawThree
        eInkMode = try c.decodeIfPresent(Bool.self, forKey: .eInkMode) ?? false
        suitStyle = try c.decodeIfPresent(SuitStyle.self, forKey: .suitStyle) ?? .inverted
        timerDetail = try c.decodeIfPresent(TimerDetail.self, forKey: .timerDetail) ?? .minutes
        keyBindings = try c.decodeIfPresent(KeyBindings.self, forKey: .keyBindings) ?? .defaults()
        appearance = try c.decodeIfPresent(Appearance.self, forKey: .appearance) ?? .system
        miniPlayer = try c.decodeIfPresent(Bool.self, forKey: .miniPlayer) ?? false
    }
}

public enum AppSettingsCodec {

    public static func encode(_ settings: AppSettings) -> String {
        var stamped = settings
        stamped.version = AppSettings.currentVersion
        guard let data = try? JSONEncoder().encode(stamped),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// Falls back to defaults on corrupt input - the game must stay playable.
    public static func decode(_ text: String) -> AppSettings {
        guard let data = text.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return migrate(AppSettings())
        }
        return migrate(decoded)
    }

    /// Migrations move files still on an old default to the new default
    /// while preserving choices made after the default changed (their file
    /// carries the newer version number).
    /// - v1 -> v2: `outline` proved indistinguishable from solid glyphs on
    ///   1-bit e-ink panels; move to `inverted`.
    /// - v2 -> v3: the default draw mode changed to Draw 3.
    public static func migrate(_ settings: AppSettings) -> AppSettings {
        var result = settings
        if result.version < 2 && result.suitStyle == .outline {
            result.suitStyle = .inverted
        }
        if result.version < 3 && result.drawMode == .drawOne {
            result.drawMode = .drawThree
        }
        result.version = AppSettings.currentVersion
        return result
    }
}
