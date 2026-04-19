//
//  SplashView.swift
//  MedLingual
//
//  Animated splash screen — columns stay in side margins, center is always clear.
//

import SwiftUI

struct SplashView: View {
    var onFinished: () -> Void

    @State private var leftOffset:  CGFloat = 0
    @State private var rightOffset: CGFloat = 0
    @State private var logoOpacity: Double  = 0
    @State private var logoScale:   CGFloat = 0.8
    @State private var tagOpacity:  Double  = 0
    @State private var screenOpacity: Double = 1

    private let itemHeight: CGFloat = 48

    // Left column scrolls UP, right column scrolls DOWN
    private let leftLanguages: [SupportedLanguage] = [
        .find("en"), .find("es"), .find("fr"), .find("de"), .find("pt"),
        .find("ar"), .find("hi"), .find("zh-Hans"), .find("ru"), .find("ja"),
        .find("ko"), .find("vi"), .find("tl"), .find("so"), .find("it"),
        .find("en"), .find("es"), .find("fr"), .find("de"), .find("pt"),
        .find("ar"), .find("hi"), .find("zh-Hans"), .find("ru"), .find("ja"),
    ]
    private let rightLanguages: [SupportedLanguage] = [
        .find("ko"), .find("it"), .find("so"), .find("tl"), .find("vi"),
        .find("zh-Hans"), .find("hi"), .find("ar"), .find("pt"), .find("de"),
        .find("fr"), .find("es"), .find("en"), .find("ru"), .find("ja"),
        .find("ko"), .find("it"), .find("so"), .find("tl"), .find("vi"),
        .find("zh-Hans"), .find("hi"), .find("ar"), .find("pt"), .find("de"),
    ]

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            // ── Side columns (strictly clipped to their half) ──
            HStack(spacing: 0) {

                // Left column — right-aligned, scrolls UP
                GeometryReader { geo in
                    ZStack(alignment: .trailing) {
                        // Scrolling content
                        VStack(alignment: .trailing, spacing: 0) {
                            ForEach(Array(leftLanguages.enumerated()), id: \.offset) { _, lang in
                                HStack(spacing: 6) {
                                    Text(lang.displayName)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundColor(.primary.opacity(0.3))
                                        .lineLimit(1)
                                    Text(lang.flag)
                                        .font(.title3)
                                }
                                .frame(height: itemHeight)
                                .padding(.trailing, 12)
                            }
                        }
                        .offset(y: leftOffset)

                        // Top fade
                        LinearGradient(
                            colors: [Color(.systemBackground), Color(.systemBackground).opacity(0)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .frame(height: 120)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .allowsHitTesting(false)

                        // Bottom fade
                        LinearGradient(
                            colors: [Color(.systemBackground).opacity(0), Color(.systemBackground)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .frame(height: 120)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)
                    }
                    .clipped()
                }
                .frame(maxWidth: .infinity)

                // ── Center: fixed logo, never scrolls ──
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(brandBlue.opacity(0.15))
                            .frame(width: 88, height: 88)
                        Circle()
                            .fill(brandBlue.opacity(0.22))
                            .frame(width: 64, height: 64)
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(brandBlue)
                    }
                    .scaleEffect(logoScale)

                    VStack(spacing: 5) {
                        Text("MedLingual")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)

                        Text("Real-time medical\ntranslation")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .opacity(tagOpacity)
                    }
                }
                .frame(width: 160)
                .opacity(logoOpacity)
                // Solid background behind logo — prevents any bleed-through
                .background(Color(.systemBackground))

                // Right column — left-aligned, scrolls DOWN
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(rightLanguages.enumerated()), id: \.offset) { _, lang in
                                HStack(spacing: 6) {
                                    Text(lang.flag)
                                        .font(.title3)
                                    Text(lang.displayName)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundColor(.primary.opacity(0.3))
                                        .lineLimit(1)
                                }
                                .frame(height: itemHeight)
                                .padding(.leading, 12)
                            }
                        }
                        .offset(y: rightOffset)

                        // Top fade
                        LinearGradient(
                            colors: [Color(.systemBackground), Color(.systemBackground).opacity(0)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .frame(height: 120)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .allowsHitTesting(false)

                        // Bottom fade
                        LinearGradient(
                            colors: [Color(.systemBackground).opacity(0), Color(.systemBackground)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .frame(height: 120)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)
                    }
                    .clipped()
                }
                .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea()
        }
        .opacity(screenOpacity)
        .onAppear { runAnimation() }
    }

    // MARK: - Animation

    private func runAnimation() {
        let travel = CGFloat(leftLanguages.count) * itemHeight * 0.42

        // Logo springs in
        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
            logoScale   = 1.0
            logoOpacity = 1.0
        }
        withAnimation(.easeIn(duration: 0.35).delay(0.45)) {
            tagOpacity = 1.0
        }

        // Columns scroll
        withAnimation(.linear(duration: 2.8)) {
            leftOffset  = -travel   // up
            rightOffset =  travel   // down
        }

        // Fade out
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.7) {
            withAnimation(.easeOut(duration: 0.4)) {
                screenOpacity = 0
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.15) {
            onFinished()
        }
    }
}

#Preview {
    SplashView(onFinished: {})
}
