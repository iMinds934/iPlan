//
//  MapNodes.swift
//  Step T – Pallini delle mappe e sequenza di sblocco animata
//
//  Regole dei pallini (mini-mappa e mappa completa):
//   • giorni passati  → check se completati, pallino bianco se saltati
//   • giorno attivo   → pallino bianco con la mascotte (check quando è finito)
//   • giorno dopo     → stella
//   • più avanti      → lucchetto
//   • esame           → coppa (solo mappa completa)
//
//  Quando si sblocca un giorno (es. finito Day 1):
//   1. la stella di Day 2 sparisce con un'animazione (si ingrandisce, ruota,
//      sfuma e lancia scintille) e lascia il pallino bianco;
//   2. la mascotte cammina sul sentiero fino a Day 2;
//   3. il lucchetto di Day 3 si apre e lascia il posto alla stella, con un
//      bagliore che si allarga.
//  MapAnimator esegue la sequenza giorno per giorno; le mappe la usano con
//  il loro passo in più (la mini-mappa scorre, la mappa completa scrolla).
//

import SwiftUI
import Observation

// MARK: - Aspetto di un pallino

enum MapNodeLook: Equatable {
    case check, empty, star, locked, trophy
    case vanishingStar      // stella che sparisce (passo 1)
    case unlocking          // lucchetto che si apre e diventa stella (passo 3)
}

struct MapNodeCircle: View {
    let look: MapNodeLook
    let size: CGFloat
    let accent: Color

    var body: some View {
        switch look {
        case .check:
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: size, height: size)
                .background(AppColor.nodo, in: Circle())
                .overlay(Circle().stroke(accent.opacity(0.4), lineWidth: 1))
        case .empty:
            Circle().fill(AppColor.nodo).frame(width: size, height: size)
        case .star:
            StarDot(size: size)
        case .locked:
            LockDot(size: size, open: false)
        case .trophy:
            Image(systemName: "trophy.fill")
                .font(.system(size: size * 0.48))
                .foregroundStyle(AppColor.arancione)
                .frame(width: size, height: size)
                .background(AppColor.nodo, in: Circle())
                .overlay(Circle().stroke(AppColor.arancione, lineWidth: 3))
        case .vanishingStar:
            VanishingStarDot(size: size)
        case .unlocking:
            UnlockingDot(size: size)
        }
    }
}

struct StarDot: View {
    let size: CGFloat
    var body: some View {
        Image(systemName: "star.fill")
            .font(.system(size: size * 0.45, weight: .bold))
            .foregroundStyle(AppColor.stella)
            .frame(width: size, height: size)
            .background(AppColor.nodo, in: Circle())
            .overlay(Circle().stroke(AppColor.stella, lineWidth: 2))
    }
}

struct LockDot: View {
    let size: CGFloat
    let open: Bool
    var body: some View {
        Image(systemName: open ? "lock.open.fill" : "lock.fill")
            .font(.system(size: size * 0.42))
            .foregroundStyle(Color(.secondaryLabel))
            .contentTransition(.symbolEffect(.replace))
            .frame(width: size, height: size)
            .background(Color(.systemGray4), in: Circle())
    }
}

/// Passo 1: la stella si ingrandisce, ruota e sfuma lanciando scintille;
/// sotto resta il pallino bianco.
struct VanishingStarDot: View {
    let size: CGFloat
    @State private var gone = false

    var body: some View {
        ZStack {
            Circle().fill(AppColor.nodo).frame(width: size, height: size)
            StarDot(size: size)
                .scaleEffect(gone ? 1.6 : 1)
                .rotationEffect(.degrees(gone ? 120 : 0))
                .opacity(gone ? 0 : 1)
            ForEach(0..<6, id: \.self) { i in
                let angle = Double(i) / 6 * 2 * .pi
                Image(systemName: "sparkle")
                    .font(.system(size: size * 0.3))
                    .foregroundStyle(AppColor.stella)
                    .offset(x: gone ? cos(angle) * size : 0, y: gone ? sin(angle) * size : 0)
                    .opacity(gone ? 0 : 0.9)
                    .scaleEffect(gone ? 0.4 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { gone = true }
        }
    }
}

/// Passo 3: il lucchetto si apre, si rimpicciolisce e lascia il posto alla
/// stella, che entra con un rimbalzo e un bagliore che si allarga.
struct UnlockingDot: View {
    let size: CGFloat
    @State private var open = false
    @State private var showStar = false
    @State private var glowOn = false
    @State private var glowOut = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(AppColor.stella, lineWidth: 3)
                .frame(width: size, height: size)
                .scaleEffect(glowOut ? 2.3 : 1)
                .opacity(glowOn ? (glowOut ? 0 : 0.9) : 0)
            LockDot(size: size, open: open)
                .scaleEffect(showStar ? 0.2 : 1)
                .opacity(showStar ? 0 : 1)
            StarDot(size: size)
                .scaleEffect(showStar ? 1 : 0.2)
                .opacity(showStar ? 1 : 0)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(.spring(duration: 0.3)) { open = true }          // il lucchetto si apre
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { showStar = true }
            glowOn = true
            withAnimation(.easeOut(duration: 0.8)) { glowOut = true }      // bagliore
        }
        .sensoryFeedback(.impact(weight: .light), trigger: open)
    }
}

