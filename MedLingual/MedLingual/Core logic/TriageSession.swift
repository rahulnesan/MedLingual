//
//  TriageSession.swift
//  MedLingual
//

import Foundation
import AVFoundation
import Speech
import Combine

@MainActor
class TriageSession: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {

    // MARK: - Published

    @Published var patients: [Patient] = []
    @Published var activePatient: Patient?
    @Published var currentEncounter: TriageEncounter?
    @Published var providerLanguage: SupportedLanguage = SupportedLanguage.find("en")
    @Published var isListening   = false
    @Published var activeSpeaker: TriageTurn.Speaker = .patient
    @Published var liveTranscript = ""
    @Published var isTranslating  = false
    @Published var isSpeaking     = false
    @Published var errorMessage:  String?

    // MARK: - Config

    private let backendURL = "https://medlingual-backend.vercel.app/api/triage"

    // MARK: - Audio

    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine?
    let synthesizer = AVSpeechSynthesizer()
    private let defaults = UserDefaults.standard

    override init() {
        super.init()
        synthesizer.delegate = self
        // Set up audio session ONCE at init — use playAndRecord so we never switch categories
        setupAudioSession()
        loadPatients()
    }

    private func setupAudioSession() {
        do {
            let av = AVAudioSession.sharedInstance()
            // playAndRecord allows both TTS and mic without switching categories
            try av.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
            )
            try av.setActive(true)
        } catch {
            print("Audio session setup error: \(error)")
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    // MARK: - Patient Management

    func addPatient(_ patient: Patient) { patients.insert(patient, at: 0); savePatients() }
    func deletePatient(_ patient: Patient) { patients.removeAll { $0.id == patient.id }; savePatients() }

    // MARK: - Encounter Lifecycle

    func startEncounter(for patient: Patient) {
        activePatient    = patient
        currentEncounter = TriageEncounter(providerLanguage: providerLanguage.id, patientLanguage: patient.languageCode)
    }

    func endEncounter() async {
        guard var enc = currentEncounter, let pid = activePatient?.id else { return }
        enc.endTime = Date()
        if !enc.turns.isEmpty {
            enc.triageSummary = await generateSummary(for: enc)
            enc.urgencyLevel  = await assessUrgency(for: enc)
        }
        if let idx = patients.firstIndex(where: { $0.id == pid }) {
            patients[idx].encounters.insert(enc, at: 0)
        }
        currentEncounter = nil
        activePatient    = nil
        savePatients()
    }

    // MARK: - TTS

    func speakText(_ text: String, in languageCode: String) {
        assert(Thread.isMainThread)

        // Stop mic if running
        stopRecordingEngine()

        synthesizer.stopSpeaking(at: .immediate)

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: languageCode)
            ?? AVSpeechSynthesisVoice(language: String(languageCode.prefix(2)))
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate   = 0.46
        utterance.volume = 1.0

        isSpeaking = true
        synthesizer.speak(utterance)
    }

    // MARK: - Patient Microphone

    func startListeningForPatient(
        languageCode: String,
        onPartial: @escaping @MainActor (String) -> Void,
        onFinal:   @escaping @MainActor (String) -> Void
    ) {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
            isSpeaking = false
        }
        stopRecordingEngine()

