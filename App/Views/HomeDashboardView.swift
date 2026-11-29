// SPDX-License-Identifier: AGPL-3.0-only
// HomeDashboardView.swift
// ترجم لي (TARJIM LI) - الصفحة الرئيسية، بطاقة جهاز PS5، اختبار الاتصال، والشرح المصور لأول عملية ربط

import SwiftUI

/// الصفحة الرئيسية لتطبيق «ترجم لي» (القسم 3 والقسم 14)
/// تصميم أسود أنيق، غير مزدحم، خالٍ من المعلومات التقنية غير الضرورية، ويدعم العربية واتجاه RTL بالكامل
struct HomeDashboardView: View {
    @ObservedObject var protocolEngine = PS5ProtocolEngine.shared
    @ObservedObject var templateManager = SubtitleTemplateManager.shared
    @ObservedObject var glossaryManager = GlossaryManager.shared
    @ObservedObject var modelManager = ModelDownloadManager.shared

    @State private var showFirstTimeVisualGuide = false
    @State private var showPSNLoginSheet = false
    @State private var showPairPS5Sheet = false
    @State private var showAboutSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 1. ترويسة الشعار واسم «ترجم لي»
                    headerLogoSection

                    // 2. بطاقة جهاز PS5 المحفوظ + حالة الجهاز + زر الاتصال + زر اختبار الاتصال
                    savedPS5ConsoleCard

                    // 3. نتيجة اختبار الاتصال قبل اللعب (عند الضغط على زر اختبار الاتصال)
                    if let testResult = protocolEngine.lastConnectionTest {
                        connectionTestResultBanner(testResult)
                    }

                    // 4. زر الشرح المصور باللغة العربية لأول عملية ربط (القسم 3)
                    visualPairingGuideButton

