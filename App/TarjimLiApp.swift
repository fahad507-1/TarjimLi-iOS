// SPDX-License-Identifier: AGPL-3.0-only
// TarjimLiApp.swift
// ترجم لي (TARJIM LI) - نقطة الدخول الرئيسية لتطبيق iOS على iPhone 15

import SwiftUI

@main
struct TarjimLiApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var protocolEngine = PS5ProtocolEngine.shared
    @StateObject private var templateManager = SubtitleTemplateManager.shared
    @StateObject private var translationEngine = TranslationEngine.shared
    @StateObject private var ocrService = OCRService.shared

    init() {
        // شرط القسم 5: لا تحفظ آخر وضع استخدمته؛ عند فتح التطبيق يكون الوضع الافتراضي دائماً هو «الوضع العادي»
        SubtitleTemplateManager.shared.currentDisplayMode = .normalSplit
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color.black.ignoresSafeArea()

                if isStreamingOrReconnecting {
                    ActiveGameplayStreamView()
                        .transition(.opacity)
                } else {
                    HomeDashboardView()
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(.dark)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
            .onChange(of: scenePhase) { _, newPhase in
                // شرط القسم 3: عند الخروج من التطبيق أو قفل شاشة الآيفون، تنتهي جلسة الاتصال والترجمة فوراً
                // وعند الرجوع للتطبيق، يجب أن يضغط المستخدم زر الاتصال بنفسه ولا يبدأ الاتصال تلقائياً
                if newPhase == .background {
                    protocolEngine.stopSessionImmediately(reason: nil)
                    ocrService.resetSessionState()
                    translationEngine.wipeSessionContextOnEnd()
                }
            }
        }
    }

    private var isStreamingOrReconnecting: Bool {
        switch protocolEngine.sessionState {
        case .streaming, .reconnecting:
            return true
        default:
            return false
        }
    }
}
