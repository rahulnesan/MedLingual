//
//  DoctorProfileView.swift
//  MedLingual
//

import SwiftUI

struct DoctorProfile: Codable {
    var name:           String = ""
    var title:          String = ""
    var specialisation: String = ""
    var hospital:       String = ""
    var department:     String = ""
    var licenseNumber:  String = ""
    var phone:          String = ""
    var email:          String = ""
    var languages:      String = ""
    var notes:          String = ""
}

struct DoctorProfileView: View {
    @State private var profile    = DoctorProfile()
    @State private var isEditing  = false
    @State private var showSaved  = false

    private let green = Color(red: 0.13, green: 0.55, blue: 0.38)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    profileHeader
                    infoCards
                    if isEditing { saveButton }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Doctor Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Done" : "Edit") {
                        if isEditing { saveProfile() }
                        isEditing.toggle()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { loadProfile() }
            .overlay(alignment: .bottom) {
                if showSaved {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(green)
                        Text("Profile saved")
                            .font(.subheadline.weight(.medium))
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.thinMaterial)
                    .clipShape(Capsule())
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.3), value: showSaved)
        }
    }

    // MARK: - Header

    private var profileHeader: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(brandBlue.opacity(0.15))
                    .frame(width: 90, height: 90)
                if profile.name.isEmpty {
                    Image(systemName: "stethoscope")
                        .font(.system(size: 36))
                        .foregroundColor(brandBlue)
                } else {
                    Text(initials)
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundColor(brandBlue)
                }
            }

            if !profile.name.isEmpty {
                VStack(spacing: 4) {
                    Text(profile.name)
                        .font(.title3.weight(.bold))
                    if !profile.title.isEmpty || !profile.specialisation.isEmpty {
                        Text([profile.title, profile.specialisation].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    if !profile.hospital.isEmpty {
                        Text(profile.hospital)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } else {
                Text("Add your profile")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    // MARK: - Info cards

    private var infoCards: some View {
        VStack(spacing: 16) {
            infoSection(
                title: "Personal Information",
                icon: "person.fill",
                color: brandBlue,
                fields: [
                    ("Full Name", "Dr. Jane Smith", $profile.name),
                    ("Title", "MD, MBBS, FRCP…", $profile.title),
                    ("Specialisation", "Emergency Medicine", $profile.specialisation),
                ]
            )

            infoSection(
                title: "Hospital & Department",
                icon: "building.2.fill",
                color: Color(red: 0.13, green: 0.55, blue: 0.38),
                fields: [
                    ("Hospital / Clinic", "City General Hospital", $profile.hospital),
                    ("Department", "Emergency Department", $profile.department),
                ]
            )

            infoSection(
                title: "Credentials",
                icon: "checkmark.seal.fill",
                color: Color(hex: "FF9500"),
                fields: [
                    ("License Number", "GMC 1234567", $profile.licenseNumber),
                ]
            )

            infoSection(
                title: "Contact",
                icon: "phone.fill",
                color: Color(red: 0.13, green: 0.55, blue: 0.38),
                fields: [
                    ("Phone", "+1 555 000 0000", $profile.phone),
                    ("Email", "doctor@hospital.com", $profile.email),
                ]
            )

            infoSection(
                title: "Languages Spoken",
                icon: "globe",
                color: brandBlue,
                fields: [
                    ("Languages", "English, Tamil, Spanish…", $profile.languages),
                ]
            )

            // Notes — multiline
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "note.text")
                        .foregroundColor(Color(.systemGray))
                        .font(.system(size: 13))
                    Text("Notes")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Color(.systemGray))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(.systemGray5))

                if isEditing {
                    TextEditor(text: $profile.notes)
                        .font(.body)
                        .frame(minHeight: 80)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .scrollContentBackground(.hidden)
                        .background(Color(.systemBackground))
                } else {
                    Text(profile.notes.isEmpty ? "No notes" : profile.notes)
                        .font(.body)
                        .foregroundColor(profile.notes.isEmpty ? .secondary : .primary)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.systemBackground))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        }
    }

    @ViewBuilder
    private func infoSection(
        title: String,
        icon: String,
        color: Color,
        fields: [(String, String, Binding<String>)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.system(size: 13))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(color)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(color.opacity(0.08))

            ForEach(Array(fields.enumerated()), id: \.0) { i, field in
                VStack(alignment: .leading, spacing: 3) {
                    Text(field.0)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if isEditing {
                        TextField(field.1, text: field.2)
                            .font(.body)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 10)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        Text(field.2.wrappedValue.isEmpty ? "—" : field.2.wrappedValue)
                            .font(.body)
                            .foregroundColor(field.2.wrappedValue.isEmpty ? .secondary : .primary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(.systemBackground))

                if i < fields.count - 1 {
                    Divider().padding(.leading, 16)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    // MARK: - Save button

    private var saveButton: some View {
        Button { saveProfile(); isEditing = false } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                Text("Save Profile")
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(brandBlue)
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    // MARK: - Persistence

    private func saveProfile() {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: "doctorProfile_v1")
        }
        showSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showSaved = false
        }
    }

    private func loadProfile() {
        if let data = UserDefaults.standard.data(forKey: "doctorProfile_v1"),
           let p = try? JSONDecoder().decode(DoctorProfile.self, from: data) {
            profile = p
        }
    }

    private var initials: String {
        let parts = profile.name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }
}
