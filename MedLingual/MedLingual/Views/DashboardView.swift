//
//  DashboardView.swift
//  MedLingual
//
//  Patient list dashboard + Add Patient sheet
//

import SwiftUI

// MARK: - Dashboard

struct DashboardView: View {
    @EnvironmentObject var session: TriageSession
    @State private var showAddPatient = false
    @State private var selectedPatient: Patient?
    @State private var searchText = ""

    var filtered: [Patient] {
        if searchText.isEmpty { return session.patients }
        return session.patients.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()

                if session.patients.isEmpty {
                    emptyState
                } else {
                    patientList
                }
            }
            .navigationTitle("Patients")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddPatient = true
                    } label: {
                        Label("New Patient", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(brandBlue)
                    }
                }
            }
            .sheet(isPresented: $showAddPatient) {
                AddPatientView(isPresented: $showAddPatient)
            }
            .sheet(item: $selectedPatient) { patient in
                PatientDetailView(patient: patient)
            }
        }
    }

    // MARK: - Patient List

    private var patientList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search patients", text: $searchText)
                        .autocorrectionDisabled()
                }
                .padding(11)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
                .padding(.top, 4)

                if filtered.isEmpty {
                    Text("No results for \"\(searchText)\"")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.top, 40)
                } else {
                    ForEach(filtered) { patient in
                        PatientCard(patient: patient)
                            .padding(.horizontal)
                            .onTapGesture { selectedPatient = patient }
                            .contextMenu {
                                Button(role: .destructive) {
                                    session.deletePatient(patient)
                                } label: {
                                    Label("Delete Patient", systemImage: "trash")
                                }
                            }
                    }
                }
            }
            .padding(.bottom, 20)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(brandBlue.opacity(0.1))
                    .frame(width: 100, height: 100)
                Image(systemName: "person.2.fill")
                    .font(.system(size: 40))
                    .foregroundColor(brandBlue.opacity(0.5))
            }
            VStack(spacing: 8) {
                Text("No patients yet")
                    .font(.title3.weight(.semibold))
                Text("Tap \"New Patient\" to add your first patient\nand begin a triage session.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                showAddPatient = true
            } label: {
                Label("Add First Patient", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 13)
                    .background(brandBlue)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                    .shadow(color: brandBlue.opacity(0.35), radius: 10, y: 4)
            }
        }
        .padding()
    }
}

// MARK: - Patient Card

struct PatientCard: View {
    let patient: Patient

    var initials: String {
        patient.name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
            .joined()
            .uppercased()
    }

    var lastSeenText: String {
        guard let d = patient.lastSeen else { return "No sessions yet" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return "Last seen \(f.localizedString(for: d, relativeTo: Date()))"
    }

    var body: some View {
        HStack(spacing: 14) {
            // Avatar
            ZStack {
                Circle()
                    .fill(brandBlue.opacity(0.15))
                    .frame(width: 52, height: 52)
                Text(initials.isEmpty ? "?" : initials)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(brandBlue)
            }

            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(patient.name)
                        .font(.headline)
                    Spacer()
                    Text(patient.language.flag + " " + patient.language.displayName)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(brandBlue.opacity(0.1))
                        .foregroundColor(brandBlue)
                        .clipShape(Capsule())
                }
                HStack(spacing: 10) {
                    Label("\(patient.age) yrs", systemImage: "person")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("·")
                        .foregroundColor(.secondary)
                    Label("\(patient.encounters.count) session\(patient.encounters.count == 1 ? "" : "s")",
                          systemImage: "waveform.path.ecg")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text(lastSeenText)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
    }
}

// MARK: - Add Patient Sheet

struct AddPatientView: View {
    @EnvironmentObject var session: TriageSession
    @Binding var isPresented: Bool

    @State private var name = ""
    @State private var ageText = ""
    @State private var selectedLanguage = SupportedLanguage.find("es")
    @State private var showLanguagePicker = false
    @State private var startSessionImmediately = true
    @State private var navigateToSession = false

    @FocusState private var focusedField: Field?
    enum Field { case name, age }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        Int(ageText) != nil
    }

    var body: some View {
        NavigationStack {
            // Use Form — it handles keyboard avoidance natively
            Form {
                // ── Header ──
                Section {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(brandBlue.opacity(0.12))
                                .frame(width: 72, height: 72)
                            Image(systemName: "person.badge.plus")
                                .font(.system(size: 30))
                                .foregroundColor(brandBlue)
                        }
                        Text("New Patient")
                            .font(.title2.weight(.bold))
                        Text("Enter patient details to begin")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                // ── Patient details ──
                Section {
                    // Full Name
                    HStack(spacing: 12) {
                        Image(systemName: "person")
                            .foregroundColor(brandBlue)
                            .frame(width: 24)
                        TextField("Full name  (e.g. Maria Garcia)", text: $name)
                            .focused($focusedField, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .age }
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.words)
                    }

                    // Age
                    HStack(spacing: 12) {
                        Image(systemName: "calendar")
                            .foregroundColor(brandBlue)
                            .frame(width: 24)
                        TextField("Age  (e.g. 34)", text: $ageText)
                            .focused($focusedField, equals: .age)
                            .keyboardType(.numberPad)
                            .submitLabel(.done)
                            .onSubmit { focusedField = nil }
                    }

                    // Language
                    Button {
                        focusedField = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            showLanguagePicker = true
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "globe")
                                .foregroundColor(brandBlue)
                                .frame(width: 24)
                            Text("Language")
                                .foregroundColor(.primary)
                            Spacer()
                            Text("\(selectedLanguage.flag) \(selectedLanguage.displayName)")
                                .foregroundColor(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }

                // ── Options ──
                Section {
                    Toggle(isOn: $startSessionImmediately) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Start session immediately")
                                .font(.subheadline.weight(.medium))
                            Text("Go straight to the triage session")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(brandBlue)
                }

                // ── CTA ──
                Section {
                    Button {
                        focusedField = nil
                        saveAndProceed()
                    } label: {
                        HStack {
                            Spacer()
                            Label(
                                startSessionImmediately ? "Add & Start Session" : "Add Patient",
                                systemImage: startSessionImmediately ? "play.fill" : "checkmark"
                            )
                            .font(.headline)
                            .foregroundColor(isValid ? .white : Color(.systemGray2))
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(isValid ? brandBlue : Color(.systemGray5))
                    )
                    .disabled(!isValid)
                }
            }
            .navigationTitle("New Patient")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { isPresented = false }
                }
                // Done button above number pad keyboard
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(brandBlue)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    focusedField = .name
                }
            }
            .sheet(isPresented: $showLanguagePicker) {
                LanguagePickerForPatient(selected: $selectedLanguage)
            }
            .navigationDestination(isPresented: $navigateToSession) {
                PatientSessionView()
                    .navigationBarBackButtonHidden(true)
            }
        }
    }

    private func saveAndProceed() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard let age = Int(ageText), !trimmed.isEmpty else { return }
        let patient = Patient(name: trimmed, age: age, languageCode: selectedLanguage.id)
        session.addPatient(patient)
        if startSessionImmediately {
            session.startEncounter(for: patient)
            navigateToSession = true
        } else {
            isPresented = false
        }
    }
}

