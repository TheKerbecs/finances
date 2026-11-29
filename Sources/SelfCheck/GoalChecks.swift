import Foundation
import FinanceCore

func runGoalChecks() {
    var d = FinanceData.defaults()
    let salary = d.categories.first { $0.kind == .income }!.id
    let groceries = d.categories.first { $0.name == "Groceries" }!.id
    let today = day("2026-11-29")

    // manual goal
    d.goals = [Goal(name: "Vacation", target: 2000, saved: 500)]
    var s = goalStatuses(d, today: today)[0]
    precondition(s.saved == 500 && s.remaining == 1500 && s.fraction == 0.25 && !s.done)
    precondition(s.perMonth == nil && s.monthsAtPace == nil)   // no history yet

    // deadline: 4 months including this one (Nov..Feb) → 1500 / 4
    d.goals[0].deadline = day("2027-02-28")
    s = goalStatuses(d, today: today)[0]
    precondition(s.perMonth == 375 && s.monthsAtPace == nil)

    // reached
    d.goals[0].saved = 2500
    s = goalStatuses(d, today: today)[0]
    precondition(s.done && s.remaining == 0 && s.fraction == 1 && s.perMonth == nil)

    // linked goal follows the account balance
    let bank = Account(name: "Savings", isMain: false, paysInvesting: false,
                       checkins: [Checkin(date: day("2026-11-01"), balance: 800)])
    d.accounts = [bank]
    d.goals = [Goal(name: "Emergency fund", target: 5000, accountId: bank.id)]
    d.transactions = [Transaction(date: day("2026-11-10"), amount: 100, kind: .expense, categoryId: groceries, accountId: bank.id)]
    s = goalStatuses(d, today: today)[0]
    precondition(s.saved == 700 && s.remaining == 4300)

    // pace: 6 completed months with 500 left each → 4300 / 500 = 8.6 → 9 months
    for i in 1...6 {
        let m = YearMonth(year: 2026, month: 11 - i)
        d.transactions.append(Transaction(date: Day(year: m.year, month: m.month, day: 1), amount: 2000, kind: .income, categoryId: salary))
        d.transactions.append(Transaction(date: Day(year: m.year, month: m.month, day: 2), amount: 1500, kind: .expense, categoryId: groceries))
    }
    precondition(savingsPace(d, today: today) == 500)
    s = goalStatuses(d, today: today)[0]
    precondition(s.monthsAtPace == 9 && s.perMonth == nil)
}
