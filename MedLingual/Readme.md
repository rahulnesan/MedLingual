# MedLingual 

> *"Breaking the language barrier in emergency care — one conversation at a time."*

![Swift](https://img.shields.io/badge/Swift-5.9-orange?logo=swift)
![Platform](https://img.shields.io/badge/Platform-iOS-blue?logo=apple)
![License](https://img.shields.io/badge/License-MIT-green)
![Hackathon](https://img.shields.io/badge/HackKU-2026-red)


## The Problem

Every day, in emergency rooms across America and the world, patients die or suffer irreparable harm because their doctor couldn't understand them.

Professional interpreters cost **$60–150/hour**, take time to arrive, 
and aren't available at 2am in a rural ER.

**MedLingual is.**


## What It Does

MedLingual is an AI-powered, real-time multilingual medical triage assistant for iOS. A doctor opens the app, creates a patient session, and the screen becomes a two-mode interface, one for the doctor, one for the patient. The patient speaks in their language. The doctor reads structured clinical notes in English. Everything happens on one device, in one room, in real time.


## Core Features

###  Multilingual Conversation Loop
The patient speaks in their native language — Bengali, Spanish, Hindi, Tamil, Mandarin, French, Portuguese, Russian, Swahili, and more. 
MedLingual transcribes the speech, generates a medically appropriate follow-up question in the patient's language, and simultaneously produces an English summary for the doctor. No interpreter needed.

###  Automatic SOAP Note Generation
Every patient exchange builds a live SOAP note in the standard 
clinical format doctors use worldwide:
- **S** - Subjective: what the patient reported
- **O** - Objective: observable facts, flagged for physician completion
- **A** - Assessment: likely diagnosis or differential with a doctor's note section
- **P** - Plan: recommended next steps with a doctor's note section

###  Red Flag Triage Alarm
MedLingual continuously monitors every patient utterance for 
life-threatening keywords — chest pain, difficulty breathing, 
stroke, seizure, loss of consciousness, severe bleeding,overdose, 
and more. The moment a red flag is detected, a bold visual alert 
fires with an audio alarm on the doctor's screen. 
Critical patients are never accidentally deprioritized.

###  Doctor Follow-Up Loop
The doctor can type any follow-up question in English. MedLingual 
translates it into the patient's language, displays it on the patient portal, captures the response, and appends it to the SOAP note for the doctor. 
The clinical picture keeps building without starting over.

### Verification & Sign-Off
Before export, the doctor reviews each SOAP section with a 
checkbox confirmation. A human is always in the loop. 

### PDF Export & EHR-Ready Output
One tap generates a timestamped, signed PDF of the complete SOAP 
note, ready to attach to any EHR system, eliminating 10–15 minutes of manual data entry per patient encounter.

### Patient History Dashboard
Every session is saved with a triage priority tag:
- 🟢 Low Risk
- 🟡 Medium Risk  
- 🔴 Critical

The history screen doubles as a live triage dashboard for busy ERs.


## Tech Stack 

Languages

Swift — iOS app
JavaScript (Node.js) — backend server

Frameworks & Platforms

SwiftUI — UI framework
AVFoundation — audio session, text-to-speech
Speech (SFSpeechRecognizer) — voice recognition

Cloud & Backend

Vercel — backend hosting (serverless functions)
Google Gemini 2.5 Flash — AI translation, triage, SOAP generation

APIs

Google Gemini API — all AI calls (translation, triage questions, SOAP notes, severity assessment)

Storage

UserDefaults — local on-device storage for patients, encounters, doctor profile

Tools

Xcode — iOS development environment
Node.js — backend runtime

## Getting Started

### Prerequisites
- Xcode 15 or later
- iOS device or simulator
- A free Gemini API key from [aistudio.google.com](https://aistudio.google.com/u/2/spend?project=gen-lang-client-0076355828)

### Installation

```bash
git clone https://github.com/yourusername/MedLingual.git
cd MedLingual
open MedLingual.xcodeproj
```

### Configuration
1. Open `Services/AIService.swift`
2. Replace `YOUR_API_KEY` with your Gemini API key
3. Build and run on your device or simulator

## Built For

**HackKU 2026** — University of Kansas  
*General Track*


## Team

1. Rahul Nesan Jawahar Nesan. 

2. Disha Chakraborty. 


## License

MIT License — free to use, modify, and deploy.

------

*MedLingual does not replace clinical judgment. It is a communication and documentation assistant. All AI-generated content must be reviewed and verified by a licensed medical professional before use.*