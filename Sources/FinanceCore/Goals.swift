import Foundation

public struct GoalStatus: Identifiable, Equatable, Sendable {
    public var id: UUID   // goal id
    public var name: String
    public var target: Decimal
    public var saved: Decimal?
    public var deadline: Day?
    public var remaining: Decimal { max(0, target - (saved ?? 0)) }
    public var done: Bool { (saved ?? 0) >= target }
    public var fraction: Double {
        guard target > 0, let saved else { return 0 }
        return min(1, max(0, NSDecimalNumber(decimal: saved / target).doubleValue))
    }
    /// With a deadline: what to put aside each month, starting this one.
    public var perMonth: Decimal?
    /// Without a deadline: months to go at the recent savings pace, nil when nothing is saved per month.
    public var monthsAtPace: Int?
}

/// Average monthly "left" (income minus spending and investing) over the 6 completed months before this one.
public func savingsPace(_ d: FinanceData, today: Day) -> Decimal {
    var m = today.yearMonth.previous
    var total: Decimal = 0
    for _ in 0..<6 {
        total += monthSummary(d, m).left
        m = m.previous
    }
    return total / 6
}

public func goalStatuses(_ d: FinanceData, today: Day) -> [GoalStatus] {
    let pace = savingsPace(d, today: today)
    return d.goals.map { g in
        let saved = g.accountId.flatMap { id in d.account(id).flatMap { expectedBalance(d, $0, at: today) } } ?? g.saved
        var s = GoalStatus(id: g.id, name: g.name, target: g.target, saved: saved, deadline: g.deadline)
        if let deadline = g.deadline {
            let months = (deadline.year - today.year) * 12 + deadline.month - today.month + 1
            if months > 0, s.remaining > 0 { s.perMonth = roundTo(s.remaining / Decimal(months), 2) }
        } else if pace > 0, s.remaining > 0 {
            s.monthsAtPace = Int(ceil(NSDecimalNumber(decimal: s.remaining / pace).doubleValue))
        }
        return s
    }
}
