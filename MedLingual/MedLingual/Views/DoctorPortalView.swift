//
//  DoctorPortalView.swift
//  MedLingual
//

import SwiftUI
import Combine
import AVFoundation

// MARK: - SOAP Model

struct SOAPNote {
    var subjective:      String = ""  // all patient-reported symptoms
    var objective:       String = ""  // left blank for doctor
    var aiAssessment:    String = ""  // AI diagnosis
    var doctorAssessment:String = ""  // doctor fills in
    var aiPlan:          String = ""  // AI recommended plan
    var doctorPlan:      String = ""  // doctor fills in
}

// MARK: - Portal State

final class DoctorPortalState: ObservableObject {
    @Published var soap:                 SOAPNote = SOAPNote()
    @Published var urgencyLabel:         String   = ""
    @Published var urgencyColorHex:      String   = "888888"
    @Published var urgencyIcon:          String   = "circle.fill"
    @Published var isGenerating:         Bool     = false
    @Published var pendingDoctorQuestion:String?  = nil
    @Published var showPatientSession:   Bool     = false
    @Published var doctorFollowUpAnswer: String?  = nil

    var urgencyColor: Color { Color(hex: urgencyColorHex) }
}

// MARK: - DoctorPortalView

struct DoctorPortalView: View {
    @EnvironmentObject var session: TriageSession
    @StateObject private var state = DoctorPortalState()
    @Environment(\.dismiss) var dismiss

    @State private var doctorQuestion      = ""
    @State private var isSending           = false
    @State private var showExportSheet     = false
    @State private var exportURL: URL?     = nil
    @FocusState private var qFocused: Bool

    var patient: Patient? {
        session.patients.first { $0.id == session.activePatient?.id }
            ?? session.patients.first
    }

    var patientLang: SupportedLanguage {
        patient.map { SupportedLanguage.find($0.languageCode) } ?? .find("en")
    }

    // Collect all patient turns as a readable transcript
    var transcript: String {
        let enc = session.currentEncounter ?? session.patients.first?.encounters.first
        return enc?.turns.map { t in
            "\(t.speaker == .patient ? "Patient" : "AI"): \(t.originalText)"
        }.joined(separator: "\n") ?? ""
    }

