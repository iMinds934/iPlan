//
//  MascotPath.swift
//  Step S – La mascotte cammina sul sentiero delle mappe
//
//  • Il sentiero è una curva morbida (spline di Catmull-Rom) che passa per i
//    nodi dei giorni. La mascotte si trova in una posizione "frazionaria":
//    2.0 = sul Day 3, 2.5 = a metà strada tra Day 3 e Day 4.
//  • MascotWalker anima quella posizione: SwiftUI interpola il numero e la
//    mascotte segue la curva, non una linea dritta.
//  • L'ultimo giorno "visto" sulla mappa è salvato sul dispositivo: quando
//    si sblocca un nuovo giorno, la prossima volta che si apre la mappa la
//    mascotte cammina dal giorno vecchio a quello nuovo.
//

import SwiftUI

// MARK: - Curva

enum TrailCurve {
    /// Punto della curva alla posizione `progress` (indice dei nodi, anche frazionario).
    static func point(at progress: Double, in points: [CGPoint]) -> CGPoint {
        guard let first = points.first else { return .zero }
        guard points.count > 1 else { return first }
        let clamped = min(max(progress, 0), Double(points.count - 1))
        let i = min(Int(clamped), points.count - 2)
        let t = CGFloat(clamped - Double(i))

        let p0 = points[max(i - 1, 0)], p1 = points[i]
        let p2 = points[i + 1], p3 = points[min(i + 2, points.count - 1)]
        let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
        let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)

        // Bézier cubica
        let u = 1 - t
        let x = u * u * u * p1.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * p2.x
        let y = u * u * u * p1.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * p2.y
        return CGPoint(x: x, y: y)
    }

    /// Sentiero completo che passa per tutti i punti (stessa curva della mascotte).
    static func path(through points: [CGPoint]) -> Path {
        Path { p in
            guard let first = points.first else { return }
            p.move(to: first)
            for i in 0..<max(points.count - 1, 0) {
                let p0 = points[max(i - 1, 0)], p1 = points[i]
                let p2 = points[i + 1], p3 = points[min(i + 2, points.count - 1)]
                p.addCurve(to: p2,
                           control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                           control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
            }
        }
    }
}

// MARK: - Mascotte che cammina

/// Posiziona la mascotte sulla curva; `progress` è animabile.
struct MascotWalker: View, Animatable {
    var progress: Double
    let points: [CGPoint]
    let height: CGFloat
    /// Distanza dal centro del nodo ai piedi della mascotte.
    let lift: CGFloat
    let isWalking: Bool
    /// Freeze: la mascotte resta ferma (niente animazione), con i suoi colori.
    var isFrozen: Bool = false

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let spot = TrailCurve.point(at: progress, in: points)
        // Mentre cammina: posa Cheer (di corsa); ferma: Idle.
        // Passaggio camminata ↔ ferma istantaneo: i piedi restano sempre
        // pieni, davanti al pallino del giorno.
        MascotView(state: isWalking ? .cheer : .idle, height: height,
                   isAnimated: !isFrozen, fadesBetweenPoses: false)
            .position(x: spot.x, y: spot.y - lift - height / 2)
            .allowsHitTesting(false)
    }
}

// MARK: - Ultimo giorno visto sulla mappa

enum MascotMemory {
    static func seenIndex(subjectKey: String, map: String) -> Int? {
        let key = "mascotSeen-\(map)-\(subjectKey)"
        return UserDefaults.standard.object(forKey: key) as? Int
    }

    static func save(_ index: Int, subjectKey: String, map: String) {
        UserDefaults.standard.set(index, forKey: "mascotSeen-\(map)-\(subjectKey)")
    }

    /// Secondi per passare da un giorno al successivo.
    static let stepDuration = 0.7
}