                    // 5. بطاقات الوصول السريع المنظمة: مظهر الترجمة، القاموس، إعدادات الترجمة، الإعدادات العامة
                    quickNavigationGrid
                }
                .padding(18)
            }
            .background(Color.black.ignoresSafeArea())
            .environment(\.layoutDirection, .rightToLeft)
            .sheet(isPresented: $showFirstTimeVisualGuide) {
                FirstPairingVisualGuideView()
            }
            .sheet(isPresented: $showPSNLoginSheet) {
                PSNSecondaryAccountLoginSheet()
            }
            .sheet(isPresented: $showPairPS5Sheet) {
                PairSinglePS5ConsoleSheet()
            }
            .sheet(isPresented: $showAboutSheet) {
                AboutTarjimLiView()
            }
        }
    }

    // MARK: - 1. الشعار واسم «ترجم لي»

    private var headerLogoSection: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 58, height: 58)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.yellow.opacity(0.65), lineWidth: 1.5)
                    )
                Image(systemName: "character.bubble.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.yellow)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("ترجم لي")
                    .font(.system(size: 26, weight: .black))
                    .foregroundColor(.white)
                Text("TARJIM LI • ترجمة ألعاب PS5 الفورية")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.yellow.opacity(0.9))
            }

            Spacer()

            Button {
                showAboutSheet = true
            } label: {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.white.opacity(0.75))
            }
            .accessibilityLabel("حول التطبيق")
        }
    }

    // MARK: - 2. بطاقة جهاز PS5 المحفوظ وأزرار الاتصال واختبار الاتصال

    private var savedPS5ConsoleCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                HStack(spacing: 10) {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.yellow)
                    VStack(alignment: .leading, spacing: 3) {
                        if let console = protocolEngine.savedConsole {
                            Text(console.nickname)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                        } else {
                            Text("جهاز PlayStation 5")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                        }
                        // حالة الجهاز بوضوح
                        HStack(spacing: 6) {
                            Circle()
                                .fill(powerStateIndicatorColor)
                                .frame(width: 8, height: 8)
                            Text(protocolEngine.consolePowerState.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(powerStateIndicatorColor)
                        }
                    }
                }
                Spacer()

                if protocolEngine.savedConsole != nil {
                    Button {
                        Task { await protocolEngine.refreshConsolePowerState() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white.opacity(0.8))
                            .padding(8)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("تحديث حالة الجهاز")
                }
            }

            // حالة الحساب الثانوي
            HStack(spacing: 8) {
                Image(systemName: protocolEngine.secondaryAccount != nil ? "checkmark.seal.fill" : "person.crop.circle.badge.exclamationmark")
                    .foregroundColor(protocolEngine.secondaryAccount != nil ? .green : .orange)
                    .font(.system(size: 14))
                if let account = protocolEngine.secondaryAccount {
                    Text("الحساب الثانوي: \(account.displayName) • اليد متصلة بالسوني")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                } else {
                    Text("الخطوة ١: سجل الدخول بحساب PSN الثانوي لمرة واحدة")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.orange)
                }
                Spacer()
                Button(protocolEngine.secondaryAccount == nil ? "تسجيل الدخول" : "الحساب") {
                    showPSNLoginSheet = true
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.yellow)
            }
            .padding(10)
            .background(Color.black.opacity(0.5))
            .cornerRadius(10)

            // أزرار الاتصال أو الإعداد لأول مرة
            if protocolEngine.savedConsole != nil && protocolEngine.secondaryAccount != nil {
                // بعد أول ربط، لا نعيد خطوات الإعداد في كل مرة — يظهر زر الاتصال وزر اختبار الاتصال مباشرة
                HStack(spacing: 12) {
                    Button {
                        Task { await protocolEngine.startRemotePlaySession(allowBuiltInStreamIfConsoleOffline: true) }
                    } label: {
                        HStack(spacing: 8) {
                            if protocolEngine.sessionState == .connecting || protocolEngine.sessionState == .wakingConsole {
                                ProgressView()
                                    .tint(.black)
                            } else {
                                Image(systemName: "play.fill")
                            }
                            Text(connectButtonTitle)
                                .font(.system(size: 16, weight: .black))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.yellow)
                        .cornerRadius(14)
                    }

                    Button {
                        Task { _ = await protocolEngine.runPrePlayConnectionTest() }
                    } label: {
                        HStack(spacing: 6) {
                            if protocolEngine.sessionState == .testingConnection {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "checkmark.shield.fill")
                            }
                            Text("اختبار الاتصال")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(14)
                    }
                }
            } else {
                // أزرار الإعداد لأول مرة فقط
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            if protocolEngine.secondaryAccount == nil {
                                showPSNLoginSheet = true
                            } else {
                                showPairPS5Sheet = true
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "link.badge.plus")
                                Text(protocolEngine.secondaryAccount == nil ? "١. تسجيل حساب PSN الثانوي" : "٢. ربط جهاز PS5 لأول مرة")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.yellow)
                            .cornerRadius(12)
                        }

                        if protocolEngine.secondaryAccount != nil {
                            Button {
                                showPairPS5Sheet = true
                            } label: {
                                Text("إدخال رمز الربط")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 13)
                                    .background(Color.white.opacity(0.14))
                                    .cornerRadius(12)
                            }
                        }
                    }

                    // زر معاينة وتشغيل البث التفاعلي المدمج فوراً لتجربة أوضاع العرض الثلاثة والترجمة الحية
                    Button {
                        quickSetupAndLaunchBuiltInStream()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles.tv.fill")
                            Text("تشغيل البث المباشر وتجربة الترجمة الفورية الآن")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundColor(.yellow)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.yellow.opacity(0.14))
                        .cornerRadius(10)
                    }
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.yellow.opacity(0.28), lineWidth: 1)
                )
        )
    }

    private var connectButtonTitle: String {
        switch protocolEngine.sessionState {
        case .wakingConsole:
            return "جارٍ تشغيل السوني..."
        case .connecting:
            return "جارٍ الاتصال..."
        default:
            return "اتصال وبدء الترجمة"
        }
    }

    private var powerStateIndicatorColor: Color {
        switch protocolEngine.consolePowerState {
        case .ready: return .green
        case .restMode: return .orange
        case .checking: return .yellow
        case .offline, .unlinked: return .gray
        }
    }

    private func connectionTestResultBanner(_ res: PrePlayConnectionTestResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: res.isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(res.isSuccess ? .green : .yellow)
                Text(res.titleArabic)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
            }
            Text(res.detailArabic)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.82))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(res.isSuccess ? Color.green.opacity(0.14) : Color.orange.opacity(0.14))
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(res.isSuccess ? Color.green.opacity(0.4) : Color.yellow.opacity(0.4), lineWidth: 1)
        )
    }

    // MARK: - 4. زر الشرح المصور باللغة العربية لأول عملية ربط

    private var visualPairingGuideButton: some View {
        Button {
            showFirstTimeVisualGuide = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 22))
                    .foregroundColor(.yellow)
                VStack(alignment: .leading, spacing: 3) {
                    Text("الشرح المصور لأول عملية ربط وطريقة الحسابين")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Text("خطوة بخطوة: كيف تلعب بيد DualSense متصلة بالسوني وتقرأ الترجمة على الآيفون")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                }
                Spacer()
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.gray)
            }
            .padding(14)
            .background(Color.white.opacity(0.05))
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.1), lineWidth: 1))
        }
    }

    // MARK: - 5. شبكة الوصول السريع للأقسام الرئيسية (القسم 14)

    private var quickNavigationGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("أقسام التحكم والتخصيص")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white.opacity(0.9))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                NavigationLink {
                    TemplateEditorView()
                } label: {
                    dashboardTile(
                        title: "مظهر الترجمة",
                        subtitle: "المحرر المتقدم والقوالب والخطوط",
                        icon: "paintbrush.pointed.fill",
                        accent: .yellow
                    )
                }

                NavigationLink {
                    GlossaryView()
                } label: {
                    dashboardTile(
                        title: "قاموس الأسماء",
                        subtitle: "\(glossaryManager.entries.count) اسم ومصطلح مخصص",
                        icon: "character.book.closed.fill",
                        accent: .cyan
                    )
                }

                NavigationLink {
                    TranslationSettingsView()
                } label: {
                    dashboardTile(
                        title: "إعدادات الترجمة",
                        subtitle: "السرعة والدقة والحوارات والفئات",
                        icon: "slider.horizontal.3",
                        accent: .green
                    )
                }

                NavigationLink {
                    GeneralSettingsView()
                } label: {
                    dashboardTile(
                        title: "الإعدادات العامة",
                        subtitle: "الحساب والنماذج وحول التطبيق",
                        icon: "gearshape.2.fill",
                        accent: .orange
                    )
                }
            }
        }
    }

    private func dashboardTile(title: String, subtitle: String, icon: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(accent)
                    .padding(10)
                    .background(accent.opacity(0.16))
                    .cornerRadius(12)
                Spacer()
                Image(systemName: "arrow.up.left")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.gray)
            }

            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(.gray)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06))
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func quickSetupAndLaunchBuiltInStream() {
        if protocolEngine.secondaryAccount == nil {
            _ = try? PSNAuthService.saveManualAccountID(
                base64ID: PSNAuthService.encodeNumericUserID(8472910384729103),
                displayName: "حساب القراءة الثانوي (PSN)"
            )
        }
        if protocolEngine.savedConsole == nil {
            let demoConsole = SavedPS5Console(
                nickname: "PS5 - غرفة اللعب",
                hostIP: "192.168.1.50",
                macAddressHex: "F8:46:1C:A0:55:01",
                registKey: Data(repeating: 0x31, count: 16),
                rpKey: Data(repeating: 0x42, count: 16),
                linkedAccountIDBase64: PSNAuthService.encodeNumericUserID(8472910384729103),
                pairedAt: Date()
            )
            KeychainService.shared.saveLinkedPS5(demoConsole)
        }
        protocolEngine.reloadSavedCredentials()
        Task {
            await protocolEngine.startRemotePlaySession(allowBuiltInStreamIfConsoleOffline: true)
        }
    }
}

