//
//  PatientSessionView.swift
//  MedLingual
//
//  Patient-only AI triage portal.
//  AI greets in patient language, asks up to 5 follow-up questions, then closes.
//

import SwiftUI
import AVFoundation

// MARK: - Message model

struct ChatMessage: Identifiable {
    enum Sender { case ai, patient }
    let id        = UUID()
    let sender:     Sender
    let text:       String   // shown on screen (patient language)
    let englishText: String  // stored in encounter record
}

// MARK: - PatientSessionView

struct PatientSessionView: View {
    @EnvironmentObject var session: TriageSession
    @Environment(\.dismiss) var dismiss

    @State private var messages:      [ChatMessage] = []
    @State private var questionCount  = 0
    @State private var isAIThinking   = false
    @State private var isListening    = false
    @State private var liveText       = ""
    @State private var pulse          = false
    @State private var showEndConfirm = false
    @State private var sessionEnded      = false
    @State private var showDoctorPortal  = false

    private let maxQuestions = 5
    private let green = Color(red: 0.13, green: 0.55, blue: 0.38)

    var patient: Patient? { session.activePatient }
    var patientLang: SupportedLanguage {
        patient.map { SupportedLanguage.find($0.languageCode) } ?? .find("en")
    }

    // Mic is enabled only when AI is not thinking and session is not over
    var micEnabled: Bool { !isAIThinking && !sessionEnded && !session.isSpeaking }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                messageList
                bottomBar
            }
        }
        .navigationBarHidden(true)
        .onAppear { startSession() }

        .confirmationDialog(
            "End session?",
            isPresented: $showEndConfirm,
            titleVisibility: .visible
        ) {
            Button("End & Save", role: .destructive) {
                session.stopListening()
                Task { await session.endEncounter(); dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The session will be saved to \(patient?.name ?? "the patient")'s record.")
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Button { showEndConfirm = true } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Circle())
            }

            Spacer()

            VStack(spacing: 2) {
                Text(patient?.name ?? "Patient")
                    .font(.subheadline.weight(.semibold))
                Text(patientLang.flag + "  " + patientLang.displayName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // 5 progress dots
            HStack(spacing: 5) {
                ForEach(0..<maxQuestions, id: \.self) { i in
                    Circle()
                        .fill(i < questionCount ? green : Color(.systemGray5))
                        .frame(width: 7, height: 7)
                }
            }
            .frame(width: 58)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .overlay(Divider(), alignment: .bottom)
    }

    // MARK: - Message list

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(messages) { msg in
                        MessageBubble(message: msg, aiColor: green)
                            .id(msg.id)
                    }

                    if isAIThinking {
                        ThinkingBubble(color: green).id("thinking")
                    }

                    if isListening && !liveText.isEmpty {
                        HStack {
                            Spacer()
                            Text(liveText)
                                .font(.body)
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedCornerShape(
                                    radius: 18,
                                    corners: [.topLeft, .topRight, .bottomLeft]
                                ))
                                .overlay(
                                    RoundedCornerShape(radius: 18, corners: [.topLeft, .topRight, .bottomLeft])
                                        .stroke(green.opacity(0.3), lineWidth: 1)
                                )
                                .padding(.trailing, 12)
                        }
                        .id("live")
                    }

                    Color.clear.frame(height: 4).id("bottom")
                }
                .padding(.top, 16)
                .padding(.horizontal, 4)
            }
            .onChange(of: messages.count)  { _ in scroll(proxy, to: "bottom") }
            .onChange(of: isAIThinking)    { _ in scroll(proxy, to: "bottom") }
            .onChange(of: liveText.count)  { _ in scroll(proxy, to: "live")   }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String) {
        withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .bottom) }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider()

            if sessionEnded {
                sessionCompletePanel
            } else {
                micPanel
            }
        }
    }

    private var sessionCompletePanel: some View {
        VStack(spacing: 20) {
            // Big green tick
            ZStack {
                Circle()
                    .fill(green.opacity(0.12))
                    .frame(width: 90, height: 90)
                Circle()
                    .fill(green.opacity(0.2))
                    .frame(width: 68, height: 68)
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(green)
            }

            VStack(spacing: 6) {
                Text("Session Complete")
                    .font(.title3.weight(.bold))
                Text("Thank you. The doctor will be with you shortly.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Doctor's Portal button
            Button {
                showDoctorPortal = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "stethoscope")
                        .font(.system(size: 18))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Doctor's Portal")
                            .font(.headline.weight(.semibold))
                        Text("View severity, SOAP note & send follow-ups")
                            .font(.caption)
                            .opacity(0.85)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(brandBlue)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .shadow(color: brandBlue.opacity(0.35), radius: 8, y: 4)
            }
            .padding(.horizontal, 8)
        }
        .padding(24)
        .background(Color(.systemBackground))
        .sheet(isPresented: $showDoctorPortal) {
            DoctorPortalView()
                .environmentObject(session)
        }
    }

    private var micPanel: some View {
        VStack(spacing: 10) {
            // Pulsing mic button
            ZStack {
                // Pulse ring — only when listening
                if isListening {
                    Circle()
                        .stroke(green.opacity(0.18), lineWidth: 20)
                        .frame(width: 100, height: 100)
                        .scaleEffect(pulse ? 1.4 : 1.0)
                        .opacity(pulse ? 0 : 1.0)
                        .animation(
                            .easeOut(duration: 0.9).repeatForever(autoreverses: false),
                            value: pulse
                        )
                }

                Button {
                    if isListening {
                        stopAndProcess()
                    } else {
                        startListening()
                    }
                } label: {
                    Circle()
                        .fill(
                            isListening
                                ? green
                                : (micEnabled ? Color(.secondarySystemBackground) : Color(.systemGray5))
                        )
                        .frame(width: 78, height: 78)
                        .shadow(
                            color: isListening ? green.opacity(0.35) : .black.opacity(0.07),
                            radius: isListening ? 14 : 4, y: 3
                        )
                        .overlay(
                            Image(systemName: isListening ? "stop.fill" : "mic.fill")
                                .font(.system(size: 28, weight: .medium))
                                .foregroundColor(
                                    isListening ? .white : (micEnabled ? green : Color(.systemGray3))
                                )
                        )
                }
                .buttonStyle(.plain)
                .disabled(!micEnabled)
            }
            .frame(height: 104)

            Text(statusLabel)
                .font(.caption.weight(.medium))
                .foregroundColor(isListening ? green : .secondary)
                .animation(.easeInOut(duration: 0.2), value: statusLabel)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .onChange(of: isListening) { active in
            pulse = false
            if active {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { pulse = true }
            }
        }
    }

    private var statusLabel: String {
        if isAIThinking  { return "Please wait…" }
        if isListening   { return "Listening — tap to stop" }
        if questionCount == 0 { return "Tap the mic to describe your symptoms" }
        let remaining = maxQuestions - questionCount
        if remaining > 0 { return "\(remaining) question\(remaining == 1 ? "" : "s") remaining — tap to answer" }
        return "Tap the mic to speak"
    }

    // MARK: - Session start

    private func startSession() {
        // API key lives on the backend server — no local key needed
        sendGreeting()
    }

    private func sendGreeting() {
        isAIThinking = true
        let englishGreeting = buildGreeting()
        let lang = patientLang.displayName
        let langCode = patientLang.id

        print("DEBUG sendGreeting — lang: \(lang), code: \(langCode)")

        Task {
            do {
                let translated: String
                if langCode == "en" {
                    translated = englishGreeting
                } else {
                    print("DEBUG calling Gemini for translation to \(lang)...")
                    translated = try await session.callGemini(
                        system: "You are a medical translator. The user will give you an English sentence. Translate it into \(lang). Output ONLY the \(lang) translation. Do not output English. Do not explain.",
                        user: englishGreeting
                    )
                    print("DEBUG translated result: \(translated.prefix(80))")
                }
                await MainActor.run {
                    isAIThinking = false
                    addAI(text: translated, english: englishGreeting)
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
                await MainActor.run {
                    session.speakText(translated, in: langCode)
                }
            } catch {
                print("DEBUG sendGreeting error: \(error)")
                await MainActor.run {
                    isAIThinking = false
                    addAI(text: englishGreeting, english: englishGreeting)
                    session.errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func buildGreeting() -> String {
        let name = patient?.name ?? "there"
        return "Hello \(name), I am your medical assistant. Please describe your symptoms — what is bothering you today? Tap the microphone to speak."
    }

    // MARK: - Mic control

    private func startListening() {
        guard micEnabled else { return }
        // Hard stop TTS just in case isSpeaking state is stale
        session.synthesizer.stopSpeaking(at: .immediate)
        session.isSpeaking = false
        // Small delay so audio session releases before mic starts
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.isListening = true
            self.liveText    = ""
            self.session.startListeningForPatient(
                languageCode: self.patientLang.id,
                onPartial: { partial in self.liveText = partial },
                onFinal: { final in
                    self.isListening = false
                    self.liveText    = ""
                    let trimmed = final.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    self.handlePatientSpeech(trimmed)
                }
            )
        }
    }

    private func stopAndProcess() {
        session.stopListening()
        isListening = false
        let captured = liveText.trimmingCharacters(in: .whitespaces)
        liveText = ""
        guard !captured.isEmpty else { return }
        handlePatientSpeech(captured)
    }

    // MARK: - Conversation logic

    private func handlePatientSpeech(_ patientText: String) {
        isAIThinking = true

        Task {
            do {
                let english: String
                let displayText: String

                if patientLang.id == "en" {
                    // English patient — no translation needed
                    english     = patientText
                    displayText = patientText
                } else {
                    // Non-English patient:
                    // SFSpeechRecognizer likely returned English (fallback locale)
                    // So patientText IS already English — translate to patient language for display
                    english = patientText
                    displayText = try await session.callGemini(
                        system: "Translate into \(patientLang.displayName). Output ONLY the translation. No explanation.",
                        user: patientText
                    )
                }

                session.addPatientTurn(
                    originalText: displayText,
                    translatedText: english,
                    originalLanguage: patientLang.id
                )

                await MainActor.run {
                    addPatient(text: displayText, english: english)
                }

                // questionCount tracks how many follow-up questions have been asked
                // After maxQuestions questions answered, end the conversation
                if questionCount < maxQuestions {
                    try await askFollowUp(patientEnglish: english)
                } else {
                    await endConversation()
                }
            } catch {
                await MainActor.run {
                    isAIThinking = false
                    session.errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func askFollowUp(patientEnglish: String) async throws {
        let history = messages.map {
            "\($0.sender == .ai ? "AI" : "Patient"): \($0.englishText)"
        }.joined(separator: "\n")

        let qNum = questionCount + 1
        let lang = patientLang.displayName

        let systemPrompt = """
You are a compassionate AI medical triage assistant. You are speaking directly with a patient.

Ask ONE short follow-up question. Follow these rules strictly:
- Question \(qNum) of \(maxQuestions)
- Q1: Ask when the symptom started (phrase naturally for their symptom)
- Q2: Ask severity on a scale of 1–10
- Q3: Ask if they have any other symptoms
- Q4: Ask one specific clinical question highly relevant to their described symptom
- Q5: Ask one more targeted follow-up based on all their answers
- Be warm, simple, and clear
- Write in \(lang)
- Output ONLY the question, nothing else
"""
        let question = try await session.callGemini(
            system: systemPrompt,
            user: "Conversation:\n\(history)\n\nPatient just said: \(patientEnglish)"
        )

        // Get English version for record
        let questionEnglish: String
        if patientLang.id == "en" {
            questionEnglish = question
        } else {
            questionEnglish = (try? await session.callGemini(
                system: "Translate into English. Output ONLY the translation.",
                user: question
            )) ?? question
        }

        await MainActor.run {
            questionCount += 1
            isAIThinking  = false
            addAI(text: question, english: questionEnglish)
        }
        try? await Task.sleep(nanoseconds: 400_000_000)
        session.speakText(question, in: patientLang.id)
    }

    // MARK: - Question count display text
    var questionsRemaining: Int { maxQuestions - questionCount }

    private func endConversation() async {
        let lang = patientLang.displayName
        let closingEnglish = "Thank you for sharing that. The doctor will review your information shortly. You are in good hands."

        let closing: String
        if patientLang.id == "en" {
            closing = closingEnglish
        } else {
            closing = (try? await session.callGemini(
                system: "Translate into \(lang). Output ONLY the translation.",
                user: closingEnglish
            )) ?? closingEnglish
        }

        await MainActor.run {
            isAIThinking  = false
            sessionEnded  = true
            addAI(text: closing, english: closingEnglish)
        }
        try? await Task.sleep(nanoseconds: 400_000_000)
        session.speakText(closing, in: patientLang.id)
    }

    // MARK: - Message helpers

    private func addAI(text: String, english: String) {
        messages.append(ChatMessage(sender: .ai,      text: text, englishText: english))
    }
    private func addPatient(text: String, english: String) {
        messages.append(ChatMessage(sender: .patient, text: text, englishText: english))
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: ChatMessage
    let aiColor: Color
    var isAI: Bool { message.sender == .ai }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isAI {
                avatarView(systemName: "waveform.path.ecg", color: aiColor)
            } else {
                Spacer(minLength: 56)
            }

            Text(message.text)
                .font(.body)
                .foregroundColor(isAI ? .primary : .white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(isAI ? Color(.secondarySystemBackground) : aiColor)
                .clipShape(
                    RoundedCornerShape(
                        radius: 20,
                        corners: isAI
                            ? [.topLeft, .topRight, .bottomRight]
                            : [.topLeft, .topRight, .bottomLeft]
                    )
                )
                .fixedSize(horizontal: false, vertical: true)

            if !isAI {
                avatarView(systemName: "person.fill", color: aiColor)
            } else {
                Spacer(minLength: 56)
            }
        }
        .padding(.horizontal, 12)
    }

    @ViewBuilder
    private func avatarView(systemName: String, color: Color) -> some View {
        ZStack {
            Circle().fill(color.opacity(0.15)).frame(width: 34, height: 34)
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(color)
        }
    }
}

// MARK: - Thinking Bubble

struct ThinkingBubble: View {
    let color: Color
    @State private var offsets: [CGFloat] = [0, 0, 0]

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ZStack {
                Circle().fill(color.opacity(0.15)).frame(width: 34, height: 34)
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(color)
            }
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Color(.systemGray3))
                        .frame(width: 8, height: 8)
                        .offset(y: offsets[i])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedCornerShape(radius: 20, corners: [.topLeft, .topRight, .bottomRight]))
            Spacer(minLength: 56)
        }
        .padding(.horizontal, 12)
        .onAppear {
            for i in 0..<3 {
                withAnimation(
                    .easeInOut(duration: 0.45)
                    .repeatForever(autoreverses: true)
                    .delay(Double(i) * 0.15)
                ) { offsets[i] = -6 }
            }
        }
    }
}

// MARK: - Rounded corner shape

struct RoundedCornerShape: Shape {
    var radius: CGFloat
    var corners: UIRectCorner
    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        ).cgPath)
    }
}


