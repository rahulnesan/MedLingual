//
//  Theme.swift
//  MedLingual
//
//  App-wide colors as hardcoded constants.
//  These work even before Assets.xcassets color sets are configured.
//

import SwiftUI

/// Primary brand blue — used everywhere in place of Color("AccentMed")
let brandBlue     = Color(red: 0.106, green: 0.424, blue: 0.659)  // #1B6CA8

/// Semantic aliases (also hardcoded so they always resolve)
extension Color {
    static let appBg       = Color(.systemBackground)
    static let appCard     = Color(.secondarySystemBackground)
    static let providerCol = Color(red: 0.106, green: 0.424, blue: 0.659) // blue
    static let patientCol  = Color(red: 0.180, green: 0.490, blue: 0.341) // green
}
