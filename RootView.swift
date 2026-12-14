//
//  RootView.swift
//  Step C – Punto di ingresso delle schermate
//
//  Decide cosa mostrare: solo al primissimo avvio → benvenuto (Onboarding)
//  e poi il tour di Kappy; dalla seconda apertura → subito la Home.
//  Il cambio è un taglio netto, senza animazioni.
//

import SwiftUI
import SwiftData

/// Chiavi usate per salvare piccole preferenze in UserDefaults.
enum AppStorageKey {
    static let userName = "userName"
    /// Il benvenuto è già stato visto (anche saltando il nome con "Skip").
    static let hasOnboarded = "hasOnboarded"
}
struct RootView: View {
    @AppStorage(AppStorageKey.userName) private var userName = ""
    /// Tour guidato di Kappy (parte alla fine del benvenuto).
    @AppStorage(TutorialStep.storageKey) private var tutorialStep = TutorialStep.off.rawValue

    /// Il benvenuto si vede solo al primissimo avvio dell'app.
    @State private var showOnboarding = RootView.isFirstLaunch
    /// true solo subito dopo l'onboarding: la Home parte con la posa Wave.
    @State private var justOnboarded = false

    /// Calcolato una sola volta per avvio. Al primo avvio il benvenuto viene
    /// segnato subito come visto: se l'app si chiude a metà (benvenuto o tour),
    /// alla seconda apertura non compare più niente dei due.
    /// Chi aveva già un nome (versioni precedenti) non lo vede.
    private static let isFirstLaunch: Bool = {
        let defaults = UserDefaults.standard
        let first = !defaults.bool(forKey: AppStorageKey.hasOnboarded)
            && (defaults.string(forKey: AppStorageKey.userName) ?? "").isEmpty
        defaults.set(true, forKey: AppStorageKey.hasOnboarded)
        if !first {
            // Tour lasciato a metà in un avvio precedente: finito.
            defaults.set(TutorialStep.off.rawValue, forKey: TutorialStep.storageKey)
        }
        return first
    }()

    var body: some View {
        Group {
            if showOnboarding {
                OnboardingView { name in
                    justOnboarded = true
                    userName = name
                    showOnboarding = false
                    // Kappy accompagna l'utente nel primo piano di studi.
                    tutorialStep = TutorialStep.createPlus.rawValue
                }
            } else {
                // Senza nome ("Skip"): "Hi, User."
                HomeView(userName: userName.isEmpty ? String(localized: "User") : userName,
                         showGreeting: justOnboarded)
            }
        }
        // Niente animazione SOLO nel passaggio benvenuto → Home. Prima era su
        // tutto (.transaction senza valore) e spegneva ogni animazione della
        // Home: per questo l'anello dell'esame finito spariva senza giro di luce.
        .transaction(value: showOnboarding) { $0.animation = nil }
    }
}

#Preview {
    RootView()
        .modelContainer(for: [Subject.self, StudyTask.self, StudySession.self], inMemory: true)
}

/// L'app come al primissimo avvio: cancella nome e "onboarding visto" e parte
/// senza materie, così si vede tutto da zero (benvenuto con Kappy → Home con il
/// saluto → tour guidato di Kappy). Ogni volta che si riavvia la preview ricomincia.
#Preview("Primo avvio (da zero)") {
    let _ = {
        UserDefaults.standard.removeObject(forKey: AppStorageKey.userName)
        UserDefaults.standard.removeObject(forKey: AppStorageKey.hasOnboarded)
        UserDefaults.standard.removeObject(forKey: TutorialStep.storageKey)
    }()
    RootView()
        .modelContainer(for: [Subject.self, StudyTask.self, StudySession.self], inMemory: true)
}