    var body: some View {
        NavigationStack {
            Group {
                if state.isGenerating && state.soap.subjective.isEmpty {
                    loadingView
                } else {
                    scrollContent
                }
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Doctor's Portal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        exportPDF()
                    } label: {
                        Label("Export PDF", systemImage: "square.and.arrow.up")
                            .font(.subheadline)
                    }
                    .disabled(state.soap.subjective.isEmpty)
                }
            }
            .onAppear { generateAssessment() }
            .onChange(of: state.doctorFollowUpAnswer) { answer in
                if let answer {
                    regenerate(withAnswer: answer)
                }
            }
            .fullScreenCover(isPresented: $state.showPatientSession) {
                DoctorFollowUpPatientView(
                    portalState: state,
                    question: state.pendingDoctorQuestion ?? ""
                )
                .environmentObject(session)
            }
            .sheet(isPresented: $showExportSheet) {
                if let url = exportURL {
                    ShareSheet(url: url)
                }
            }
        }
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView().scaleEffect(1.4)
            Text("Generating clinical notes…")
                .font(.subheadline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Main scroll content

    private var scrollContent: some View {
        ScrollView {
            VStack(spacing: 20) {

                // ── Severity banner ──
                severityCard

                // ── S: Subjective ──
                soapSection(
                    letter: "S",
                    title: "Subjective",
                    subtitle: "Patient-reported symptoms",
                    color: brandBlue,
                    content: {
                        if state.soap.subjective.isEmpty {
                            Text("Generating…").foregroundColor(.secondary).font(.body)
                        } else {
                            Text(state.soap.subjective)
                                .font(.body).textSelection(.enabled)
                        }
                    }
                )

                // ── O: Objective ──
                soapSection(
                    letter: "O",
                    title: "Objective",
                    subtitle: "To be filled by doctor",
                    color: Color(.systemGray),
                    content: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Vitals, physical exam, lab results:")
                                .font(.caption).foregroundColor(.secondary)
                            TextEditor(text: $state.soap.objective)
                                .font(.body)
                                .frame(minHeight: 80)
                                .padding(8)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                )

                // ── A: Assessment ──
                soapSection(
                    letter: "A",
                    title: "Assessment",
                    subtitle: "Diagnosis / impression",
                    color: Color(hex: "FF9500"),
                    content: {
                        VStack(alignment: .leading, spacing: 12) {
                            // AI assessment
                            VStack(alignment: .leading, spacing: 4) {
                                Label("AI Assessment", systemImage: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(Color(hex: "FF9500"))
                                if state.soap.aiAssessment.isEmpty {
                                    Text("Generating…").foregroundColor(.secondary).font(.body)
                                } else {
                                    Text(state.soap.aiAssessment)
                                        .font(.body).textSelection(.enabled)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(hex: "FF9500").opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            // Doctor's assessment
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Doctor's Notes", systemImage: "pencil")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.secondary)
                                TextEditor(text: $state.soap.doctorAssessment)
                                    .font(.body)
                                    .frame(minHeight: 70)
                                    .padding(8)
                                    .background(Color(.secondarySystemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                )

                // ── P: Plan ──
                soapSection(
                    letter: "P",
                    title: "Plan",
                    subtitle: "Management plan",
                    color: Color(red: 0.13, green: 0.55, blue: 0.38),
                    content: {
                        VStack(alignment: .leading, spacing: 12) {
                            // AI plan
                            VStack(alignment: .leading, spacing: 4) {
                                Label("AI Recommended Plan", systemImage: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(Color(red: 0.13, green: 0.55, blue: 0.38))
                                if state.soap.aiPlan.isEmpty {
                                    Text("Generating…").foregroundColor(.secondary).font(.body)
                                } else {
                                    Text(state.soap.aiPlan)
                                        .font(.body).textSelection(.enabled)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(red: 0.13, green: 0.55, blue: 0.38).opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            // Doctor's plan
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Doctor's Plan", systemImage: "pencil")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.secondary)
                                TextEditor(text: $state.soap.doctorPlan)
                                    .font(.body)
                                    .frame(minHeight: 70)
                                    .padding(8)
                                    .background(Color(.secondarySystemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                )

                // ── Doctor follow-up question ──
                followUpCard

                // Follow-up answer silently regenerates SOAP — no separate card shown

                // ── Export button ──
                Button { exportPDF() } label: {
                    Label("Export as PDF", systemImage: "arrow.down.doc.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(brandBlue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(state.soap.subjective.isEmpty)
                .padding(.bottom, 8)
            }
            .padding()
        }
    }

    // MARK: - SOAP section builder

    @ViewBuilder
    private func soapSection<Content: View>(
        letter: String,
        title: String,
        subtitle: String,
        color: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(color).frame(width: 30, height: 30)
                    Text(letter)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(subtitle).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(color.opacity(0.08))

            // Body
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(16)
            .background(Color(.systemBackground))
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    // MARK: - Severity card

    private var severityCard: some View {
        VStack(spacing: 8) {
            if state.doctorFollowUpAnswer != nil && !state.isGenerating {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(Color(red: 0.13, green: 0.55, blue: 0.38))
                    Text("SOAP notes updated with patient's follow-up answer")
                        .font(.caption.weight(.medium))
                        .foregroundColor(Color(red: 0.13, green: 0.55, blue: 0.38))
                    Spacer()
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color(red: 0.13, green: 0.55, blue: 0.38).opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(state.urgencyColor.opacity(0.15))
                    .frame(width: 56, height: 56)
                Image(systemName: state.urgencyIcon)
                    .font(.system(size: 24))
                    .foregroundColor(state.urgencyColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(state.urgencyLabel.isEmpty ? "Analysing…" : state.urgencyLabel)
                    .font(.title3.weight(.bold))
                    .foregroundColor(state.urgencyColor)
                if let p = patient {
                    Text("\(p.name)  ·  \(p.age) yrs  ·  \(p.language.flag) \(p.language.displayName)")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer()
            if state.isGenerating {
                ProgressView().scaleEffect(0.8)
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(state.urgencyColor.opacity(0.4), lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
        } // end VStack
    }

    // MARK: - Follow-up card

    private var followUpCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: "stethoscope").foregroundColor(brandBlue).font(.system(size: 14))
                Text("Send follow-up to patient")
                    .font(.subheadline.weight(.semibold)).foregroundColor(brandBlue)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(brandBlue.opacity(0.08))

            VStack(spacing: 12) {
                Text("AI will translate into \(patientLang.flag) \(patientLang.displayName) and ask the patient.")
                    .font(.caption).foregroundColor(.secondary)

                ZStack(alignment: .topLeading) {
                    if doctorQuestion.isEmpty {
                        Text("Type your question in English…")
                            .font(.body).foregroundColor(Color(.placeholderText))
                            .padding(.horizontal, 12).padding(.top, 10)
                    }
                    TextEditor(text: $doctorQuestion)
                        .focused($qFocused)
                        .font(.body)
                        .frame(minHeight: 80)
                        .padding(.horizontal, 8)
                        .scrollContentBackground(.hidden)
                }
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(brandBlue.opacity(0.3), lineWidth: 1))

                Button { sendQuestion() } label: {
                    HStack(spacing: 8) {
                        if isSending { ProgressView().scaleEffect(0.8).tint(.white) }
                        else { Image(systemName: "paperplane.fill") }
                        Text(isSending ? "Opening patient portal…" : "Send to Patient").font(.headline)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(doctorQuestion.trimmingCharacters(in: .whitespaces).isEmpty ? Color(.systemGray4) : brandBlue)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(doctorQuestion.trimmingCharacters(in: .whitespaces).isEmpty || isSending)
            }
            .padding(16)
            .background(Color(.systemBackground))
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }



    // MARK: - Generate assessment

    private func generateAssessment() {
        let enc = session.currentEncounter ?? session.patients.first?.encounters.first
        guard let enc else { return }
        state.isGenerating = true

        // Build full transcript — every patient message
        let patientLines = enc.turns
            .filter { $0.speaker == .patient }
            .map { $0.originalText }
            .joined(separator: "\n")

        let fullDialog = enc.turns.map {
            "\($0.speaker == .patient ? "Patient" : "AI"): \($0.originalText)"
        }.joined(separator: "\n")

        Task {
            async let urgency   = generateUrgency(dialog: fullDialog)
            async let subjective = generateSubjective(patientLines: patientLines)
            async let aiAssess  = generateAISection(
                system: "You are an emergency physician. Based on the triage conversation, provide a brief clinical assessment (working diagnosis and reasoning). Be concise and clinical. 2-3 sentences.",
                dialog: fullDialog)
            async let aiPlan    = generateAISection(
                system: "You are an emergency physician. Based on the triage conversation, list recommended next steps and management plan. Use bullet points. Be concise.",
                dialog: fullDialog)

            let (u, s, a, p) = await (urgency, subjective, aiAssess, aiPlan)

            await MainActor.run {
                state.urgencyLabel    = u.label
                state.urgencyColorHex = u.colorHex
                state.urgencyIcon     = u.icon
                state.soap.subjective = s
                state.soap.aiAssessment = a
                state.soap.aiPlan     = p
                state.isGenerating    = false
            }
        }
    }

    private func generateSubjective(patientLines: String) async -> String {
        return (try? await session.callGemini(
            system: """
You are a medical scribe writing in ENGLISH ONLY.
The following are patient-reported symptoms from a triage session (may be in any language).
Translate everything into English and write a complete Subjective section for a clinical SOAP note.
Include ALL reported symptoms: chief complaint, onset, duration, severity, location, associated symptoms, relevant history.
Do NOT omit anything the patient mentioned.
Write in formal clinical third person (e.g. "Patient reports...").
Output ONLY the English subjective text. No labels, no headers.
""",
            user: patientLines
        )) ?? patientLines
    }

    private func generateAISection(system: String, dialog: String) async -> String {
        let englishSystem = system + "\n\nIMPORTANT: Write ONLY in English regardless of the language of the conversation. This is a clinical medical document."
        return (try? await session.callGemini(system: englishSystem, user: dialog)) ?? ""
    }

    private func generateUrgency(dialog: String) async -> (label: String, colorHex: String, icon: String) {
        let result = (try? await session.callGemini(
            system: "Classify this triage as exactly one of: CRITICAL, HIGH, MEDIUM, LOW. Reply with ONLY that word.",
            user: dialog
        )) ?? "MEDIUM"

        switch result.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "CRITICAL": return ("CRITICAL",       "FF3B30", "exclamationmark.triangle.fill")
        case "HIGH":     return ("HIGH PRIORITY",  "FF9500", "exclamationmark.circle.fill")
        case "LOW":      return ("LOW PRIORITY",   "34C759", "checkmark.circle.fill")
        default:         return ("MEDIUM PRIORITY","F2C200", "minus.circle.fill")
        }
    }

    private func sendQuestion() {
        let q = doctorQuestion.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        isSending = true
        state.pendingDoctorQuestion = q
        doctorQuestion = ""
        qFocused = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isSending = false
            state.showPatientSession = true
        }
    }

    private func regenerate(withAnswer answer: String) {
        let enc = session.currentEncounter ?? session.patients.first?.encounters.first
        guard let enc else { return }
        state.isGenerating = true

        let patientLines = enc.turns
            .filter { $0.speaker == .patient }
            .map { $0.originalText }
            .joined(separator: "\n")
            + "\nAdditional answer: \(answer)"

        let fullDialog = enc.turns.map {
            "\($0.speaker == .patient ? "Patient" : "AI"): \($0.originalText)"
        }.joined(separator: "\n")
            + "\nDoctor asked: \(state.pendingDoctorQuestion ?? "")\nPatient answered: \(answer)"

        Task {
            async let urgency  = generateUrgency(dialog: fullDialog)
            async let subj     = generateSubjective(patientLines: patientLines)
            async let aiAssess = generateAISection(
                system: "You are an emergency physician. Update the clinical assessment based on all information including the new patient answer. Be concise and clinical. 2-3 sentences.",
                dialog: fullDialog)
            async let aiPlan   = generateAISection(
                system: "You are an emergency physician. Update the management plan based on all patient information. Use bullet points. Be concise.",
                dialog: fullDialog)

            let (u, s, a, p) = await (urgency, subj, aiAssess, aiPlan)
            await MainActor.run {
                state.urgencyLabel      = u.label
                state.urgencyColorHex   = u.colorHex
                state.urgencyIcon       = u.icon
                state.soap.subjective   = s
                state.soap.aiAssessment = a
                state.soap.aiPlan       = p
                state.isGenerating      = false
            }
        }
    }

    // MARK: - PDF Export

    @MainActor
    private func exportPDF() {
        let soap        = state.soap
        let urgLabel    = state.urgencyLabel
        let urgHex      = state.urgencyColorHex
        let pName       = patient?.name ?? "Unknown"
        let pAge        = patient?.age ?? 0
        let pLang       = patient?.language.displayName ?? ""
        let dateStr     = Date().formatted(date: .long, time: .shortened)

        let patientName = pName.replacingOccurrences(of: " ", with: "_")
        let fileDate    = Date().formatted(.dateTime.day().month().year())
        let tmpURL      = FileManager.default.temporaryDirectory
            .appendingPathComponent("MedLingual_\(patientName)_\(fileDate).pdf")

        let pdfData = buildPDF(
            soap: soap, urgencyLabel: urgLabel, urgencyHex: urgHex,
            patientName: pName, patientAge: pAge, patientLang: pLang, dateString: dateStr
        )
        try? pdfData.write(to: tmpURL)
        exportURL       = tmpURL
        showExportSheet = true
    }

    private func buildPDF(
        soap: SOAPNote,
        urgencyLabel: String, urgencyHex: String,
        patientName: String, patientAge: Int, patientLang: String,
        dateString: String
    ) -> Data {
        let pageWidth:  CGFloat = 612
        let pageHeight: CGFloat = 792
        let margin:     CGFloat = 48
        let cw = pageWidth - margin * 2

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))

        return renderer.pdfData { ctx in
            // Colors declared inside closure to avoid capture-before-declaration
            let black     = UIColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1)
            let darkGray  = UIColor(red: 0.3,  green: 0.3,  blue: 0.3,  alpha: 1)
            let midGray   = UIColor(red: 0.55, green: 0.55, blue: 0.55, alpha: 1)
            let lightGray = UIColor(red: 0.88, green: 0.88, blue: 0.88, alpha: 1)
            var y: CGFloat = margin

            // ── Helper: new page if needed ──
            func checkPage() {
                if y > pageHeight - 80 {
                    ctx.beginPage()
                    y = margin
                }
            }

            func drawHRule(color: UIColor = lightGray, thickness: CGFloat = 0.75) {
                let p = UIBezierPath()
                p.move(to: CGPoint(x: margin, y: y))
                p.addLine(to: CGPoint(x: pageWidth - margin, y: y))
                color.setStroke(); p.lineWidth = thickness; p.stroke()
                y += 10
            }

            func textHeight(_ text: String, font: UIFont, width: CGFloat) -> CGFloat {
                let attr = NSAttributedString(string: text, attributes: [.font: font])
                return attr.boundingRect(with: CGSize(width: width, height: 9999),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height
            }

            func drawWrapped(_ text: String, font: UIFont, color: UIColor,
                             x: CGFloat, width: CGFloat, lineSpacing: CGFloat = 4) {
                let ps = NSMutableParagraphStyle()
                ps.lineSpacing = lineSpacing
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: ps]
                let str = NSAttributedString(string: text, attributes: attrs)
                let h = str.boundingRect(with: CGSize(width: width, height: 9999),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height
                checkPage()
                str.draw(in: CGRect(x: x, y: y, width: width, height: h + 4))
                y += h + lineSpacing + 2
            }

            func drawSectionHeader(_ letter: String, _ title: String, _ subtitle: String, hex: String) {
                checkPage()
                y += 6
                // Full-width header bar
                let barRect = CGRect(x: margin, y: y, width: cw, height: 32)
                let barPath = UIBezierPath(roundedRect: barRect, cornerRadius: 4)
                UIColor(hex: hex).withAlphaComponent(0.15).setFill()
                barPath.fill()
                UIColor(hex: hex).setStroke(); barPath.lineWidth = 1; barPath.stroke()

                // Letter badge
                let badgeRect = CGRect(x: margin + 6, y: y + 4, width: 24, height: 24)
                let badgePath = UIBezierPath(ovalIn: badgeRect)
                UIColor(hex: hex).setFill(); badgePath.fill()
                let la: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 13),
                                                          .foregroundColor: UIColor.white]
                let ls = NSAttributedString(string: letter, attributes: la)
                let lsz = ls.size()
                ls.draw(at: CGPoint(x: margin + 6 + (24 - lsz.width)/2, y: y + 4 + (24 - lsz.height)/2))

                // Title
                let ta: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 13),
                                                          .foregroundColor: UIColor(hex: hex)]
                NSAttributedString(string: title, attributes: ta)
                    .draw(at: CGPoint(x: margin + 36, y: y + 5))

                // Subtitle
                let sa: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10),
                                                          .foregroundColor: darkGray]
                NSAttributedString(string: subtitle, attributes: sa)
                    .draw(at: CGPoint(x: margin + 36, y: y + 19))
                y += 40
            }

            func drawSubBlock(_ label: String, _ text: String, accentHex: String? = nil) {
                checkPage()
                let bodyText = text.isEmpty ? "(To be completed by doctor)" : text
                let bodyFont = UIFont.systemFont(ofSize: 12)
                let bodyColor = text.isEmpty ? midGray : black
                let bh = textHeight(bodyText, font: bodyFont, width: cw - 24)

                // Background fill for AI sections
                if let hex = accentHex, !text.isEmpty {
                    let bgRect = CGRect(x: margin + 8, y: y - 2, width: cw - 8, height: bh + 28)
                    let bgPath = UIBezierPath(roundedRect: bgRect, cornerRadius: 6)
                    UIColor(hex: hex).withAlphaComponent(0.07).setFill()
                    bgPath.fill()
                    UIColor(hex: hex).withAlphaComponent(0.25).setStroke()
                    bgPath.lineWidth = 0.5; bgPath.stroke()
                }

                // Label
                let la: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 10),
                                                          .foregroundColor: darkGray]
                NSAttributedString(string: label.uppercased(), attributes: la)
                    .draw(at: CGPoint(x: margin + 16, y: y))
                y += 15

                // Body
                drawWrapped(bodyText, font: bodyFont, color: bodyColor, x: margin + 16, width: cw - 24)
                y += 6
            }

            // ════ START PAGE ════
            ctx.beginPage()

            // ── Blue accent bar at top ──
            let topBar = CGRect(x: 0, y: 0, width: pageWidth, height: 6)
            UIColor(hex: "1B6CA8").setFill()
            UIBezierPath(rect: topBar).fill()
            y = 24

            // ── Title ──
            let titleA: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 22), .foregroundColor: black]
            NSAttributedString(string: "MedLingual", attributes: titleA).draw(at: CGPoint(x: margin, y: y))
            let subTA: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: darkGray]
            NSAttributedString(string: "AI Medical Triage Report", attributes: subTA)
                .draw(at: CGPoint(x: margin, y: y + 26))

            // Date top right
            let dateA: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: midGray]
            let dateS = NSAttributedString(string: dateString, attributes: dateA)
            let dateSz = dateS.size()
            dateS.draw(at: CGPoint(x: pageWidth - margin - dateSz.width, y: y + 4))
            y += 48

            // ── Patient info row ──
            let infoA: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: darkGray]
            let infoS = "Patient: \(patientName)   |   Age: \(patientAge) years   |   Language: \(patientLang)"
            NSAttributedString(string: infoS, attributes: infoA).draw(at: CGPoint(x: margin, y: y))
            y += 18
            drawHRule(color: UIColor(hex: "1B6CA8"), thickness: 1.5)

            // ── Severity badge ──
            let urgC = UIColor(hex: urgencyHex)
            let sevRect = CGRect(x: margin, y: y, width: cw, height: 38)
            let sevPath = UIBezierPath(roundedRect: sevRect, cornerRadius: 6)
            urgC.withAlphaComponent(0.18).setFill(); sevPath.fill()
            urgC.setStroke(); sevPath.lineWidth = 1.2; sevPath.stroke()
            let sevA: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 14), .foregroundColor: urgC]
            let sevS = NSAttributedString(string: "SEVERITY ASSESSMENT:  \(urgencyLabel)", attributes: sevA)
            let sevSz = sevS.size()
            sevS.draw(at: CGPoint(x: margin + 14, y: y + (38 - sevSz.height)/2))
            y += 52
            drawHRule()

            // ── S: Subjective ──
            drawSectionHeader("S", "Subjective", "All patient-reported symptoms — complete account", hex: "1B6CA8")
            let subjText = soap.subjective.isEmpty ? "No patient data recorded." : soap.subjective
            drawWrapped(subjText, font: .systemFont(ofSize: 12), color: soap.subjective.isEmpty ? midGray : black,
                        x: margin + 16, width: cw - 24, lineSpacing: 3)
            y += 4; drawHRule()

            // ── O: Objective ──
            drawSectionHeader("O", "Objective", "Physical examination, vitals & investigations — doctor to complete", hex: "555555")
            let objText = soap.objective.isEmpty ? "(To be completed by the examining physician)" : soap.objective
            drawWrapped(objText, font: .systemFont(ofSize: 12), color: soap.objective.isEmpty ? midGray : black,
                        x: margin + 16, width: cw - 24, lineSpacing: 3)
            y += 4; drawHRule()

            // ── A: Assessment ──
            drawSectionHeader("A", "Assessment", "Clinical diagnosis & impression", hex: "CC7700")
            drawSubBlock("AI Assessment", soap.aiAssessment, accentHex: "FF9500")
            drawSubBlock("Doctor's Notes", soap.doctorAssessment)
            drawHRule()

            // ── P: Plan ──
            drawSectionHeader("P", "Plan", "Management plan & next steps", hex: "1A7A42")
            drawSubBlock("AI Recommended Plan", soap.aiPlan, accentHex: "34C759")
            drawSubBlock("Doctor's Plan", soap.doctorPlan)
            drawHRule()

            // ── Footer ──
            let footRect = CGRect(x: margin, y: pageHeight - 36, width: cw, height: 24)
            let footA: [NSAttributedString.Key: Any] = [.font: UIFont.italicSystemFont(ofSize: 9), .foregroundColor: midGray]
            NSAttributedString(
                string: "CONFIDENTIAL — Generated by MedLingual AI Triage System. For clinical use only. Always verify with a qualified medical professional.",
                attributes: footA
            ).draw(in: footRect)

            // Bottom accent line
            UIColor(hex: "1B6CA8").withAlphaComponent(0.4).setFill()
            UIBezierPath(rect: CGRect(x: 0, y: pageHeight - 4, width: pageWidth, height: 4)).fill()
        }
    }
}

// MARK: - UIColor hex helper (for PDF rendering)

extension UIColor {
    convenience init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255
        let g = CGFloat((int >> 8)  & 0xFF) / 255
        let b = CGFloat(int         & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: 1)
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - Doctor Follow-Up Patient View

struct DoctorFollowUpPatientView: View {
    @EnvironmentObject var session: TriageSession
    @ObservedObject var portalState: DoctorPortalState
    let question: String

    @State private var translatedQuestion = ""
    @State private var isTranslating      = true
    @State private var isListening        = false
    @State private var liveText           = ""
    @State private var patientAnswer      = ""
    @State private var pulse              = false
    @State private var isDone             = false

    private let green = Color(red: 0.13, green: 0.55, blue: 0.38)

    var patientLang: SupportedLanguage {
        session.activePatient.map { SupportedLanguage.find($0.languageCode) }
            ?? session.patients.first.map { SupportedLanguage.find($0.languageCode) }
            ?? .find("en")
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer(minLength: 20)
                        aiQuestionBubble
                        if !patientAnswer.isEmpty { patientAnswerBubble }
                        if isListening && !liveText.isEmpty { liveBubble }
                    }
                    .padding(.bottom, 20)
                }
                Divider()
                if isDone { donePanel } else { micPanel }
            }
        }
        .onAppear { translateAndSpeak() }
        .onChange(of: isListening) { active in
            pulse = false
            if active { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { pulse = true } }
        }
    }

    private var header: some View {
        HStack {
            VStack(spacing: 2) {
                Text(session.activePatient?.name ?? session.patients.first?.name ?? "Patient")
                    .font(.subheadline.weight(.semibold))
                Text(patientLang.flag + "  " + patientLang.displayName)
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Text("Doctor's question")
                .font(.caption.weight(.medium)).foregroundColor(.secondary)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(brandBlue.opacity(0.1)).clipShape(Capsule())
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Color(.systemBackground))
        .overlay(Divider(), alignment: .bottom)
    }

    private var aiQuestionBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ZStack {
                Circle().fill(green.opacity(0.15)).frame(width: 34, height: 34)
                Image(systemName: "stethoscope")
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(green)
            }
            if isTranslating {
                HStack(spacing: 6) {
                    ProgressView().scaleEffect(0.7)
                    Text("Translating to \(patientLang.displayName)…")
                        .font(.body).foregroundColor(.secondary)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedCornerShape(radius: 20, corners: [.topLeft, .topRight, .bottomRight]))
            } else {
                Text(translatedQuestion)
                    .font(.body)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedCornerShape(radius: 20, corners: [.topLeft, .topRight, .bottomRight]))
            }
            Spacer(minLength: 56)
        }
        .padding(.horizontal, 12)
    }

    private var patientAnswerBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Spacer(minLength: 56)
            Text(patientAnswer)
                .font(.body).foregroundColor(.white)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(green)
                .clipShape(RoundedCornerShape(radius: 20, corners: [.topLeft, .topRight, .bottomLeft]))
            ZStack {
                Circle().fill(green).frame(width: 34, height: 34)
                Image(systemName: "person.fill").font(.system(size: 14)).foregroundColor(.white)
            }
        }
        .padding(.horizontal, 12)
    }

    private var liveBubble: some View {
        HStack {
            Spacer()
            Text(liveText)
                .font(.body).foregroundColor(.secondary)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedCornerShape(radius: 18, corners: [.topLeft, .topRight, .bottomLeft]))
                .padding(.trailing, 12)
        }
    }

    private var donePanel: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44)).foregroundColor(green)
            Text("Answer recorded").font(.headline)
            Button {
                portalState.showPatientSession = false
            } label: {
                Text("Back to Doctor's Portal")
                    .font(.headline).frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(brandBlue).foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal)
        }
        .padding(20)
    }

    private var micPanel: some View {
        VStack(spacing: 10) {
            ZStack {
                if isListening {
                    Circle()
                        .stroke(green.opacity(0.18), lineWidth: 20)
                        .frame(width: 100, height: 100)
                        .scaleEffect(pulse ? 1.4 : 1.0)
                        .opacity(pulse ? 0 : 1.0)
                        .animation(.easeOut(duration: 0.9).repeatForever(autoreverses: false), value: pulse)
                }
                Button {
                    isListening ? stopAndProcess() : startListening()
                } label: {
                    Circle()
                        .fill(isListening ? green : Color(.secondarySystemBackground))
                        .frame(width: 78, height: 78)
                        .shadow(color: isListening ? green.opacity(0.35) : .black.opacity(0.07),
                                radius: isListening ? 14 : 4, y: 3)
                        .overlay(
                            Image(systemName: isListening ? "stop.fill" : "mic.fill")
                                .font(.system(size: 28, weight: .medium))
                                .foregroundColor(isListening ? .white : green)
                        )
                }
                .buttonStyle(.plain)
                .disabled(isTranslating)
            }
            .frame(height: 104)
            Text(isListening ? "Listening — tap to stop" : "Tap the mic to answer")
                .font(.caption.weight(.medium))
                .foregroundColor(isListening ? green : .secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
    }

    // MARK: - Actions

    private func translateAndSpeak() {
        isTranslating = true
        let lang     = patientLang.displayName
        let langCode = patientLang.id

        Task {
            // Translate the doctor's question to patient language
            let translated: String
            if langCode == "en" {
                translated = question
            } else {
                translated = (try? await session.callGemini(
                    system: "You are a medical translator. Translate into \(lang). Output ONLY the \(lang) translation. Do not output English.",
                    user: question
                )) ?? question
            }
            await MainActor.run {
                translatedQuestion = translated
                isTranslating      = false
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            await MainActor.run { session.speakText(translated, in: langCode) }
        }
    }

    private func startListening() {
        guard !isTranslating else { return }
        if session.synthesizer.isSpeaking {
            session.synthesizer.stopSpeaking(at: .immediate)
            session.isSpeaking = false
        }
        isListening = true
        liveText    = ""
        session.startListeningForPatient(
            languageCode: patientLang.id,
            onPartial: { partial in self.liveText = partial },
            onFinal: { final in
                self.isListening = false
                self.liveText    = ""
                let trimmed = final.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return }
                self.processAnswer(trimmed)
            }
        )
    }

    private func stopAndProcess() {
        session.stopListening()
        isListening = false
        let captured = liveText.trimmingCharacters(in: .whitespaces)
        liveText = ""
        guard !captured.isEmpty else { return }
        processAnswer(captured)
    }

    private func processAnswer(_ englishAnswer: String) {
        Task {
            let displayAnswer: String
            if patientLang.id == "en" {
                displayAnswer = englishAnswer
            } else {
                displayAnswer = (try? await session.callGemini(
                    system: "Translate into \(patientLang.displayName). Output ONLY the translation.",
                    user: englishAnswer
                )) ?? englishAnswer
            }
            session.addPatientTurn(
                originalText: displayAnswer,
                translatedText: englishAnswer,
                originalLanguage: patientLang.id
            )
            await MainActor.run {
                patientAnswer = displayAnswer
                portalState.doctorFollowUpAnswer = englishAnswer
                isDone = true
            }
        }
    }
}
