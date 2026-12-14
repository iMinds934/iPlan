
//  CustomizeRingsSheet.swift
//  Step D – Sheet "Customize Rings" (si apre dal bottone in basso a destra della Home)
//
//  Versione 3: sezione Name per rinominare la materia, tutto centrato,
//  sheet che si apre a metà schermo.
//  Le modifiche restano in bozza finché non premi "Save Changes".
//  Le materie congelate si possono vedere ma non modificare.
//

import SwiftUI
import SwiftData

struct CustomizeRingsSheet: View {
    let subjects: [Subject]
    var metric: HomeRingMetric = .overall

    @Environment(\.dismiss) private var dismiss
    @State private var selectedIndex = 0
    @State private var drafts: [Draft]
    @State private var showAllIcons = false
    @FocusState private var isNameFocused: Bool

    struct Draft: Equatable {
        var name: String
        var iconName: String
        var colorHex: Int

        var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    init(subjects: [Subject], metric: HomeRingMetric = .overall) {
        self.subjects = subjects
        self.metric = metric
        _drafts = State(initialValue: subjects.map {
            Draft(name: $0.name, iconName: $0.iconName, colorHex: $0.colorHex)
        })
    }

    // MARK: Dati derivati

    private var isValidSelection: Bool {
        subjects.indices.contains(selectedIndex) && drafts.indices.contains(selectedIndex)
    }

    private var isLocked: Bool {
        !isValidSelection || subjects[selectedIndex].isFrozen
    }

    private func isChanged(_ i: Int) -> Bool {
        guard drafts.indices.contains(i), !subjects[i].isFrozen else { return false }
        let draft = drafts[i]
        return draft.cleanName != subjects[i].name
            || draft.iconName != subjects[i].iconName
            || draft.colorHex != subjects[i].colorHex
    }

    /// Si salva solo se c'è almeno una modifica e nessun nome è vuoto.
    private var canSave: Bool {
        let hasChanges = subjects.indices.contains(where: { isChanged($0) })
        let namesAreValid = drafts.allSatisfy { !$0.cleanName.isEmpty }
        return hasChanges && namesAreValid
    }

    /// Se l'icona attuale non è nella riga rapida, prende il posto dell'ultima.
    private var displayedIcons: [String] {
        guard isValidSelection else { return SubjectPalette.quickIcons }
        let current = drafts[selectedIndex].iconName
        if SubjectPalette.quickIcons.contains(current) { return SubjectPalette.quickIcons }
        return Array(SubjectPalette.quickIcons.dropLast()) + [current]
    }

    private var previewRings: [RingData] {
        subjects.indices.compactMap { i in
            guard drafts.indices.contains(i) else { return nil }
            return RingData(id: "preview-\(i)",
                            label: drafts[i].cleanName,
                            progress: subjects[i].ringProgress(metric),
                            color: Color.subject(drafts[i].colorHex),
                            iconName: drafts[i].iconName,
                            isFrozen: subjects[i].isFrozen,
                            dimmed: i != selectedIndex)
        }
    }

    // MARK: Vista

