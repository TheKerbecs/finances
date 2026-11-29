import Foundation
import FinanceCore

func runReportChecks() {
    var d = FinanceData.defaults()
    let salary = d.categories.first { $0.name == "Salary" }!.id
    let groceries = d.categories.first { $0.name == "Groceries" }!.id
    let rent = d.categories.first { $0.name == "Rent" }!.id
    let h = Holding(name: "MSCI", ticker: "EUNL.DE")
    d.holdings = [h]
    d.transactions = [
        Transaction(date: day("2026-01-01"), amount: 3000, kind: .income, categoryId: salary),
        Transaction(date: day("2026-01-03"), amount: 900, kind: .expense, categoryId: rent),
        Transaction(date: day("2026-02-01"), amount: 3000, kind: .income, categoryId: salary),
        Transaction(date: day("2026-02-10"), amount: 120, kind: .expense, categoryId: groceries, payee: "Rewe, Markt"),
        Transaction(date: day("2025-12-01"), amount: 999, kind: .income, categoryId: salary),   // other year
    ]
    d.trades = [Trade(holdingId: h.id, date: day("2026-03-01"), side: .buy, amount: 200, units: 2, pricePerUnit: 100)]

    let r = yearReport(d, year: 2026)
    precondition(r.income == 6000 && r.spent == 1020 && r.invested == 200)
    precondition(r.left == 6000 - 1020 - 200)
    precondition(r.savingsRate == roundTo((6000 - 1020) / 6000 * 100, 1))
    precondition(r.months.count == 12 && r.months[0].income == 3000 && r.months[1].spent == 120)
    precondition(r.expenses.map(\.name) == ["Rent", "Groceries"])
    precondition(r.incomes.map(\.name) == ["Salary"])
    precondition(reportYears(d, today: day("2026-11-29")) == [2026, 2025])

    // CSV: header, oldest first, comma in payee quoted, dot decimal
    let csv = transactionsCSV(d.transactions, in: d)
    let lines = csv.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    precondition(lines[0] == "date,kind,category,payee,amount,account,holding,note")
    precondition(lines[1].hasPrefix("2025-12-01,income,Salary,,999,,,"))
    precondition(lines.contains { $0.contains("\"Rewe, Markt\"") && $0.contains(",120,") })
    precondition(csv.hasSuffix("\n"))
}