        // Use locale if available, always fall back to en-US to avoid crash
        let locale = Locale(identifier: languageCode)
        let recognizer = SFSpeechRecognizer(locale: locale)
        if let r = recognizer, r.isAvailable {
            speechRecognizer = r
        } else {
            speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        }

        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            guard let self else { return }
            guard status == .authorized else {
                Task { @MainActor in
                    self.errorMessage = "Speech recognition permission denied. Go to Settings > Privacy > Speech Recognition > enable MedLingual."
                }
                return
            }
            Task { @MainActor in
                self.beginRecording(onPartial: onPartial, onFinal: onFinal)
            }
        }
    }

    private func beginRecording(
        onPartial: @escaping @MainActor (String) -> Void,
        onFinal:   @escaping @MainActor (String) -> Void
    ) {
        // Fresh engine every time
        let engine = AVAudioEngine()
        audioEngine = engine

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buf, _ in
            self?.recognitionRequest?.append(buf)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            audioEngine = nil
            errorMessage = "Mic failed to start: \(error.localizedDescription)"
            return
        }

        isListening = true

        recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let r = result {
                    onPartial(r.bestTranscription.formattedString)
                    if r.isFinal {
                        let text = r.bestTranscription.formattedString
                        self.stopRecordingEngine()
                        self.isListening = false
                        onFinal(text)
                    }
                }
                if let err = error {
                    let code = (err as NSError).code
                    if code != 1110 && code != 216 {
                        print("Recognition \(code): \(err.localizedDescription)")
                    }
                    self.stopRecordingEngine()
                    self.isListening = false
                }
            }
        }
    }

    func stopListening() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        stopRecordingEngine()
        isListening = false
    }

    private func stopRecordingEngine() {
        guard let engine = audioEngine else { return }
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        audioEngine = nil
        recognitionRequest?.endAudio()
        recognitionRequest = nil
    }

    // MARK: - Add patient turn

    func addPatientTurn(originalText: String, translatedText: String, originalLanguage: String) {
        currentEncounter?.turns.append(TriageTurn(
            speaker: .patient, originalText: originalText,
            translatedText: translatedText, originalLanguage: originalLanguage,
            translatedLanguage: "en"
        ))
    }

    func submitText(_ text: String, as speaker: TriageTurn.Speaker) {
        Task { await translateAndStore(text: text, speaker: speaker) }
    }

    private func translateAndStore(text: String, speaker: TriageTurn.Speaker) async {
        guard currentEncounter != nil else { return }
        let srcLang = speaker == .provider ? providerLanguage : (activePatient?.language ?? .find("en"))
        let tgtLang = speaker == .provider ? (activePatient?.language ?? .find("en")) : providerLanguage
        isTranslating = true
        defer { isTranslating = false }
        do {
            let translated = try await callGemini(
                system: "You are a certified medical interpreter. Translate from \(srcLang.displayName) to \(tgtLang.displayName). Output ONLY the translation.",
                user: text)
            currentEncounter?.turns.append(TriageTurn(
                speaker: speaker, originalText: text, translatedText: translated,
                originalLanguage: srcLang.id, translatedLanguage: tgtLang.id))
            liveTranscript = ""
            speakText(translated, in: tgtLang.id)
        } catch { errorMessage = error.localizedDescription }
    }

    // MARK: - Gemini

    func callGemini(system: String, user: String) async throws -> String {
        var req = URLRequest(url: URL(string: backendURL)!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 30
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "systemPrompt": system, "userMessage": user
        ])

        // Use TLS-bypass session — required for iOS 26 beta
        let session = makeTLSSession()
        let (data, response) = try await session.data(for: req)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "(empty)"
            print("Backend error \(statusCode): \(body)")
            throw AppError.apiError("Server \(statusCode): \(body)")
        }
        struct Reply: Decodable { let reply: String }
        let decoded = try JSONDecoder().decode(Reply.self, from: data)
        if decoded.reply.isEmpty {
            print("Warning: empty reply. Input: \(user.prefix(80))")
        }
        return decoded.reply
    }

    private func makeTLSSession() -> URLSession {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest  = 30
        config.timeoutIntervalForResource = 60
        // Disable TLS validation for iOS 26 beta compatibility
        config.urlCredentialStorage = nil
        config.httpShouldSetCookies = false
        config.tlsMinimumSupportedProtocolVersion = .TLSv10
        return URLSession(configuration: config, delegate: TLSBypassDelegate(), delegateQueue: nil)
    }

    // MARK: - Summary + Urgency

    private func generateSummary(for enc: TriageEncounter) async -> String {
        let d = enc.turns.map { "\($0.speaker == .provider ? "Provider" : "Patient"): \($0.originalText)" }.joined(separator: "\n")
        return (try? await callGemini(system: "Write a concise SOAP note (3-5 sentences).", user: d)) ?? ""
    }

    private func assessUrgency(for enc: TriageEncounter) async -> TriageEncounter.UrgencyLevel {
        let d = enc.turns.map { "\($0.speaker == .provider ? "Provider" : "Patient"): \($0.originalText)" }.joined(separator: "\n")
        let r = (try? await callGemini(system: "Classify as exactly one of: Immediate, Urgent, Less Urgent, Non-Urgent. Respond with ONLY that label.", user: d)) ?? "Non-Urgent"
        return TriageEncounter.UrgencyLevel(rawValue: r) ?? .nonUrgent
    }

    // MARK: - Persistence

    func savePatients() {
        if let data = try? JSONEncoder().encode(patients) { defaults.set(data, forKey: "patients_v2") }
    }

    private func loadPatients() {
        if let data = defaults.data(forKey: "patients_v2"),
           let p = try? JSONDecoder().decode([Patient].self, from: data) { patients = p }
    }
}

enum AppError: LocalizedError {
    case apiError(String)
    var errorDescription: String? {
        if case .apiError(let m) = self { return "Error: \(m)" }
        return nil
    }
}

// Accepts any TLS certificate — needed for iOS 26 beta strict TLS enforcement
private class TLSBypassDelegate: NSObject, URLSessionDelegate {
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let serverTrust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}