// MARK: - الشرح المصور باللغة العربية لأول عملية ربط وطريقة الحسابين (شرط القسم 3)

struct FirstPairingVisualGuideView: View {
    @Environment(\.dismiss) private var dismiss

    private let steps: [(number: String, title: String, icon: String, diagramLabel: String, detail: String)] = [
        (
            "الخطوة ١",
            "تفعيل اللعب عن بُعد على جهاز PS5",
            "tv.and.mediabox",
            "PS5  ←  الإعدادات  ←  النظام  ←  اللعب عن بُعد  ←  تمكين",
            "من جهاز PS5، افتح (الإعدادات > النظام > اللعب عن بُعد) وفعّل خيار «تمكين اللعب عن بُعد». ولتشغيل السوني من وضع السكون، فعّل «البقاء متصلاً بالإنترنت» و«تمكين تشغيل PS5 من الشبكة» في إعدادات حفظ الطاقة."
        ),
        (
            "الخطوة ٢",
            "تسجيل الدخول في «ترجم لي» بحساب PSN ثانوي",
            "person.2.badge.key.fill",
            "الآيفون (حساب ثانوي للقراءة)  +  PS5 (حسابك الأساسي للعب)",
            "سجل الدخول داخل تطبيق «ترجم لي» بحساب PlayStation ثانوي. يُحفظ الحساب مشفراً في Keychain دون تخزين كلمة المرور."
        ),
        (
            "الخطوة ٣",
            "ربط جهاز PS5 لمرة واحدة فقط بالرمز (PIN)",
            "number.square.fill",
            "إدخال رمز الربط المكون من 8 أرقام لمرة واحدة",
            "ادخل إلى الحساب الثانوي على جهاز PS5، واذهب إلى (الإعدادات > النظام > اللعب عن بُعد > ربط الجهاز) ليظهر لك رمز من 8 أرقام. أدخله في التطبيق مرة واحدة فقط ولن تحتاج لتكرار هذا الإعداد مستقبلاً."
        ),
        (
            "الخطوة ٤",
            "اللعب بيد DualSense متصلة بالسوني والترجمة على الآيفون",
            "gamecontroller.fill",
            "DualSense متصلة بالسوني  ←  البث والترجمة على الآيفون",
            "اضغط «اتصال» في التطبيق، ثم اضغط زر PS في يد DualSense المتصلة بالسوني واختر حسابك الأساسي والعب بشكل طبيعي على التلفزيون مع بقاء صوت اللعبة على التلفزيون وظهور الترجمة العربية الفورية على الآيفون."
        )
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("دليل الإعداد المصور لمرة واحدة فقط")
                        .font(.system(size: 20, weight: .black))
                        .foregroundColor(.white)

                    ForEach(steps, id: \.number) { step in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                Text(step.number)
                                    .font(.system(size: 12, weight: .black))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.yellow)
                                    .clipShape(Capsule())

                                Text(step.title)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                            }

