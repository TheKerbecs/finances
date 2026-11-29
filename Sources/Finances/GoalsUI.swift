import SwiftUI
import FinanceCore

struct GoalIcon: View {
    var size: CGFloat = 34
    var body: some View {
        Image(systemName: "target")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(SeriesColor.invested)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(SeriesColor.invested.opacity(0.16)))
    }
}

/// Overview card: savings goals with progress and what it takes to reach them.
struct GoalsCard: View {
    @Environment(AppModel.self) private var model
    @Local private var adding = false
    @Local private var editing: Goal?
    @Local private var deleting: Goal?

    var body: some View {
        let statuses = goalStatuses(model.data, today: .today())
        Card(title: "Goals", link: "Add", icon: "plus", action: { adding = true }) {
            if statuses.isEmpty {
                Text("Save for something bigger: an emergency fund, a vacation, a new GPU. Track it by hand or link an account.")
                    .font(.system(size: 13)).foregroundStyle(Theme.secondary)
            }
            VStack(spacing: 14) {
                ForEach(statuses) { s in
                    VStack(spacing: 7) {
                        HStack(spacing: 12) {
                            GoalIcon(size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                                Text(subtitle(s)).font(.system(size: 11)).foregroundStyle(Theme.secondary).monospacedDigit()
                            }
                            Spacer(minLength: 8)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(euro(s.saved ?? 0)) of \(euro(s.target))")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(Theme.text).monospacedDigit()
                                if s.done {
                                    Text("Reached").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.gain)
                                }
                            }
                        }
                        ProgressTrack(fraction: s.fraction, color: s.done ? Theme.gain : SeriesColor.invested)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { editing = model.data.goals.first { $0.id == s.id } }
                    .contextMenu {
                        Button("Edit…") { editing = model.data.goals.first { $0.id == s.id } }
                        Button("Delete…", role: .destructive) { deleting = model.data.goals.first { $0.id == s.id } }
                    }
                    .help("Edit this goal")
                }
            }
        }
        .sheet(isPresented: $adding) { GoalSheet().environment(model) }
        .sheet(item: $editing) { g in GoalSheet(editing: g).environment(model) }
        .confirmationDialog("Delete \(deleting?.name ?? "")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Delete goal", role: .destructive) {
                let id = deleting?.id
                model.update { $0.goals.removeAll { $0.id == id } }
                deleting = nil
            }
        } message: { Text("The money itself stays where it is.") }
    }

    private func subtitle(_ s: GoalStatus) -> String {
        if s.done { return "Target reached" }
        if let perMonth = s.perMonth, let deadline = s.deadline {
            return "\(euro(perMonth)) a month until \(deadline.date().formatted(.dateTime.month(.abbreviated).year()))"
        }
        if let months = s.monthsAtPace { return "≈ \(months) \(months == 1 ? "month" : "months") at your pace" }
        if s.deadline != nil { return "Deadline passed" }
        return "\(euro(s.remaining)) to go"
    }
}

/// Add or edit a goal: name, target, tracked by hand or by an account's balance, optional target date.
struct GoalSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var editing: Goal?

    @Local private var name = ""
    @Local private var targetText = ""
    @Local private var accountId: UUID?
    @Local private var savedText = ""
    @Local private var hasDeadline = false
    @Local private var deadline = Day.today()
    @Local private var loaded = false
    @Local private var confirmDelete = false
    @FocusState private var nameFocused: Bool

    init(editing: Goal? = nil) { self.editing = editing }

    private var target: Decimal? { parseAmount(targetText) }
    private var saved: Decimal? { parseAmount(savedText) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(editing == nil ? "New goal" : "Edit goal").font(.system(size: 18, weight: .bold)).foregroundStyle(Theme.text)
            Field(label: "Name") {
                TextField("", text: $name, prompt: Text("e.g. Emergency fund").foregroundColor(Theme.tertiary)).inputStyle()
                    .focused($nameFocused)
            }
            Field(label: "Target") {
                TextField("", text: $targetText, prompt: Text("€").foregroundColor(Theme.tertiary)).inputStyle()
            }
            Field(label: "Track via") {
                InputMenu(options: [("Enter by hand", UUID?.none)] + model.data.accounts.map { ($0.name, Optional($0.id)) }, selection: $accountId)
            }
            if accountId == nil {
                Field(label: "Saved so far") {
                    TextField("", text: $savedText, prompt: Text("€").foregroundColor(Theme.tertiary)).inputStyle()
                }
            } else {
                Text("Progress follows this account's balance.")
                    .font(.system(size: 12)).foregroundStyle(Theme.secondary)
            }
            Toggle("Target date", isOn: $hasDeadline)
                .toggleStyle(.switch).controlSize(.small)
                .font(.system(size: 13)).foregroundStyle(Theme.text)
            if hasDeadline {
                Field(label: "Reached by") { DateInput(day: $deadline) }.frame(width: 160)
                if let target, let months = monthsLeft, months > 0 {
                    let savedNow = accountId != nil ? (goalStatuses(model.data, today: .today()).first { $0.id == editing?.id }?.saved ?? 0) : (saved ?? 0)
                    let perMonth = roundTo(max(0, target - savedNow) / Decimal(months), 2)
                    Text("\(euro(perMonth)) a month from now on.")
                        .font(.system(size: 12)).foregroundStyle(Theme.secondary).monospacedDigit()
                }
            }
            HStack {
                if editing != nil { Button("Delete") { confirmDelete = true }.buttonStyle(SecondaryButton(destructive: true)) }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.buttonStyle(SecondaryButton()).keyboardShortcut(.cancelAction)
                Button(editing == nil ? "Add goal" : "Save") { save() }
                    .buttonStyle(PrimaryButton())
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || target == nil || target! <= 0 || (accountId == nil && saved == nil))
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let g = editing {
                name = g.name; targetText = plain(g.target); accountId = g.accountId
                savedText = g.saved > 0 ? plain(g.saved) : ""
                hasDeadline = g.deadline != nil; deadline = g.deadline ?? Day.today()
            } else {
                deadline = Day.today().adding(days: 180)
            }
            nameFocused = true
        }
        .confirmationDialog("Delete this goal?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                let id = editing?.id
                model.update { $0.goals.removeAll { $0.id == id } }
                dismiss()
            }
        }
        .sheetStyle()
    }

    private var monthsLeft: Int? {
        let today = Day.today()
        let m = (deadline.year - today.year) * 12 + deadline.month - today.month + 1
        return m > 0 ? m : nil
    }

    private func save() {
        guard let target, target > 0 else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        var g = editing ?? Goal(name: trimmed, target: target)
        g.name = trimmed; g.target = target; g.accountId = accountId
        g.saved = accountId == nil ? (saved ?? 0) : 0
        g.deadline = hasDeadline ? deadline : nil
        model.update { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) { d.goals[i] = g } else { d.goals.append(g) }
        }
        dismiss()
    }
}