// MARK: - Inline Language Picker (for Add Patient)

struct LanguagePickerForPatient: View {
    @Binding var selected: SupportedLanguage
    @Environment(\.dismiss) var dismiss
    @State private var search = ""

    var filtered: [SupportedLanguage] {
        search.isEmpty ? SupportedLanguage.all
        : SupportedLanguage.all.filter {
            $0.displayName.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { lang in
                Button {
                    selected = lang
                    dismiss()
                } label: {
                    HStack {
                        Text(lang.flag).font(.title2)
                        Text(lang.displayName).foregroundColor(.primary)
                        Spacer()
                        if lang.id == selected.id {
                            Image(systemName: "checkmark").foregroundColor(.accentColor)
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Search languages")
            .navigationTitle("Patient Language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Patient Detail (history of sessions)

struct PatientDetailView: View {
    @EnvironmentObject var session: TriageSession
    @Environment(\.dismiss) var dismiss
    let patient: Patient

    var currentPatient: Patient {
        session.patients.first { $0.id == patient.id } ?? patient
    }

    var body: some View {
        NavigationStack {
            List {
                // Patient info header
                Section {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(brandBlue.opacity(0.15))
                                .frame(width: 60, height: 60)
                            Text(initials(for: patient.name))
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .foregroundColor(brandBlue)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(patient.name).font(.title3.weight(.bold))
                            Text("\(patient.age) years old · \(patient.language.flag) \(patient.language.displayName)")
                                .font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Start new session button
                Section {
                    Button {
                        session.startEncounter(for: patient)
                        dismiss()
                    } label: {
                        Label("Start New Session", systemImage: "play.fill")
                            .font(.headline)
                            .foregroundColor(brandBlue)
                    }
                }

                // Past sessions
                Section("Past Sessions") {
                    if currentPatient.encounters.isEmpty {
                        Text("No sessions yet")
                            .foregroundColor(.secondary)
                            .font(.subheadline)
                    } else {
                        ForEach(currentPatient.encounters) { enc in
                            NavigationLink {
                                EncounterDetailView(encounter: enc)
                            } label: {
                                EncounterRow(encounter: enc)
                            }
                        }
                        .onDelete { indices in
                            deleteEncounters(at: indices)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteAll = true
                    } label: {
                        HStack {
                            Image(systemName: "trash.fill")
                            Text("Delete All History")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(patient.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !currentPatient.encounters.isEmpty {
                        EditButton()
                    }
                }
            }
            .alert("Delete All History", isPresented: $showDeleteAll) {
                Button("Delete All", role: .destructive) { deleteAllEncounters() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete all \(currentPatient.encounters.count) session\(currentPatient.encounters.count == 1 ? "" : "s") for \(patient.name).")
            }
        }
    }

    @State private var showDeleteAll = false

    private func deleteEncounters(at indices: IndexSet) {
        guard let idx = session.patients.firstIndex(where: { $0.id == patient.id }) else { return }
        session.patients[idx].encounters.remove(atOffsets: indices)
        session.savePatients()
    }

    private func deleteAllEncounters() {
        guard let idx = session.patients.firstIndex(where: { $0.id == patient.id }) else { return }
        session.patients[idx].encounters.removeAll()
        session.savePatients()
    }

    private func initials(for name: String) -> String {
        name.split(separator: " ").prefix(2)
            .compactMap { $0.first.map(String.init) }
            .joined().uppercased()
    }
}
