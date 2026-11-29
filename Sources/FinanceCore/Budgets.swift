import Foundation

public struct BudgetStatus: Identifiable, Equatable, Sendable {
    public var id: UUID   // categoryId
    public var name: String
    public var limit: Decimal
    public var spent: Decimal
    public var left: Decimal { limit - spent }
    public var over: Bool { spent > limit }
    public var fraction: Double { limit > 0 ? NSDecimalNumber(decimal: spent / limit).doubleValue : 0 }
}

/// Budgets with this month's recorded spending, fullest first.
public func budgetStatuses(_ d: FinanceData, _ m: YearMonth) -> [BudgetStatus] {
    let stats = categoryStats(d, m, kind: .expense)
    return d.budgets.compactMap { b -> BudgetStatus? in
        guard let c = d.category(b.categoryId), c.kind == .expense, b.monthly > 0 else { return nil }
        let spent = stats.first { $0.id == b.categoryId }?.total ?? 0
        return BudgetStatus(id: b.categoryId, name: c.name, limit: b.monthly, spent: spent)
    }.sorted { ($0.fraction, $1.name) > ($1.fraction, $0.name) }
}

/// Sets or clears (nil / zero) a category's monthly budget.
public func setBudget(_ categoryId: UUID, monthly: Decimal?, _ d: inout FinanceData) {
    d.budgets.removeAll { $0.categoryId == categoryId }
    if let monthly, monthly > 0 { d.budgets.append(Budget(categoryId: categoryId, monthly: monthly)) }
}
