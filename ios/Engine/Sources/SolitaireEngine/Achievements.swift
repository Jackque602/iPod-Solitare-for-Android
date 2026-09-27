import Foundation

public enum AchievementId: String, CaseIterable, Codable, Sendable {
    case aceGrandTour = "ACE_GRAND_TOUR"
    case singlePass = "SINGLE_PASS"
    case kingsWest = "KINGS_WEST"
    case kingsEast = "KINGS_EAST"
    case kingsProcession = "KINGS_PROCESSION"

    public var title: String {
        switch self {
        case .aceGrandTour: return "Grand Tour"
        case .singlePass: return "Single Pass"
        case .kingsWest: return "Kings' Court: West"
        case .kingsEast: return "Kings' Court: East"
        case .kingsProcession: return "Kings' Procession"
        }
    }

    public var details: String {
        switch self {
        case .aceGrandTour:
            return "Across your wins, finish games with the four foundations arranged "
                + "in every one of the 24 possible suit orders."
        case .singlePass:
            return "Win a game without ever turning the waste back over into the stock."
        case .kingsWest:
            return "Win a deal in which all four kings stood face up in the four "
                + "leftmost columns at the same time."
        case .kingsEast:
            return "Win a deal in which all four kings stood face up in the four "
                + "rightmost columns at the same time."
        case .kingsProcession:
            return "Win a deal in which the four kings stood face up on alternating "
                + "columns (1-3-5-7) at the same time."
        }
    }
}

/// Persistent achievement progress. Lives inside `Statistics` so it is
/// saved and carried by gameplay-data backups automatically.
///
/// `unlocked` is stored keyed by the achievement's raw name to match the
/// JSON object Android writes for its enum-keyed map.
public struct AchievementsState: Codable, Equatable, Sendable {
    public private(set) var unlocked: [String: Int64]
    /// Foundation suit orders (e.g. "SHDC") seen across wins, of 24.
    public var aceConfigurationsSeen: Set<String>

    public static let aceConfigurationTotal = 24

    public init(unlocked: [String: Int64] = [:], aceConfigurationsSeen: Set<String> = []) {
        self.unlocked = unlocked
        self.aceConfigurationsSeen = aceConfigurationsSeen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        unlocked = try c.decodeIfPresent([String: Int64].self, forKey: .unlocked) ?? [:]
        aceConfigurationsSeen = try c.decodeIfPresent(Set<String>.self, forKey: .aceConfigurationsSeen) ?? []
    }

    public func isUnlocked(_ id: AchievementId) -> Bool { unlocked[id.rawValue] != nil }

    public func unlockedAt(_ id: AchievementId) -> Int64? { unlocked[id.rawValue] }

    public mutating func unlock(_ id: AchievementId, at timestampMillis: Int64) {
        guard unlocked[id.rawValue] == nil else { return }
        unlocked[id.rawValue] = timestampMillis
    }
}

public enum Achievements {

    public static let kingsWestColumns: Set<Int> = [0, 1, 2, 3]
    public static let kingsEastColumns: Set<Int> = [3, 4, 5, 6]
    public static let kingsProcessionColumns: Set<Int> = [0, 2, 4, 6]

    /// Tableau columns currently holding a face-up king.
    public static func faceUpKingColumns(_ state: GameState) -> Set<Int> {
        Set((0...6).filter { col in
            state.tableau[col].contains { $0.faceUp && $0.rank == .king }
        })
    }

    /// King-arrangement achievements satisfied by this exact position. Set
    /// equality with a four-column pattern requires all four kings to be
    /// face up on the tableau, one in each pattern column.
    public static func kingPatterns(at state: GameState) -> Set<AchievementId> {
        let columns = faceUpKingColumns(state)
        var out: Set<AchievementId> = []
        if columns == kingsWestColumns { out.insert(.kingsWest) }
        if columns == kingsEastColumns { out.insert(.kingsEast) }
        if columns == kingsProcessionColumns { out.insert(.kingsProcession) }
        return out
    }

    /// King patterns visible at ANY point along the deal: the initial
    /// layout and every position reached by `moves`. Undo trims the move
    /// log, so an arrangement that was undone stops counting - the result
    /// is a pure function of the surviving moves, which also makes
    /// save/restore reproduce it exactly.
    public static func kingPatternsSeen(
        seed: Int64, drawMode: DrawMode, moves: [Move]
    ) -> Set<AchievementId> {
        var state = Dealer.deal(seed: seed, drawMode: drawMode)
        var seen = kingPatterns(at: state)
        for move in moves {
            guard let result = Klondike.apply(state, move) else { break }
            state = result.state
            seen.formUnion(kingPatterns(at: state))
        }
        return seen
    }

    public static func usedRecycle(_ moves: [Move]) -> Bool {
        moves.contains(.recycle)
    }

    /// Foundation suit order of a won game, e.g. "SHDC"; nil before the win.
    public static func foundationConfiguration(_ state: GameState) -> String? {
        guard state.isWon else { return nil }
        return state.foundations.compactMap { $0.first.map { String($0.suit.letter) } }.joined()
    }

    /// All 24 possible foundation suit orders in a stable display order:
    /// grouped by the leading suit (S, H, D, C), then by the remaining
    /// suits in that same order. The Grand Tour progress view renders
    /// exactly this list.
    public static func allFoundationConfigurations() -> [String] {
        let suits: [Character] = ["S", "H", "D", "C"]
        var out: [String] = []
        for a in suits {
            for b in suits where b != a {
                for c in suits where c != a && c != b {
                    for d in suits where d != a && d != b && d != c {
                        out.append(String([a, b, c, d]))
                    }
                }
            }
        }
        return out
    }
}
