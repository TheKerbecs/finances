import Foundation

public struct YearReport: Equatable, Sendable {
    public var year: Int
    public var income: Decimal, spent: Decimal, invested: Decimal
    public var left: Decimal { income - spent - invested }
    public var savingsRate: Decimal?
    public var expenses: [CategoryStat]
    public var incomes: [CategoryStat]
    public var months: [MonthSummary]
}

/// Calendar-year totals: recorded money, per-category breakdown and the 12 month summaries.
public func yearReport(_ d: FinanceData, year: Int) -> YearReport {
    let from = YearMonth(year: year, month: 1), to = YearMonth(year: year, month: 12)
    let c = cashFlow(d, from: from, to: to)
    let spent = c.fixed + c.flexible
    return YearReport(
        year: year, income: c.income, spent: spent, invested: c.invested,
        savingsRate: c.income > 0 ? roundTo((c.income - spent) / c.income * 100, 1) : nil,
        expenses: categoryStats(d, from: from, to: to, kind: .expense),
        incomes: categoryStats(d, from: from, to: to, kind: .income),
        months: (1...12).map { monthSummary(d, YearMonth(year: year, month: $0)) })
}

/// Years that have any entry, newest first, always including the current year.
public func reportYears(_ d: FinanceData, today: Day) -> [Int] {
    var years = Set(d.transactions.map { $0.date.year })
    years.formUnion(d.trades.map { $0.date.year })
    years.insert(today.year)
    return years.sorted(by: >)
}

private func csvField(_ s: String) -> String {
    s.contains(",") || s.contains("\"") || s.contains("\n")
        ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        : s
}

/// Transactions as CSV (date, kind, category, payee, amount, account, holding, note), oldest first.
public func transactionsCSV(_ txs: [Transaction], in d: FinanceData) -> String {
    var lines = ["date,kind,category,payee,amount,account,holding,note"]
    let main = d.accounts.first { $0.isMain }?.id
    for t in txs.sorted(by: { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }) {
        let account = d.account(t.accountId ?? main)?.name ?? ""
        let holding = d.holding(t.holdingId)?.name ?? ""
        let fields = [t.date.description, t.kind.rawValue, d.category(t.categoryId)?.name ?? "",
                      t.payee ?? "", NSDecimalNumber(decimal: t.amount).stringValue, account, holding, t.note ?? ""]
        lines.append(fields.map(csvField).joined(separator: ","))
    }
    return lines.joined(separator: "\n") + "\n"
}
