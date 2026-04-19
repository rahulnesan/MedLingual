//
//  TriageView.swift
//  MedLingual
//
//  Shared conversation bubble components used by PatientSessionView
//

import SwiftUI
import Combine

// MARK: - Turn Bubble

struct TurnBubble: View {
    let turn: TriageTurn
    @State private var showOriginal = false

    var isProvider: Bool { turn.speaker == .provider }
    var bubbleColor: Color { isProvider ? Color("ProviderColor") : Color("PatientColor") }
    var alignment: HorizontalAlignment { isProvider ? .leading : .trailing }

    var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack(spacing: 4) {
                if !isProvider { Spacer(minLength: 48) }
                Image(systemName: isProvider ? "stethoscope" : "person.fill")
                    .font(.caption2).foregroundColor(bubbleColor)
                Text(isProvider ? "Provider" : "Patient")
                    .font(.caption2.weight(.semibold)).foregroundColor(bubbleColor)
                if isProvider { Spacer(minLength: 48) }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(turn.translatedText)
                    .font(.body)
                    .padding(12)
                    .background(bubbleColor.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                Button {
                    withAnimation(.spring(response: 0.3)) { showOriginal.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: showOriginal ? "chevron.up" : "chevron.down")
                            .font(.caption2)
                        Text(showOriginal ? "Hide original" : "Show original")
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                }

                if showOriginal {
                    Text(turn.originalText)
                        .font(.caption).foregroundColor(.secondary)
                        .padding(10)
                        .background(Color.secondary.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(maxWidth: .infinity, alignment: isProvider ? .leading : .trailing)
        }
    }
}

// MARK: - Live Transcript Bubble

struct LiveTranscriptBubble: View {
    let text: String
    let speaker: TriageTurn.Speaker

    var body: some View {
        HStack {
            if speaker == .patient { Spacer() }
            Text(text)
                .font(.body).foregroundColor(.secondary)
                .padding(12)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                )
            if speaker == .provider { Spacer() }
        }
    }
}

// MARK: - Translating Indicator

struct TranslatingIndicator: View {
    @State private var dots = 0

    var body: some View {
        Text("Translating" + String(repeating: ".", count: dots + 1))
            .font(.caption).foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    dots = (dots + 1) % 3
                }
            }
    }
}
