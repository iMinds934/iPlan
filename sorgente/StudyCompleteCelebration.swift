//
//  StudyCompleteCelebration.swift
//  Step X46 – Premio di fine sessione di studio
//
//  Compare appena si spunta l'ultima task dell'ultimo giorno del piano: il
//  premio per aver finito di studiare. Coriandoli che cadono, Kappy che
//  solleva la coppa (spritesheet animato) e "You did it!". "Continue" chiude
//  e l'anello dell'esame si elimina da solo (vedi SubjectDetailView).
//  Riquadro in Liquid Glass, come l'avviso "Apple Intelligence is creating your plan".
//  Con "Riduci movimento" niente coriandoli né rimbalzi.
//

import SwiftUI
import UIKit

struct StudyCompleteCelebration: View {
    let subjectName: String
    let accent: Color
    var onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            // Velo leggero, come negli avvisi di caricamento.
            Color.black.opacity(0.2).ignoresSafeArea()

            if !reduceMotion {
                ConfettiRain(colors: [accent, AppColor.stella, AppColor.arancione,
                                      AppColor.celeste, Color(hex: 0xE5508D)])
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: AppSpacing.medio) {
                // Kappy con la coppa: saltello, poi la coppa luccica in loop.
                TrophyMascot(height: 160)
                    .shadow(color: Color(hex: 0xF5B400).opacity(0.35), radius: appeared ? 16 : 0)
                    .scaleEffect(appeared ? 1 : 0.6)
                    .opacity(appeared ? 1 : 0)
                    .padding(.top, AppSpacing.piccolo)

                Text("You did it!")
                    .font(AppFont.titoloGrande)
                    .multilineTextAlignment(.center)
                Text("You finished your study plan for \(subjectName). Now you're ready for the exam!")
                    .font(AppFont.corpo)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Continue", action: onClose)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, AppSpacing.piccolo)
            }
            .padding(AppSpacing.grande)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .padding(.horizontal, AppSpacing.grande)
            .offset(y: appeared ? 0 : 40)
            .opacity(appeared ? 1 : 0)
        }
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.55)) { appeared = true }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Eliminazione animata dell'anello

/// "Continue" nel premio: la schermata della materia scrive qui quale anello
/// eliminare, la Home lo fa sparire con un'animazione e cancella la materia.
enum RingRemoval {
    static let storageKey = "ringToRemove"

    // Fasi della scomparsa (secondi), come la chiusura degli anelli di Today:
    // l'anello pieno fa il giro di luce, una breve pausa, poi svanisce.
    static let lead = 0.3       // l'anello pieno si vede, poi parte il giro
    static let sweep = 1.0
    static let hold = 0.35
    static let fade = 0.45
    static var duration: Double { lead + sweep + 0.05 + hold + fade }

    static func request(_ calendarKey: String) {
        UserDefaults.standard.set(calendarKey, forKey: storageKey)
    }
}

// MARK: - Kappy con la coppa

/// Kappy che solleva la coppa (spritesheet "coppa"): frame 0–17 una volta, poi
/// loop 18–41. Il riquadro è grande quanto il disegno (alto `height`), senza
/// il bordo vuoto del frame. Con "Riduci movimento" resta sul primo frame del loop.
struct TrophyMascot: View {
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        let sheet = SpriteSheet.trophy
        let drawing = SpriteSheet.trophyDrawing
        let side = height / drawing.height
        let width = side * drawing.width
        Group {
            if let frames = sheet.frames, frames.count >= SpriteSheet.trophyIntroFrames + SpriteSheet.trophyLoopFrames {
                if reduceMotion {
                    frameImage(frames[SpriteSheet.trophyIntroFrames], side: side)
                } else {
                    TimelineView(.animation(minimumInterval: 1 / sheet.fps)) { context in
                        let index = SpriteSheet.introThenLoop(elapsed: context.date.timeIntervalSince(start),
                                                              now: context.date, fps: sheet.fps,
                                                              introFrames: SpriteSheet.trophyIntroFrames,
                                                              loopFrames: SpriteSheet.trophyLoopFrames)
                        frameImage(frames[index], side: side)
                    }
                }
            } else {
                Image(systemName: "trophy.fill")
                    .font(.system(size: height * 0.6))
                    .foregroundStyle(AppColor.stella)
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    /// Il frame intero, spostato così che il disegno riempia il riquadro.
    private func frameImage(_ image: UIImage, side: CGFloat) -> some View {
        let drawing = SpriteSheet.trophyDrawing
        return Image(uiImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: side, height: side)
            .offset(x: (0.5 - drawing.midX) * side, y: (0.5 - drawing.midY) * side)
            .frame(width: side * drawing.width, height: side * drawing.height)
    }
}

// MARK: - Coriandoli

/// Coriandoli che cadono ondeggiando (Canvas, un solo disegno per frame).
private struct ConfettiRain: View {
    let colors: [Color]

    private struct Piece {
        let x: Double, delay: Double, speed: Double, size: Double
        let sway: Double, spin: Double, color: Int, isCircle: Bool
    }

    @State private var start = Date()
    private let pieces: [Piece] = (0..<90).map { i in
        var rng = SeededRandom(seed: UInt64(i) &* 2654435761 &+ 97)
        return Piece(x: rng.next(), delay: rng.next() * 2.2, speed: 0.22 + rng.next() * 0.25,
                     size: 6 + rng.next() * 7, sway: 10 + rng.next() * 26,
                     spin: 2 + rng.next() * 5, color: i, isCircle: rng.next() < 0.3)
    }

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            Canvas { canvas, size in
                for piece in pieces {
                    let life = t - piece.delay
                    guard life > 0 else { continue }
                    // Dall'alto fino a poco oltre il fondo, poi si ferma (la pioggia dura ~5 s).
                    let y = -20 + life * piece.speed * size.height
                    guard y < size.height + 20 else { continue }
                    let x = piece.x * size.width + sin(life * 2.4 + piece.x * 10) * piece.sway
                    var ctx = canvas
                    ctx.translateBy(x: x, y: y)
                    ctx.rotate(by: .radians(life * piece.spin))
                    let rect = CGRect(x: -piece.size / 2, y: -piece.size / 4,
                                      width: piece.size, height: piece.isCircle ? piece.size : piece.size / 2)
                    let path = piece.isCircle ? Path(ellipseIn: rect) : Path(rect)
                    ctx.fill(path, with: .color(colors[piece.color % colors.count]))
                }
            }
        }
    }
}

/// Numeri casuali ripetibili (stessi coriandoli a ogni disegno).
private struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state % 10_000) / 10_000
    }
}
