//
//  OnboardingView.swift
//  Step X2 – Benvenuto al primo avvio (stile Apple, come "Novità" delle app di sistema)
//
//  1) Benvenuto a tutto schermo: Kappy si presenta ("Hi, I'm Kappy!"),
//     nome dell'app (iPlan) e cosa fa
//     (pianificare lo studio, Apple Intelligence, Calendario di iPhone).
//  2) "Would you like to add your name?": campo di testo; "Skip" in alto a
//     destra entra subito nell'app (in Home: "Hi, User.").
//
//  Il nome resta solo sul dispositivo (nessun account esterno).
//  Il salvataggio lo fa RootView tramite @AppStorage.
//

import SwiftUI

/// Nome dell'app come compare sotto l'icona (Display Name del target in Xcode).
enum AppInfo {
    static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "iPlan"
    }
}

struct OnboardingView: View {
    /// Chiamata alla fine: il nome ripulito dagli spazi, o vuoto con "Skip".
    var onDone: (String) -> Void

    private enum Page { case welcome, name }
    @State private var page: Page = .welcome

    var body: some View {
        ZStack {
            AppColor.sfondo.ignoresSafeArea()
            switch page {
            case .welcome:
                WelcomePage {
                    withAnimation(.smooth(duration: 0.4)) { page = .name }
                }
                .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
            case .name:
                NamePage(onDone: onDone)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
    }
}

// MARK: - 1) Benvenuto

private struct WelcomePage: View {
    var onContinue: () -> Void
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 36) {
                    // Kappy si presenta con il fumetto.
                    MascotView(state: .wave, message: String(localized: "Hi,\nI'm Kappy!"), height: 120)
                        .padding(.top, 56)
                        .scaleEffect(appeared ? 1 : 0.8)
                        .opacity(appeared ? 1 : 0)

                    VStack(spacing: 6) {
                        Text("Welcome to")
                            .font(.system(size: 34, weight: .bold))
                        Text(AppInfo.name)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(AppColor.celeste)
                    }
                    .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 28) {
                        FeatureRow(icon: "calendar.badge.clock", color: AppColor.celeste,
                                   title: "Plan your study",
                                   text: "Turn every exam into a clear day-by-day plan and get better organized.")
                        FeatureRow(icon: "sparkles", color: Color.purple,
                                   title: "Helped by Apple Intelligence",
                                   text: "It builds your plan around your pace, privately on your iPhone.")
                        FeatureRow(icon: "calendar", color: Color.red,
                                   title: "Synced with iPhone Calendar",
                                   text: "Your study days and exams appear in your calendar, around your commitments.")
                    }
                    .padding(.horizontal, 8)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 16)
                }
                .padding(.horizontal, AppSpacing.grande + 8)
                .padding(.bottom, AppSpacing.grande)
            }
            .scrollBounceBehavior(.basedOnSize)

            Button(action: onContinue) {
                Text("Continue")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 14))
            .tint(AppColor.celeste)
            .padding(.horizontal, AppSpacing.grande + 8)
            .padding(.bottom, AppSpacing.grande)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.15)) { appeared = true }
        }
    }
}

/// Riga con icona colorata, titolo e descrizione (come le schermate "Novità").
private struct FeatureRow: View {
    let icon: String
    let color: Color
    let title: LocalizedStringKey
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(color)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 2) Nome

private struct NamePage: View {
    var onDone: (String) -> Void

    @State private var name = ""
    @FocusState private var isFieldFocused: Bool

    private var cleanName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            // "Skip" in alto a destra: si entra nell'app senza nome.
            HStack {
                Spacer()
                Button("Skip") { onDone("") }
                    .font(.system(size: 17))
                    .tint(AppColor.celeste)
            }
            .padding(.horizontal, AppSpacing.grande)
            .padding(.top, AppSpacing.piccolo)

            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    Text("Would you like to add your name?")
                        .font(.system(size: 28, weight: .bold))
                    Text("We'll use it to personalize the app. It stays on your iPhone.")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.top, 72)

                TextField("Your name", text: $name)
                    .font(.system(size: 17))
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($isFieldFocused)
                    .onSubmit(confirm)
                    .padding(.horizontal, 16)
                    .frame(height: 50)
                    .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal, AppSpacing.grande + 8)

            Spacer()

            Button(action: confirm) {
                Text("Continue")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 14))
            .tint(AppColor.celeste)
            .disabled(cleanName.isEmpty)
            .padding(.horizontal, AppSpacing.grande + 8)
            .padding(.bottom, AppSpacing.grande)
        }
        .onAppear { isFieldFocused = true }
    }

    private func confirm() {
        guard !cleanName.isEmpty else { return }
        onDone(cleanName)
    }
}

#Preview {
    OnboardingView { _ in }
}
