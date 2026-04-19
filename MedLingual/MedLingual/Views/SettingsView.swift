//
//  SettingsView.swift
//  MedLingual
//

import SwiftUI

struct SettingsView: View {
    @AppStorage("autoSpeak")      private var autoSpeak = true
    @AppStorage("hapticFeedback") private var haptic    = true

    var body: some View {
        NavigationStack {
            Form {
                // ── Behavior ──
                Section("Behavior") {
                    Toggle(isOn: $autoSpeak) {
                        Label("Auto-speak AI responses", systemImage: "speaker.wave.2")
                    }
                    .tint(brandBlue)

                    Toggle(isOn: $haptic) {
                        Label("Haptic feedback", systemImage: "hand.tap")
                    }
                    .tint(brandBlue)
                }

                // ── About ──
                Section("About") {
                    LabeledContent("Version", value: "1.0.0")
                    LabeledContent("AI Model", value: "Gemini 2.5 Flash")
                    LabeledContent("Backend", value: "medlingual-backend.vercel.app")
                }

                // ── Disclaimer ──
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Medical Disclaimer", systemImage: "exclamationmark.triangle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.orange)
                        Text("MedLingual provides AI-assisted translation and triage support. It is not a substitute for a qualified medical professional or certified interpreter. Always verify critical clinical information with a licensed provider.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
