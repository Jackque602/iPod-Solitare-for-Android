import XCTest
@testable import SolitaireEngine

/// Shorthands mirroring the Android engine's test helpers.
enum Fixtures {

    static func state(
        stock: [Card] = [],
        waste: [Card] = [],
        foundations: [[Card]] = Array(repeating: [], count: 4),
        tableau: [[Card]] = Array(repeating: [], count: 7),
        drawMode: DrawMode = .drawOne
    ) -> GameState {
        GameState(
            seed: 0,
            drawMode: drawMode,
            stock: stock,
            waste: waste,
            foundations: foundations,
            tableau: tableau
        )
    }

    /// The four full king-to-ace alternating runs used to build winnable
    /// states.
    static let fullDeckRuns: [[Card]] = [
        .pile("KS QH JS TH 9S 8H 7S 6H 5S 4H 3S 2H AS"),
        .pile("KH QS JH TS 9H 8S 7H 6S 5H 4S 3H 2S AH"),
        .pile("KD QC JD TC 9D 8C 7D 6C 5D 4C 3D 2C AD"),
        .pile("KC QD JC TD 9C 8D 7C 6D 5C 4D 3C 2D AC"),
    ]

    /// A full 52-card position with every card face up in four valid
    /// alternating-color runs, which makes auto-complete available and the
    /// game winnable in exactly 52 moves. `columns` chooses where the runs
    /// sit; `runOrder` permutes which run goes where (controlling the
    /// final foundation order).
    static func allFaceUpFullDeck(
        columns: [Int] = [0, 1, 2, 3],
        runOrder: [Int] = [0, 1, 2, 3]
    ) -> GameState {
        precondition(columns.count == 4 && Set(columns).count == 4)
        precondition(Set(runOrder) == Set(0...3))
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        for (i, column) in columns.enumerated() {
            tableau[column] = fullDeckRuns[runOrder[i]]
        }
        return state(tableau: tableau)
    }
}

extension GameState {
    /// Compact "code code code" rendering used by the assertions.
    func tableauCodes() -> [String] { tableau.map(\.codes) }
}