    var body: some View {
        VStack(spacing: AppSpacing.medio) {
            Text("Customize Rings")
                .font(AppFont.titolo)
                .padding(.top, AppSpacing.grande)

            if isValidSelection {
                ScrollView {
                    VStack(spacing: AppSpacing.medio) {
                        subjectChips
                        section("Preview") { previewBox }
                        Group {
                            section("Name") { nameField }
                            section("Icon") { iconRow }
                            section("Color") { colorRow }
                        }
                        .frozenLook(isLocked)

                        if isLocked {
                            Text("This subject is frozen. Press Start session to edit it again.")
                                .font(AppFont.didascalia)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            } else {
                Spacer()
                Text("No subjects yet.")
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Button("Save Changes", action: save)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canSave)
        }
        .padding(.horizontal, AppSpacing.medio)
        .padding(.bottom, AppSpacing.piccolo)
        .background(AppColor.superficie.ignoresSafeArea())
        // Si apre a metà schermo; trascinando la linea in alto si può allargare.
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showAllIcons) {
            if isValidSelection {
                IconPickerSheet(selection: $drafts[selectedIndex].iconName)
            }
        }
    }

    // MARK: Parti

    /// Centrati se ci stanno; scorrevoli se i nomi sono lunghi.
    private var subjectChips: some View {
        ViewThatFits(in: .horizontal) {
            chipsRow
            ScrollView(.horizontal, showsIndicators: false) { chipsRow }
        }
    }

    private var chipsRow: some View {
        HStack(spacing: AppSpacing.piccolo) {
            ForEach(subjects.indices, id: \.self) { i in
                let isSelected = i == selectedIndex
                let title = drafts[i].cleanName.isEmpty ? subjects[i].name : drafts[i].cleanName
                Button {
                    isNameFocused = false
                    selectedIndex = i
                } label: {
                    Label(title, systemImage: drafts[i].iconName)
                        .font(AppFont.corpo)
                        .lineLimit(1)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, AppSpacing.medio)
                        .frame(height: 40)
                        .background(isSelected ? Color.subjectFill(drafts[i].colorHex) : Color(.systemGray6),
                                    in: Capsule())
                        .saturation(subjects[i].isFrozen ? 0 : 1)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var previewBox: some View {
        ConcentricRingsView(rings: previewRings)
            .frame(width: 150, height: 150)
            .frame(maxWidth: .infinity)
            .frame(height: 170)
            .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
    }

    private var nameField: some View {
        VStack(spacing: 4) {
            TextField("Subject Name", text: $drafts[selectedIndex].name)
                .font(AppFont.corpo)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($isNameFocused)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(.systemGray6), in: Capsule())

            if drafts[selectedIndex].cleanName.isEmpty {
                Text("The name can't be empty.")
                    .font(AppFont.didascalia)
                    .foregroundStyle(AppColor.arancione)
            }
        }
    }

    private var iconRow: some View {
        HStack(spacing: 0) {
            ForEach(displayedIcons, id: \.self) { icon in
                Button {
                    drafts[selectedIndex].iconName = icon
                } label: {
                    optionCircle {
                        Image(systemName: icon).font(.system(size: 15))
                    }
                    .overlay {
                        if drafts[selectedIndex].iconName == icon {
                            Circle().stroke(Color.primary, lineWidth: 2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
            Button {
                showAllIcons = true
            } label: {
                optionCircle { Image(systemName: "plus").font(.system(size: 15)) }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("More icons")
        }
    }

    /// I cerchi riempiono tutta la riga, allineati alle icone sopra.
    private var colorRow: some View {
        HStack(spacing: 0) {
            ForEach(SubjectPalette.colors, id: \.self) { hex in
                Button {
                    drafts[selectedIndex].colorHex = hex
                } label: {
                    Circle()
                        .fill(Color.subject(hex))
                        .frame(width: 40, height: 40)
                        .overlay {
                            if drafts[selectedIndex].colorHex == hex {
                                Circle().stroke(Color.primary, lineWidth: 2).padding(-4)
                            }
                        }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func optionCircle<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .foregroundStyle(Color.primary)
            .frame(width: 36, height: 36)
            .background(Color(.systemGray6), in: Circle())
    }

    /// Titolo e contenuto centrati.
    private func section<Content: View>(_ title: LocalizedStringKey,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .center, spacing: AppSpacing.piccolo) {
            Text(title)
                .textCase(.uppercase)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Salvataggio

    private func save() {
        guard canSave else { return }
        for (i, subject) in subjects.enumerated() where drafts.indices.contains(i) {
            subject.updateStyle(name: drafts[i].cleanName,
                                iconName: drafts[i].iconName,
                                colorHex: drafts[i].colorHex)
        }
        dismiss()
    }
}

// MARK: - Tutte le icone (si apre con "+")

struct IconPickerSheet: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible()), count: 6)

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: AppSpacing.medio) {
                    ForEach(SubjectPalette.allIcons, id: \.self) { icon in
                        Button {
                            selection = icon
                            dismiss()
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 20))
                                .foregroundStyle(Color.primary)
                                .frame(width: 44, height: 44)
                                .background(selection == icon ? Color(.systemGray4) : Color(.systemGray6),
                                            in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(AppSpacing.medio)
            }
            .navigationTitle("Icons")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

#Preview {
    let container = HomePreviewData.container
    let subjects = (try? container.mainContext.fetch(FetchDescriptor<Subject>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    CustomizeRingsSheet(subjects: subjects)
        .modelContainer(container)
}