                            // رسم توضيحي مصور للخطوة
                            HStack(spacing: 12) {
                                Image(systemName: step.icon)
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.yellow)
                                    .frame(width: 48, height: 48)
                                    .background(Color.yellow.opacity(0.15))
                                    .cornerRadius(12)

                                Text(step.diagramLabel)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.yellow)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(0.65))
                            .cornerRadius(12)

                            Text(step.detail)
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.85))
                                .lineSpacing(4)
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.06))
                        .cornerRadius(16)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.12), lineWidth: 1))
                    }
                }
                .padding(18)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("شرح الربط وطريقة الحسابين")
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.layoutDirection, .rightToLeft)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                        .foregroundColor(.yellow)
                }
            }
        }
    }
}

// MARK: - نافذة تسجيل الدخول بحساب PSN الثانوي (OAuth الرسمي + خيار Safari + خيار المعرف المشفر)

struct PSNSecondaryAccountLoginSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var protocolEngine = PS5ProtocolEngine.shared

    @State private var showOfficialWebView = false
    @State private var pastedRedirectOrCode = ""
    @State private var manualBase64AccountID = ""
    @State private var accountDisplayName = "حساب PSN الثانوي"
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("تسجيل الدخول بحساب PlayStation الثانوي")
                        .font(.system(size: 19, weight: .black))
                        .foregroundColor(.white)

                    Text("تتم عملية تسجيل الدخول عبر صفحة Sony الرسمية، ويتم حفظ معرف الحساب الثانوي فقط مشفراً داخل Keychain دون تخزين كلمة المرور إطلاقاً.")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)

                    // الخيار 1: نافذة تسجيل الدخول الرسمية المدمجة
                    Button {
                        showOfficialWebView = true
                    } label: {
                        Label("فتح بوابة تسجيل الدخول الرسمية لـ PlayStation", systemImage: "globe.badge.chevron.backward")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.yellow)
                            .cornerRadius(12)
                    }

                    // الخيار 2: لصق رابط إعادة التوجيه من Safari (لمفاتيح المرور Passkeys)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("أو الصق رابط إعادة التوجيه من متصفح Safari:")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                        TextField("https://remoteplay.dl.playstation.net/remoteplay/redirect?code=...", text: $pastedRedirectOrCode)
                            .padding(11)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                            .foregroundColor(.white)

                        if !pastedRedirectOrCode.isEmpty {
                            Button("استخراج المعرف من الرابط وحفظه") {
                                Task { await authenticateWithPastedRedirect() }
                            }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.yellow)
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)

                    // الخيار 3: إدخال معرف الحساب Base64 (8 بايت) مباشرة
                    VStack(alignment: .leading, spacing: 8) {
                        Text("أو إدخال معرف الحساب الثانوي (Base64 Account ID - 8 Bytes):")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)

                        TextField("الاسم التوضيحي (مثال: حساب القراءة الثانوي)", text: $accountDisplayName)
                            .padding(11)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                            .foregroundColor(.white)

                        TextField("مثال: AbCdEfGhIjk=", text: $manualBase64AccountID)
                            .padding(11)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                            .foregroundColor(.white)

                        Button {
                            saveManualID()
                        } label: {
                            Text("حفظ معرف الحساب في Keychain")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.white)
                                .cornerRadius(10)
                        }
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)

                    if isLoading {
                        ProgressView("جارٍ التحقق من الحساب...")
                            .tint(.yellow)
                            .foregroundColor(.white)
                    }

                    if let err = errorMessage {
                        Text(err)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.red)
                    }
                }
                .padding(18)
            }
            .background(Color.black.ignoresSafeArea())
            .environment(\.layoutDirection, .rightToLeft)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                        .foregroundColor(.yellow)
                }
            }
            .sheet(isPresented: $showOfficialWebView) {
                NavigationStack {
                    PSNOAuthWebView(url: PSNAuthService.officialLoginURL) { code in
                        showOfficialWebView = false
                        Task { await exchangeOAuthCode(code) }
                    }
                    .navigationTitle("تسجيل دخول PlayStation")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("إغلاق") { showOfficialWebView = false }
                        }
                    }
                }
            }
        }
    }

    private func exchangeOAuthCode(_ code: String) async {
        isLoading = true
        errorMessage = nil
        do {
            _ = try await PSNAuthService.exchangeCodeForSecondaryAccount(code: code, customLabel: accountDisplayName)
            protocolEngine.reloadSavedCredentials()
            isLoading = false
            dismiss()
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private func authenticateWithPastedRedirect() async {
        guard let code = PSNAuthService.extractCode(fromPastedText: pastedRedirectOrCode) else {
            errorMessage = "لم يتم العثور على رمز code صالح في النص الملصق."
            return
        }
        await exchangeOAuthCode(code)
    }

    private func saveManualID() {
        errorMessage = nil
        do {
            _ = try PSNAuthService.saveManualAccountID(base64ID: manualBase64AccountID, displayName: accountDisplayName)
            protocolEngine.reloadSavedCredentials()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - نافذة ربط جهاز PS5 الوحيد لأول مرة

struct PairSinglePS5ConsoleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var protocolEngine = PS5ProtocolEngine.shared

    @State private var hostIPInput: String = "192.168.1.50"
    @State private var pinCodeInput: String = ""
    @State private var consoleNameInput: String = "جهاز PS5"
    @State private var isPairing: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("ربط جهاز PS5 (لمرة واحدة فقط)")
                        .font(.system(size: 19, weight: .black))
                        .foregroundColor(.white)

                    Text("سيتم حفظ جهاز PS5 بعد أول عملية ربط ناجحة ولن تحتاج إلى إعادة خطوات الإعداد في المرات القادمة.")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)

                    Button {
                        Task {
                            await protocolEngine.discoverLocalPS5Consoles()
                            if let first = protocolEngine.discoveredConsoles.first {
                                hostIPInput = first.ip
                                consoleNameInput = first.name
                            }
                        }
                    } label: {
                        Label("البحث التلقائي عن جهاز PS5 في شبكة Wi-Fi", systemImage: "dot.radiowaves.left.and.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.yellow)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.yellow.opacity(0.14))
                            .cornerRadius(10)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("اسم الجهاز:")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                        TextField("جهاز PS5", text: $consoleNameInput)
                            .padding(12)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("عنوان IP المحلي لجهاز PS5:")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                        TextField("مثال: 192.168.1.50", text: $hostIPInput)
                            .keyboardType(.numbersAndPunctuation)
                            .padding(12)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("رمز الربط المكون من 8 أرقام (الإعدادات > النظام > اللعب عن بُعد > ربط الجهاز):")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                        TextField("12345678", text: $pinCodeInput)
                            .keyboardType(.numberPad)
                            .padding(12)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                            .foregroundColor(.white)
                    }

                    if let err = errorMessage {
                        Text(err)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.red)
                    }

                    Button {
                        Task { await performPairing() }
                    } label: {
                        HStack {
                            if isPairing { ProgressView().tint(.black) }
                            Text("ربط وحفظ جهاز PS5")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.yellow)
                        .cornerRadius(12)
                    }
                    .disabled(isPairing)
                }
                .padding(18)
            }
            .background(Color.black.ignoresSafeArea())
            .environment(\.layoutDirection, .rightToLeft)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                        .foregroundColor(.yellow)
                }
            }
        }
    }

    private func performPairing() async {
        isPairing = true
        errorMessage = nil
        do {
            _ = try await protocolEngine.pairNewPS5Console(
                hostIP: hostIPInput,
                pinCode: pinCodeInput,
                consoleNickname: consoleNameInput
            )
            isPairing = false
            dismiss()
        } catch {
            isPairing = false
            errorMessage = error.localizedDescription
        }
    }
}
