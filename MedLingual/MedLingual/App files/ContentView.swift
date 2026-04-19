//
//  ContentView.swift
//  MedLingual
//

import SwiftUI

struct ContentView: View {
    @StateObject private var session = TriageSession()
    @State private var splashDone = false

    var body: some View {
        Group {
            if !splashDone {
                SplashView { splashDone = true }
            } else {
                mainApp
            }
        }
        .environmentObject(session)
    }

    private var mainApp: some View {
        ZStack {
            TabView {
                DashboardView()
                    .tabItem {
                        Label("Patients", systemImage: "person.2.fill")
                    }
                    .tag(0)

                DoctorProfileView()
                    .tabItem {
                        Label("Doctor", systemImage: "stethoscope")
                    }
                    .tag(1)

                SettingsView()
                    .tabItem {
                        Label("Settings", systemImage: "gearshape.fill")
                    }
                    .tag(2)
            }
            .tint(brandBlue)

            if session.currentEncounter != nil {
                PatientSessionView()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: session.currentEncounter != nil)
    }
}

#Preview {
    ContentView()
}
