//
//  DesignSystemPreview.swift
//  Step 1 – Anteprima di colori, font e mascotte
//  Apri il file e premi Canvas (⌥⌘↩) per vedere la preview.
//

import SwiftUI

struct DesignSystemPreview: View {
    private let colonne = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.grande) {

                Text("Hi, Marco").font(AppFont.titoloGrande)

                // Palette
                Text("Colori").font(AppFont.titolo)
                HStack(spacing: 12) {
                    swatch("Celeste", AppColor.celeste)
                    swatch("Arancione", AppColor.arancione)
                    swatch("Sfondo", AppColor.sfondo)
                    swatch("Congelato", AppColor.congelatoBanner)
                }

                // Anello di esempio
                Text("Anello").font(AppFont.titolo)
                ZStack {
                    Circle().stroke(AppColor.congelatoAnello, lineWidth: 14)
                    Circle().trim(from: 0, to: 0.8)
                        .stroke(AppColor.celeste,
                                style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("80%").font(AppFont.numeroAnello)
                }
                .frame(width: 110, height: 110)

                // Mascotte
                Text("Mascotte").font(AppFont.titolo)
                LazyVGrid(columns: colonne, spacing: 16) {
                    ForEach(MascotState.allCases) { stato in
                        VStack(spacing: 6) {
                            MascotSlot(state: stato, size: CGSize(width: 90, height: 90))
                            Text(stato.rawValue).font(AppFont.corpoBold)
                            Text(stato.quandoSiUsa)
                                .font(AppFont.didascalia)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            }
            .padding(AppSpacing.medio)
        }
        .background(AppColor.sfondo)
    }

    private func swatch(_ nome: String, _ colore: Color) -> some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 10).fill(colore).frame(width: 64, height: 64)
            Text(nome).font(AppFont.didascalia)
        }
    }
}

#Preview {
    DesignSystemPreview()
}
