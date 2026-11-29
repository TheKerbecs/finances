import Foundation
import FinanceCore

func runBudgetChecks() {
    // data saved before budgets existed still loads
    let old = #"{"version":1,"categories":[],"transactions":[],"holdings":[],"trades":[],"rules":[]}"#
    let decoded = try! JSONDecoder().decode(FinanceData.self, from: Data(old.utf8))
    precondition(decoded.budgets.isEmpty && decoded.goals.isEmpty)

    var d = FinanceData.defaults()
    let groceries = d.categories.first { $0.name == "Groceries" }!.id
    let eatingOut = d.categories.first { $0.name == "Eating out" }!.id
    let leisure = d.categories.first { $0.name == "Leisure" }!.id
    let salary = d.categories.first { $0.kind == .income }!.id
    let m = YearMonth(year: 2026, month: 11)
    d.transactions = [
        Transaction(date: day("2026-11-05"), amount: 120, kind: .expense, categoryId: groceries),
        Transaction(date: day("2026-11-18"), amount: 80, kind: .expense, categoryId: groceries),
        Transaction(date: day("2026-11-10"), amount: 60, kind: .expense, categoryId: eatingOut),
        Transaction(date: day("2026-10-10"), amount: 500, kind: .expense, categoryId: groceries),   // other month
        Transaction(date: day("2026-11-01"), amount: 3000, kind: .income, categoryId: salary),
    ]

    setBudget(groceries, monthly: 250, &d)
    setBudget(eatingOut, monthly: 100, &d)
    setBudget(leisure, monthly: 50, &d)
    setBudget(salary, monthly: 100, &d)   // income category: ignored
    precondition(d.budgets.count == 4)

    let s = budgetStatuses(d, m)
    precondition(s.count == 3)
    // fullest first: groceries 200/250 = 0.8, eating out 60/100 = 0.6, leisure 0/50
    precondition(s.map(\.name) == ["Groceries", "Eating out", "Leisure"])
    precondition(s[0].spent == 200 && s[0].left == 50 && !s[0].over)
    precondition(s[2].spent == 0 && s[2].left == 50)

    // over the limit
    setBudget(eatingOut, monthly: 50, &d)
    let over = budgetStatuses(d, m).first { $0.id == eatingOut }!
    precondition(over.over && over.left == -10 && over.fraction > 1)

    // clearing
    setBudget(eatingOut, monthly: nil, &d)
    setBudget(leisure, monthly: 0, &d)
    precondition(budgetStatuses(d, m).map(\.name) == ["Groceries"])

    // deleting a category removes its budget
    setBudget(groceries, monthly: 250, &d)
    deleteCategory(groceries, moveTo: leisure, &d)
    precondition(d.budgets.allSatisfy { $0.categoryId != groceries })
}
