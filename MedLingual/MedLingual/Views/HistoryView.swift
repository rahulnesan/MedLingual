//
//  HistoryView.swift
//  MedLingual
//
//  Encounter row + detail — used inside PatientDetailView
//

import SwiftUI

// MARK: - Encounter Row

struct EncounterRow: View {
    let encounter: TriageEncounter

    var duration: String {
        guard let end = encounter.endTime else { return "In progress" }
        let secs = Int(end.timeIntervalSince(encounter.startTime))
        return "\(secs / 60)m \(secs % 60)s"
    }

    var body: some View {
        HStack(spacing: 12) {
            if let urgency = encounter.urgencyLevel {
                Image(systemName: urgency.sfSymbol)
                    .font(.title2)
                    .foregroundColor(Color(hex: urgency.color))
                    .frame(width: 36)
            } else {
                Image(systemName: "clock")
                    .font(.title2)
                    .foregroundColor(.secondary)
                    .frame(width: 36)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(SupportedLanguage.find(encounter.providerLanguage).flag)
                    Image(systemName: "arrow.right")
                        .font(.caption2).foregroundColor(.secondary)
                    Text(SupportedLanguage.find(encounter.patientLanguage).flag)
                    Text("·").foregroundColor(.secondary)
                    Text("\(encounter.turns.count) turns")
                        .font(.caption).foregroundColor(.secondary)
                }
                Text(encounter.startTime.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption).foregroundColor(.secondary)
            }

            Spacer()

            Text(duration)
                .font(.caption.monospacedDigit())
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Encounter Detail

struct EncounterDetailView: View {
    let encounter: TriageEncounter
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                if let urgency = encounter.urgencyLevel {
                    HStack {
                        Image(systemName: urgency.sfSymbol)
                        Text(urgency.rawValue).fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Color(hex: urgency.color))
                    .clipShape(Capsule())
                }

                if let summary = encounter.triageSummary, !summary.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Clinical Summary", systemImage: "doc.text").font(.headline)
                        Text(summary).font(.body)
                            .padding(14)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Label("Conversation", systemImage: "bubble.left.and.bubble.right").font(.headline)
                    ForEach(encounter.turns) { turn in
                        TurnBubble(turn: turn)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemBackground))
        .navigationTitle("Session Detail")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Color from Hex

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        self.init(
            red:   Double((int >> 16) & 0xFF) / 255,
            green: Double((int >> 8)  & 0xFF) / 255,
            blue:  Double(int         & 0xFF) / 255
        )
    }
}