// MARK: - Sequenza di sblocco

@MainActor
@Observable
final class MapAnimator {
    /// Giorno su cui si trova la mascotte (per i pallini).
    var displayCurrent = 0
    /// Posizione della mascotte sul sentiero (anche frazionaria).
    var mascotProgress: Double = 0
    var isWalking = false
    /// Pallini che stanno facendo un'animazione.
    var overrides: [Int: MapNodeLook] = [:]
    private var isRunning = false

    /// Aspetto normale del pallino `index`.
    func look(_ index: Int, isDone: (Int) -> Bool, examIndex: Int? = nil) -> MapNodeLook {
        if let override = overrides[index] { return override }
        if index == examIndex { return .trophy }
        if index < displayCurrent { return isDone(index) ? .check : .empty }
        if index == displayCurrent { return isDone(index) ? .check : .empty }
        if index == displayCurrent + 1 { return .star }
        return .locked
    }

    /// Mette la mascotte su un giorno, senza animazioni.
    func place(at index: Int) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            displayCurrent = index
            mascotProgress = Double(index)
            overrides = [:]
        }
    }

    /// Salto diretto (al trofeo dell'esame): niente stelle né lucchetti, la
    /// mascotte salta dal giorno in cui è fino a `target`, anche saltandone alcuni.
    func jump(to target: Int, duringJump: @escaping (Int) -> Void = { _ in }) async {
        guard target != displayCurrent, !isRunning else { return }
        isRunning = true
        try? await Task.sleep(for: .milliseconds(350))
        isWalking = true
        withAnimation(.spring(response: 0.75, dampingFraction: 0.62)) {
            mascotProgress = Double(target)
            duringJump(target)
        }
        try? await Task.sleep(for: .milliseconds(800))
        isWalking = false
        displayCurrent = target
        isRunning = false
    }

    /// Porta la mascotte fino a `target`, un giorno alla volta, con la sequenza
    /// stella → camminata → lucchetto. `beforeWalk` serve alla mappa per
    /// prepararsi (scorrere); `duringWalk` viene eseguito dentro l'animazione.
    /// `lastUnlockable` = ultimo giorno del piano: ha la coppa, non diventa mai stella.
    func advance(to target: Int, lastUnlockable: Int,
                 beforeWalk: (Int) async -> Void = { _ in },
                 duringWalk: @escaping (Int) -> Void = { _ in }) async {
        guard target > displayCurrent else {
            if target < displayCurrent { place(at: target) }
            return
        }
        guard !isRunning else { return }
        isRunning = true
        try? await Task.sleep(for: .milliseconds(350))

        while displayCurrent < target {
            let next = displayCurrent + 1

            // 1. La stella del giorno successivo sparisce (la coppa dell'ultimo
            //    giorno invece resta).
            let isTrophy = next == lastUnlockable
            if !isTrophy {
                overrides[next] = .vanishingStar
                try? await Task.sleep(for: .milliseconds(600))
                overrides[next] = .empty
            }

            // 2. La mascotte cammina (dopo l'eventuale scorrimento della mappa).
            await beforeWalk(next)
            isWalking = true
            withAnimation(.easeInOut(duration: MascotMemory.stepDuration)) {
                mascotProgress = Double(next)
                duringWalk(next)
            }
            try? await Task.sleep(for: .seconds(MascotMemory.stepDuration))
            isWalking = false

            // 3. Il lucchetto del giorno dopo si apre e diventa stella.
            overrides[next] = nil
            if next + 1 < lastUnlockable { overrides[next + 1] = .unlocking }
            displayCurrent = next
            try? await Task.sleep(for: .milliseconds(1300))
            overrides[next + 1] = nil
        }
        isRunning = false
    }
}
