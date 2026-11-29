import SwiftUI
import FinanceCore

/// Overview card: this month's spending against the limits set in Settings.
struct BudgetsCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let statuses = budgetStatuses(model.data, model.month)
        Card(title: "Budgets", link: "Edit", icon: "slider.horizontal.3", action: { model.section = .settings }) {
            if statuses.isEmpty {
                Text("Set monthly limits for your categories in Settings to see how this month is going.")
                    .font(.system(size: 13)).foregroundStyle(Theme.secondary)
            }
            VStack(spacing: 14) {
                ForEach(statuses) { s in
                    let color = s.over ? Theme.loss : model.data.color(ofCategory: s.id)
                    Button {
                        model.filter.categoryId = s.id
                        model.section = .transactions
                    } label: {
                        HStack(spacing: 12) {
                            CategoryIcon(name: s.name, color: model.data.color(ofCategory: s.id), size: 30)
                            VStack(spacing: 7) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(s.name).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text)
                                    Spacer()
                                    Text("\(euro(s.spent)) of \(euro(s.limit))")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(Theme.text).monospacedDigit()
                                }
                                ProgressTrack(fraction: s.fraction, color: color)
                                HStack {
                                    Text(s.over ? "\(euro(-s.left)) over" : "\(euro(s.left)) left")
                                        .font(.system(size: 11, weight: s.over ? .semibold : .regular))
                                        .foregroundStyle(s.over ? Theme.loss : Theme.secondary)
                                    Spacer()
                                }
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Show these entries")
                }
            }
        }
    }
}

/// Settings card: a monthly limit per expense category; empty clears it.
struct BudgetsSettingsCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(title: "Budgets") {
            Text("A monthly limit per category. Overview shows how much of it is used; empty means no limit.")
                .font(.system(size: 12)).foregroundStyle(Theme.secondary)
            VStack(spacing: 2) {
                ForEach(model.categories(.expense)) { c in
                    HStack(spacing: 12) {
                        CategoryIcon(name: c.name, color: model.data.color(ofCategory: c.id), size: 28)
                        Text(c.name).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text)
                        Spacer()
                        BudgetField(categoryId: c.id)
                            .frame(width: 130)
                    }
                    .hoverRow()
                }
            }
        }
    }
}

/// Saves on Return or when focus leaves; empty or 0 removes the budget.
private struct BudgetField: View {
    @Environment(AppModel.self) private var model
    var categoryId: UUID
    @Local private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("No limit", text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 13)).monospacedDigit()
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.raised))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.border))
            .focused($focused)
            .onAppear { text = model.data.budgets.first { $0.categoryId == categoryId }.map { plain($0.monthly) } ?? "" }
            .onSubmit(commit)
            .onChange(of: focused) { _, f in if !f { commit() } }
    }

    private func commit() {
        let t = text.trimmingCharacters(in: .whitespaces)
        let amount = t.isEmpty ? nil : parseAmount(t)
        if !t.isEmpty && amount == nil {
            text = model.data.budgets.first { $0.categoryId == categoryId }.map { plain($0.monthly) } ?? ""
            return
        }
        model.update { setBudget(categoryId, monthly: amount, &$0) }
        text = amount.map { plain($0) } ?? ""
    }
}
