//
//  Models.swift
//  MedLingual
//

import Foundation

// MARK: - Language

struct SupportedLanguage: Identifiable, Hashable, Codable {
    let id: String
    let displayName: String
    let flag: String

    static let all: [SupportedLanguage] = [
        SupportedLanguage(id: "en",      displayName: "English",              flag: "🇺🇸"),
        SupportedLanguage(id: "es",      displayName: "Spanish",              flag: "🇪🇸"),
        SupportedLanguage(id: "ta",      displayName: "Tamil",                flag: "🇮🇳"),
        SupportedLanguage(id: "bn",      displayName: "Bengali",              flag: "🇧🇩"),
        SupportedLanguage(id: "zh-Hans", displayName: "Chinese (Simplified)", flag: "🇨🇳"),
        SupportedLanguage(id: "fr",      displayName: "French",               flag: "🇫🇷"),
        SupportedLanguage(id: "ar",      displayName: "Arabic",               flag: "🇸🇦"),
        SupportedLanguage(id: "pt",      displayName: "Portuguese",           flag: "🇧🇷"),
        SupportedLanguage(id: "hi",      displayName: "Hindi",                flag: "🇮🇳"),
        SupportedLanguage(id: "ru",      displayName: "Russian",              flag: "🇷🇺"),
        SupportedLanguage(id: "ja",      displayName: "Japanese",             flag: "🇯🇵"),
        SupportedLanguage(id: "ko",      displayName: "Korean",               flag: "🇰🇷"),
        SupportedLanguage(id: "de",      displayName: "German",               flag: "🇩🇪"),
        SupportedLanguage(id: "it",      displayName: "Italian",              flag: "🇮🇹"),
        SupportedLanguage(id: "vi",      displayName: "Vietnamese",           flag: "🇻🇳"),
        SupportedLanguage(id: "tl",      displayName: "Tagalog",              flag: "🇵🇭"),
        SupportedLanguage(id: "so",      displayName: "Somali",               flag: "🇸🇴"),
    ]

    static func find(_ id: String) -> SupportedLanguage {
        all.first { $0.id == id } ?? SupportedLanguage(id: id, displayName: id, flag: "🌐")
    }
}

// MARK: - Patient

struct Patient: Identifiable, Codable {
    let id: UUID
    var name: String
    var age: Int
    var languageCode: String
    var createdAt: Date
    var encounters: [TriageEncounter]

    var language: SupportedLanguage { SupportedLanguage.find(languageCode) }
    var lastSeen: Date? { encounters.compactMap(\.endTime).max() }

    init(name: String, age: Int, languageCode: String) {
        self.id = UUID()
        self.name = name
        self.age = age
        self.languageCode = languageCode
        self.createdAt = Date()
        self.encounters = []
    }
}

// MARK: - Triage Turn

struct TriageTurn: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let speaker: Speaker
    let originalText: String
    let translatedText: String
    let originalLanguage: String
    let translatedLanguage: String

    enum Speaker: String, Codable {
        case provider
        case patient
    }

    init(speaker: Speaker,
         originalText: String,
         translatedText: String,
         originalLanguage: String,
         translatedLanguage: String) {
        self.id = UUID()
        self.timestamp = Date()
        self.speaker = speaker
        self.originalText = originalText
        self.translatedText = translatedText
        self.originalLanguage = originalLanguage
        self.translatedLanguage = translatedLanguage
    }
}

// MARK: - Triage Encounter

struct TriageEncounter: Identifiable, Codable {
    let id: UUID
    var startTime: Date
    var endTime: Date?
    var providerLanguage: String
    var patientLanguage: String
    var turns: [TriageTurn]
    var triageSummary: String?
    var urgencyLevel: UrgencyLevel?

    enum UrgencyLevel: String, Codable, CaseIterable {
        case immediate  = "Immediate"
        case urgent     = "Urgent"
        case lessUrgent = "Less Urgent"
        case nonUrgent  = "Non-Urgent"

        var color: String {
            switch self {
            case .immediate:  return "#FF3B30"
            case .urgent:     return "#FF9500"
            case .lessUrgent: return "#34C759"
            case .nonUrgent:  return "#007AFF"
            }
        }

        var sfSymbol: String {
            switch self {
            case .immediate:  return "exclamationmark.triangle.fill"
            case .urgent:     return "exclamationmark.circle.fill"
            case .lessUrgent: return "checkmark.circle.fill"
            case .nonUrgent:  return "info.circle.fill"
            }
        }
    }

    init(providerLanguage: String = "en", patientLanguage: String) {
        self.id = UUID()
        self.startTime = Date()
        self.providerLanguage = providerLanguage
        self.patientLanguage = patientLanguage
        self.turns = []
    }
}

// MARK: - Quick Phrase

struct QuickPhrase: Identifiable {
    let id = UUID()
    let category: String
    let english: String
    let sfSymbol: String

    static let all: [QuickPhrase] = [
        QuickPhrase(category: "Pain",      english: "Where does it hurt?",                        sfSymbol: "hand.point.up"),
        QuickPhrase(category: "Pain",      english: "On a scale of 1-10, how bad is the pain?",   sfSymbol: "chart.bar"),
        QuickPhrase(category: "Pain",      english: "Is the pain constant or does it come and go?", sfSymbol: "waveform"),
        QuickPhrase(category: "History",   english: "Do you have any allergies?",                  sfSymbol: "cross.circle"),
        QuickPhrase(category: "History",   english: "Are you taking any medications?",             sfSymbol: "pill"),
        QuickPhrase(category: "History",   english: "Do you have any chronic conditions?",         sfSymbol: "heart.text.square"),
        QuickPhrase(category: "Consent",   english: "I need to examine you.",                      sfSymbol: "stethoscope"),
        QuickPhrase(category: "Consent",   english: "Please sign this consent form.",              sfSymbol: "doc.text"),
        QuickPhrase(category: "Consent",   english: "I am going to take your blood pressure.",     sfSymbol: "gauge"),
        QuickPhrase(category: "Emergency", english: "Call 911 immediately.",                       sfSymbol: "phone.fill.arrow.up.right"),
        QuickPhrase(category: "Emergency", english: "You are safe. We are here to help.",          sfSymbol: "cross.case.fill"),
        QuickPhrase(category: "Emergency", english: "Do you have chest pain?",                     sfSymbol: "heart.fill"),
    ]

    static var categories: [String] { Array(Set(all.map(\.category))).sorted() }
}
