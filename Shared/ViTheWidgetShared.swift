import Foundation
import WidgetKit

struct ViTheWidgetCard: Codable, Hashable {
    let bank: String
    let last4: String
    let amount: Int
    let dueText: String
    let dueIn: Int
}

struct ViTheWidgetSnapshot: Codable, Hashable {
    let updatedAt: Date
    let totalDebt: Int
    let totalRemaining: Int
    let pendingCount: Int
    let totalCards: Int
    let hideAmounts: Bool
    let upcoming: [ViTheWidgetCard]

    static let empty = ViTheWidgetSnapshot(
        updatedAt: Date(),
        totalDebt: 0,
        totalRemaining: 0,
        pendingCount: 0,
        totalCards: 0,
        hideAmounts: false,
        upcoming: []
    )
}

enum ViTheWidgetShared {
    static let appGroup = "group.sadas.tarikuzunn.com"
    static let snapshotKey = "widget.snapshot.v6"
    static let pageKey = "widget.medium.page.v2"
    static let mediumPageSize = 2

    static func read() -> ViTheWidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(ViTheWidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }

    static func write(from object: [String: Any]) {
        let snapshot = makeSnapshot(from: object)
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
        let pageCount = max(1, Int(ceil(Double(snapshot.upcoming.count) / Double(mediumPageSize))))
        let currentPage = max(0, defaults.integer(forKey: pageKey))
        if currentPage >= pageCount {
            defaults.set(max(0, pageCount - 1), forKey: pageKey)
        }
        defaults.synchronize()
        WidgetCenter.shared.reloadTimelines(ofKind: "ViTheSummaryWidgetV6")
    }


    static func readMediumPage() -> Int {
        guard let defaults = UserDefaults(suiteName: appGroup) else { return 0 }
        return max(0, defaults.integer(forKey: pageKey))
    }

    static func setMediumPage(_ page: Int) {
        guard let defaults = UserDefaults(suiteName: appGroup) else { return }
        let snapshot = read()
        let pageCount = max(1, Int(ceil(Double(snapshot.upcoming.count) / Double(mediumPageSize))))
        let clamped = min(max(0, page), pageCount - 1)
        defaults.set(clamped, forKey: pageKey)
        defaults.synchronize()
        WidgetCenter.shared.reloadTimelines(ofKind: "ViTheSummaryWidgetV6")
    }

    static func shiftMediumPage(by delta: Int) {
        let current = readMediumPage()
        setMediumPage(current + delta)
    }

    private static func makeSnapshot(from object: [String: Any], now: Date = Date()) -> ViTheWidgetSnapshot {
        let cards = object["cards"] as? [[String: Any]] ?? []
        let totalDebt = cards.reduce(0) { $0 + int($1["debt"]) }
        var pending: [ViTheWidgetCard] = []

        for card in cards {
            let cycleDebt = max(0, int(card["cycleDebt"]))
            let payments = card["payments"] as? [[String: Any]] ?? []
            let paid = payments.reduce(0) { $0 + max(0, int($1["amount"])) }
            let remaining = max(0, cycleDebt - paid)

            guard remaining > 0, cycleDebt > 0 else { continue }
            let statement = cycleStatement(card: card, now: now)
            let statementIn = daysUntil(statement, now: now)
            let completed = (card["lastCycleCompleted"] as? Bool) == true
            let waiting = completed && statementIn > 0
            guard !waiting, statementIn <= 0 else { continue }

            let due = Calendar.current.date(byAdding: .day, value: graceDays(card), to: statement) ?? statement
            let dueIn = daysUntil(due, now: now)
            let bank = string(card["bank"], fallback: "Thẻ")
            let last4 = string(card["last4"], fallback: "••••")
            let amount = remaining
            let dueText = dueLabel(dueIn: dueIn, due: due)
            pending.append(.init(bank: bank, last4: last4, amount: amount, dueText: dueText, dueIn: dueIn))
        }

        pending.sort {
            if $0.dueIn != $1.dueIn { return $0.dueIn < $1.dueIn }
            if $0.amount != $1.amount { return $0.amount > $1.amount }
            return $0.bank.localizedStandardCompare($1.bank) == .orderedAscending
        }

        // "Còn phải đáo" always reflects ALL currently pending cards,
        // independent of how many rows a particular widget size can display.
        let allPendingTotal = pending.reduce(0) { $0 + $1.amount }

        let settings = object["settings"] as? [String: Any] ?? [:]
        let hideAmounts = (settings["hideAmounts"] as? Bool) == true

        return ViTheWidgetSnapshot(
            updatedAt: Date(),
            totalDebt: totalDebt,
            totalRemaining: allPendingTotal,
            pendingCount: pending.count,
            totalCards: cards.count,
            hideAmounts: hideAmounts,
            upcoming: pending
        )
    }

    private static func int(_ value: Any?) -> Int {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        if let value = value as? String { return Int(value) ?? 0 }
        return 0
    }

    private static func string(_ value: Any?, fallback: String) -> String {
        let result = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return result.isEmpty ? fallback : result
    }

    private static func cycleStatement(card: [String: Any], now: Date) -> Date {
        let calendar = Calendar.current
        if let iso = card["cycleStatementDate"] as? String {
            let comps = iso.split(separator: "-").compactMap { Int($0) }
            if comps.count == 3,
               let date = calendar.date(from: DateComponents(year: comps[0], month: comps[1], day: comps[2])) {
                return date
            }
        }

        let day = min(31, max(1, int(card["statementDay"])))
        let current = calendar.dateComponents([.year, .month], from: now)
        let year = current.year ?? 2000
        let month = current.month ?? 1
        let days = calendar.range(of: .day, in: .month, for: now)?.count ?? 28
        return calendar.date(from: DateComponents(year: year, month: month, day: min(day, days))) ?? now
    }

    private static func graceDays(_ card: [String: Any]) -> Int {
        let explicit = int(card["graceDays"])
        if explicit > 0 { return min(60, explicit) }

        let bank = string(card["bank"], fallback: "").folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).lowercased()
        let presets: [([String], Int)] = [
            (["vib family", "family link", "vib cash", "cash back"], 25),
            (["cake", "techcombank", "tcb signature", "ncb", "acb"], 25),
            (["uob", "lazada"], 17),
            (["tpbank", "evo", "vpbank", "diamond"], 15),
            (["bvbank", "ban viet", "ban viet", "digimi", "shinhan", "supreme"], 25)
        ]
        for (keys, days) in presets where keys.contains(where: bank.contains) { return days }
        return 15
    }

    private static func daysUntil(_ date: Date, now: Date) -> Int {
        let calendar = Calendar.current
        let a = calendar.startOfDay(for: now)
        let b = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    private static func dueLabel(dueIn: Int, due: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "dd/MM"
        if dueIn < 0 { return "Quá hạn \(-dueIn) ngày · \(formatter.string(from: due))" }
        if dueIn == 0 { return "Hạn hôm nay · \(formatter.string(from: due))" }
        return "Còn \(dueIn) ngày · hạn \(formatter.string(from: due))"
    }
}
