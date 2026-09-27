import Foundation
import SolitaireEngine

/// Money rendered the way the game shows it: "-$52", "$0", "$208".
public func moneyText(_ value: Int64) -> String {
    value < 0 ? "-$\(-value)" : "$\(value)"
}

public func moneyText(_ value: Int) -> String { moneyText(Int64(value)) }

/// Signed per-deal score: "+$208", "-$52".
public func signedMoneyText(_ value: Int) -> String {
    value < 0 ? "-$\(-value)" : "+$\(value)"
}

public func durationText(_ totalSeconds: Int64) -> String {
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60
    return hours > 0
        ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
        : String(format: "%d:%02d", minutes, seconds)
}

public func timerText(_ elapsed: Int64, detail: TimerDetail) -> String {
    switch detail {
    case .off: return ""
    case .minutes: return "\(elapsed / 60) min"
    case .seconds: return String(format: "%d:%02d", elapsed / 60, elapsed % 60)
    }
}
