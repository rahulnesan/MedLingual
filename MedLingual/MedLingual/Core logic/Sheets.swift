//
//  Sheets.swift
//  MedLingual
//
//  QuickPhrasesSheet + ManualEntrySheet
//

import SwiftUI

// MARK: - Quick Phrases

struct QuickPhrasesSheet: View {
    @EnvironmentObject var session: TriageSession
    @Environment(\.dismiss) var dismiss
    let speaker: TriageTurn.Speaker

    @State private var selectedCategory = QuickPhrase.categories.first ?? "Pain"

    var color: Color {
        speaker == .provider ? Color(red: 0.106, green: 0.424, blue: 0.659) : Color(red: 0.180, green: 0.490, blue: 0.341)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(QuickPhrase.categories, id: \.self) { cat in
                            Button {
                                selectedCategory = cat
                            } label: {
                                Text(cat)
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(selectedCategory == cat ? color : color.opacity(0.12))
                                    .foregroundColor(selectedCategory == cat ? .white : color)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal).padding(.vertical, 10)
                }
                Divider()
                List(QuickPhrase.all.filter { $0.category == selectedCategory }) { phrase in
                    Button {
                        session.submitText(phrase.english, as: speaker)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: phrase.sfSymbol)
                                .font(.body).foregroundColor(color).frame(width: 28)
                            Text(phrase.english)
                                .foregroundColor(.primary).multilineTextAlignment(.leading)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Quick Phrases")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Manual Entry

struct ManualEntrySheet: View {
    @EnvironmentObject var session: TriageSession
    let speaker: TriageTurn.Speaker
    @Binding var isPresented: Bool

    @State private var text = ""
    @FocusState private var focused: Bool

    var color: Color {
        speaker == .provider ? Color(red: 0.106, green: 0.424, blue: 0.659) : Color(red: 0.180, green: 0.490, blue: 0.341)
    }
    var langLabel: String {
        speaker == .provider
            ? session.providerLanguage.displayName
            : (session.activePatient?.language.displayName ?? "Patient language")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Type in \(langLabel)")
                    .font(.subheadline).foregroundColor(.secondary)

                TextEditor(text: $text)
                    .focused($focused)
                    .frame(minHeight: 120)
                    .padding(12)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(color.opacity(0.4), lineWidth: 1.5)
                    )
                    .padding(.horizontal)

                Button {
                    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    session.submitText(t, as: speaker)
                    isPresented = false
                } label: {
                    Label("Translate & Send", systemImage: "arrow.right.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(color).foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal)
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding(.top)
            .navigationTitle("Manual Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { isPresented = false }
                }
            }
            .onAppear { focused = true }
        }
    }
}
