//
//  iPlanApp.swift
//  iPlan
//
//  Created by AFP FED 029 on 06/12/2026.
//

import SwiftUI
import SwiftData

@main
struct iPlanApp: App {

    init() {
        #if DEBUG
        // Solo per i test (build da Xcode): con l'argomento di avvio
        // "-firstLaunch" l'app riparte come se fosse aperta per la prima volta.
        // Xcode › Product › Scheme › Edit Scheme… › Run › Arguments ›
        // "Arguments Passed On Launch" › + › -firstLaunch (spunta = attivo).
        if ProcessInfo.processInfo.arguments.contains("-firstLaunch") {
            FirstLaunchReset.run()
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Subject.self, StudyTask.self, StudySession.self])
    }
}

#if DEBUG
/// Cancella tutto ciò che l'app ha salvato, prima che il database venga aperto:
/// - impostazioni (nome, benvenuto già visto, streak, giorni via, festivi,
///   calendario "Study Plan", posizione della mascotte sulle mappe…)
/// - database SwiftData (materie, task, sessioni).
/// Non tocca il Calendario di iPhone: gli eventi già sincronizzati restano lì.
enum FirstLaunchReset {
    static func run() {
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        // Il database di SwiftData si chiama "default.store" (più i file -shm e -wal)
        // e sta in Application Support.
        let fileManager = FileManager.default
        guard let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first,
              let files = try? fileManager.contentsOfDirectory(at: support, includingPropertiesForKeys: nil)
        else { return }
        for file in files where file.lastPathComponent.hasPrefix("default.store") {
            try? fileManager.removeItem(at: file)
        }
    }
}
#endif
