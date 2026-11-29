// SPDX-License-Identifier: AGPL-3.0-only
// GeneralSettingsAndAboutView.swift
// ترجم لي (TARJIM LI) - الإعدادات العامة، إدارة النماذج المحلية، الخصوصية، وصفحة حول التطبيق (المطور: فـهـد)

import SwiftUI

/// شاشة الإعدادات العامة وإدارة الحساب والاتصال والنماذج والخصوصية ومعلومات التطبيق (الأقسام 13 و15 و16)
struct GeneralSettingsView: View {
    @ObservedObject var protocolEngine = PS5ProtocolEngine.shared
    @ObservedObject var modelManager = ModelDownloadManager.shared
    @ObservedObject var translationEngine = TranslationEngine.shared
    @ObservedObject var templateManager = SubtitleTemplateManager.shared
    @ObservedObject var glossaryManager = GlossaryManager.shared

    @State private var showSignOutConfirmation = false
    @State private var showUnlinkPS5Confirmation = false
    @State private var showFullResetConfirmation = false
    @State private var showPSNLoginSheet = false
    @State private var showAboutSheet = false
    @State private var showLicensesSheet = false

    static let appVersionString = "1.0.0 (Build 1)"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 1. إدارة الحساب (حساب PSN الثانوي في Keychain)
                sectionCard(title: "إدارة حساب PlayStation الثانوي", icon: "person.badge.key.fill") {
                    if let account = protocolEngine.secondaryAccount {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(account.displayName)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                Text("محفوظ ومشفر بأمان داخل Keychain (بدون كلمة مرور)")
                                    .font(.system(size: 12))
                                    .foregroundColor(.green)
                            }
                            Spacer()
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 22))
                        }

                        HStack(spacing: 10) {
                            Button {
                                showPSNLoginSheet = true
                            } label: {
                                Text("تغيير الحساب")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.14))
                                    .cornerRadius(8)
                            }

                            Button {
                                showSignOutConfirmation = true
                            } label: {
                                Text("تسجيل الخروج")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.red)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Color.red.opacity(0.16))
                                    .cornerRadius(8)
                            }
                        }
                    } else {
                        Text("لم يتم تسجيل الدخول بحساب PlayStation الثانوي بعد.")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)

                        Button {
                            showPSNLoginSheet = true
                        } label: {
                            Label("تسجيل الدخول بحساب PSN الثانوي", systemImage: "person.crop.circle.badge.checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.yellow)
                                .cornerRadius(10)
                        }
                    }
                }

                // 2. إعدادات الاتصال بجهاز PS5 وسيناريو اليد والصوت
                sectionCard(title: "إعدادات الاتصال بجهاز PS5", icon: "gamecontroller.fill") {
                    Toggle("سيناريو الحسابين: بقاء يد DualSense متصلة بالسوني مباشرة", isOn: $protocolEngine.preferences.dualSenseConnectedToConsoleMode)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)

                    Text("الخيار الافتراضي: تلعب بحسابك الأساسي ويد التحكم متصلة بجهاز PS5، بينما يستقبل الآيفون صورة اللعبة عبر الحساب الثانوي لقراءة النصوص وترجمتها دون فصل اليد.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)

                    Divider().background(Color.white.opacity(0.12))

                    Toggle("إبقاء صوت اللعبة على التلفزيون (كتم الصوت المكرر على الآيفون)", isOn: $protocolEngine.preferences.keepAudioOnTV)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)

                    Text("لا يقوم التطبيق بتسجيل صوت اللعبة أو فتح الميكروفون إطلاقاً. تفعيل هذا الخيار يمنع صدور صدى مزدوج من سماعة الآيفون أثناء خروج الصوت من التلفزيون.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)

                    Divider().background(Color.white.opacity(0.12))

                    Toggle("تشغيل جهاز PS5 تلقائياً من وضع السكون (Rest Mode)", isOn: $protocolEngine.preferences.autoWakeFromRestMode)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)

                    Toggle("إعادة الاتصال تلقائياً عند انقطاع الشبكة المفاجئ", isOn: $protocolEngine.preferences.autoReconnectOnDrop)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)

                    Picker("دقة بث الصورة المستهدفة", selection: $protocolEngine.preferences.targetResolutionHeight) {
                        Text("1080p Full HD (60FPS)").tag(1080)
                        Text("720p HD (أقصى استقرار للشبكات الضعيفة)").tag(720)
                    }
                    .pickerStyle(.menu)
                    .tint(.yellow)

                    if let savedConsole = protocolEngine.savedConsole {
                        HStack {
                            Text("الجهاز المحفوظ: \(savedConsole.nickname) (\(savedConsole.hostIP))")
                                .font(.system(size: 12))
                                .foregroundColor(.gray)
                            Spacer()
                            Button("إلغاء ربط الجهاز") {
                                showUnlinkPS5Confirmation = true
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.red)
                        }
                    }
                }

                // 3. إدارة تنزيلات النماذج المحلية والتحديثات (القسم 13: مجاني 100%، أقل من 2GB، يعمل دون إنترنت)
                modelDownloadsAndUpdatesCard

                // 4. الخصوصية والأمان (القسم 16)
                sectionCard(title: "الخصوصية والأمان", icon: "lock.shield.fill") {
                    privacyRow(icon: "cpu.fill", text: "معالجة صور اللعبة ونصوص OCR والترجمة تتم محلياً 100% على معالج iPhone 15.")
                    privacyRow(icon: "icloud.slash.fill", text: "لا يتم رفع صور اللعبة أو إرسال الحوارات إلى أي خوادم خارجية أو خدمات سحابية.")
                    privacyRow(icon: "key.fill", text: "تُحفظ مفاتيح الربط ومعرف حساب PSN مشفرة في Apple Keychain ولا تُخزن كلمات المرور كنص عادي.")
                    privacyRow(icon: "eye.slash.fill", text: "التطبيق خالٍ تماماً من الإعلانات وأدوات التتبع والاشتراكات المدفوعة.")
                }

                // 5. معلومات التطبيق (عرض إصدار التطبيق وإصدار نموذج الترجمة كلٌ على حدة - القسم 13 و15)
                sectionCard(title: "معلومات التطبيق والإصدارات", icon: "info.circle.fill") {
                    HStack {
                        Text("إصدار التطبيق:")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                        Spacer()
                        Text(Self.appVersionString)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    }

                    Divider().background(Color.white.opacity(0.12))

                    HStack {
                        Text("إصدار نموذج الترجمة:")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                        Spacer()
                        Text(modelManager.activeModelVersionString)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.yellow)
                    }

                    Divider().background(Color.white.opacity(0.12))

                    HStack(spacing: 12) {
                        Button {
                            showAboutSheet = true
                        } label: {
                            Label("صفحة حول التطبيق", systemImage: "sparkles")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.yellow)
                                .cornerRadius(10)
                        }

                        Button {
                            showLicensesSheet = true
                        } label: {
                            Label("تراخيص المصادر المفتوحة", systemImage: "doc.text.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.12))
                                .cornerRadius(10)
                        }
                    }
                }

                // 6. إعادة ضبط الإعدادات بالكامل
                Button {
                    showFullResetConfirmation = true
                } label: {
                    Label("إعادة ضبط جميع إعدادات التطبيق للوضع الافتراضي", systemImage: "arrow.counterclockwise.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.red.opacity(0.15))
                        .cornerRadius(12)
                }
            }
            .padding(16)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("الإعدادات العامة")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $showPSNLoginSheet) {
            PSNSecondaryAccountLoginSheet()
        }
        .sheet(isPresented: $showAboutSheet) {
            AboutTarjimLiView()
        }
        .sheet(isPresented: $showLicensesSheet) {
            OpenSourceLicensesView()
        }
        .confirmationDialog("هل تريد تسجيل الخروج من حساب PlayStation الثانوي؟", isPresented: $showSignOutConfirmation, titleVisibility: .visible) {
            Button("تسجيل الخروج", role: .destructive) {
                protocolEngine.signOutSecondaryAccount()
            }
            Button("إلغاء", role: .cancel) {}
        }
        .confirmationDialog("هل تريد إلغاء ربط جهاز PS5 المحفوظ؟ ستحتاج إلى إدخال رمز PIN جديد عند ربط جهاز آخر.", isPresented: $showUnlinkPS5Confirmation, titleVisibility: .visible) {
            Button("إلغاء ربط الجهاز", role: .destructive) {
                protocolEngine.unlinkSavedConsole()
            }
            Button("تراجع", role: .cancel) {}
        }
        .confirmationDialog("هل تريد إعادة ضبط جميع إعدادات الترجمة والقوالب والقاموس إلى القيم الافتراضية؟", isPresented: $showFullResetConfirmation, titleVisibility: .visible) {
            Button("إعادة ضبط الإعدادات", role: .destructive) {
                translationEngine.resetPreferencesToDefault()
                templateManager.restoreBuiltInDefaults()
                glossaryManager.restoreAllDefaults()
            }
            Button("إلغاء", role: .cancel) {}
        }
    }

    // MARK: - بطاقة إدارة النماذج المحلية والتحديثات اليدوية (القسم 13)

    private var modelDownloadsAndUpdatesCard: some View {
        sectionCard(title: "إدارة نماذج الترجمة المحلية والتحديثات", icon: "arrow.down.doc.fill") {
            HStack {
                Text("إجمالي حجم النماذج المثبتة:")
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
                Spacer()
                Text("\(modelManager.totalInstalledSizeMB) MB / 2048 MB (أقل من 2GB)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.green)
            }

            Toggle("السماح بتنزيل النماذج عبر البيانات الخلوية (الافتراضي Wi-Fi فقط)", isOn: $modelManager.allowCellularDownloads)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .tint(.yellow)

            if let notice = modelManager.statusNoticeArabic {
                Text(notice)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.black)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(Color.yellow)
                    .cornerRadius(8)
            }

            // شريط تقدم التنزيل مع الاستئناف أو تأكيد التثبيت
            switch modelManager.downloadState {
            case .idle:
                EmptyView()
            case let .downloading(modelID, progress, downloadedMB, totalMB):
                VStack(alignment: .leading, spacing: 6) {
                    Text("جارٍ تنزيل النموذج (\(downloadedMB) / \(totalMB) ميجابايت)...")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.yellow)
                    ProgressView(value: progress)
                        .tint(.yellow)
                    HStack {
                        Button("إيقاف مؤقت") { modelManager.pauseCurrentDownload() }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.orange)
                        Spacer()
                        Button("إلغاء") { modelManager.cancelDownload() }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.red)
                    }
                    .id(modelID)
                }
                .padding(10)
                .background(Color.black.opacity(0.6))
                .cornerRadius(10)

            case let .paused(modelID, progress, downloadedMB, totalMB):
                VStack(alignment: .leading, spacing: 6) {
                    Text("التنزيل متوقف مؤقتاً (\(downloadedMB) / \(totalMB) ميجابايت)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.orange)
                    ProgressView(value: progress)
                        .tint(.orange)
                    HStack {
                        Button("استئناف التنزيل") { modelManager.startOrResumeDownload(for: modelID) }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.yellow)
                        Spacer()
                        Button("إلغاء") { modelManager.cancelDownload() }
                            .font(.system(size: 12))
                            .foregroundColor(.red)
                    }
                }
                .padding(10)
                .background(Color.black.opacity(0.6))
                .cornerRadius(10)

            case let .awaitingInstallConfirmation(modelID, version):
                VStack(alignment: .leading, spacing: 8) {
                    Text("اكتمل تنزيل النموذج (الإصدار \(version)) — هل توافق على تثبيته الآن؟")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.yellow)
                    Text("سيتم الاحتفاظ بالنسخة السابقة تلقائياً لتمكينك من الرجوع إليها في أي وقت.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.85))
                    HStack(spacing: 10) {
                        Button("تأكيد وتثبيت النموذج") {
                            modelManager.confirmAndInstallDownloadedModel(modelID: modelID)
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.yellow)
                        .cornerRadius(8)

                        Button("تأجيل") {
                            modelManager.cancelDownload()
                        }
                        .font(.system(size: 12))
                        .foregroundColor(.white)
                    }
                }
                .padding(12)
                .background(Color.green.opacity(0.18))
                .cornerRadius(10)

            case let .failed(message):
                Text(message)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.red)
            }

            ForEach(modelManager.models) { model in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(model.titleArabic)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                if model.isActive {
                                    Text("نشط دون إنترنت")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.yellow)
                                        .cornerRadius(5)
                                }
                            }
                            Text("الإصدار: \(model.version) • الحجم: \(model.sizeMB) MB")
                                .font(.system(size: 11))
                                .foregroundColor(.gray)
                        }
                        Spacer()

                        if model.isInstalled {
                            if !model.isActive {
                                Button("تفعيل") {
                                    modelManager.activateModel(id: model.id)
                                }
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.yellow)
                                .cornerRadius(8)
                            }
                        } else {
                            Button("تنزيل مرة واحدة") {
                                modelManager.startOrResumeDownload(for: model.id)
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.yellow)
                            .cornerRadius(8)
                        }
                    }

                    Text(model.descriptionArabic)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.75))

                    HStack(spacing: 12) {
                        if let updateVer = model.availableUpdateVersion {
                            Button("تحديث يدوي إلى الإصدار \(updateVer)") {
                                modelManager.startOrResumeDownload(for: model.id)
                            }
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.cyan)
                        }

                        if let prevVer = model.previousInstalledVersion {
                            Button("الرجوع إلى النسخة السابقة (\(prevVer))") {
                                modelManager.rollbackToPreviousVersion(modelID: model.id)
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.orange)
                        }
                    }
                }
                .padding(12)
                .background(Color.black.opacity(0.45))
                .cornerRadius(10)
            }

            Button {
                modelManager.checkForModelUpdatesManually()
            } label: {
                Label("فحص تحديثات النماذج يدوياً", systemImage: "arrow.triangle.2.circlepath")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.yellow)
            }
        }
    }

    @ViewBuilder
    private func sectionCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(.yellow)
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
            }
            content()
        }
        .padding(15)
        .background(Color.white.opacity(0.06))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }

    private func privacyRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.yellow)
                .font(.system(size: 14))
                .frame(width: 20)
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.88))
        }
    }
}

// MARK: - صفحة حول التطبيق (القسم 1 والقسم 15: اسم التطبيق: ترجم لي، المطور: فـهـد بتصميم خط جميل، رقم الإصدار، وإخلاء المسؤولية)

struct AboutTarjimLiView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var modelManager = ModelDownloadManager.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 16)

                    // شعار واسم التطبيق: ترجم لي (TARJIM LI)
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color.yellow.opacity(0.32), Color.clear],
                                    center: .center,
                                    startRadius: 10,
                                    endRadius: 90
                                )
                            )
                            .frame(width: 150, height: 150)

                        RoundedRectangle(cornerRadius: 28)
                            .fill(Color.white.opacity(0.07))
                            .frame(width: 105, height: 105)
                            .overlay(
                                RoundedRectangle(cornerRadius: 28)
                                    .stroke(
                                        LinearGradient(
                                            colors: [.yellow, .orange.opacity(0.5)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 2
                                    )
                            )

                        VStack(spacing: 4) {
                            Image(systemName: "character.bubble.fill")
                                .font(.system(size: 38, weight: .bold))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.yellow, .white],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            Text("PS5")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .foregroundColor(.yellow)
                        }
                    }

                    VStack(spacing: 6) {
                        Text("ترجم لي")
                            .font(.system(size: 34, weight: .black))
                            .foregroundColor(.white)
                        Text("TARJIM LI")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .tracking(4)
                            .foregroundColor(.yellow)
                    }

                    // بطاقة المطور: فـهـد بتصميم خط عربي مزخرف وجميل (القسم 1 والقسم 15)
                    VStack(spacing: 10) {
                        Text("تطوير وتصميم")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.gray)

                        Text("فـهـد")
                            .font(.custom("GeezaPro-Bold", size: 42))
                            .tracking(3)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 1.0, green: 0.88, blue: 0.38),
                                        Color(red: 0.94, green: 0.68, blue: 0.16),
                                        Color(red: 1.0, green: 0.92, blue: 0.55)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .shadow(color: Color.yellow.opacity(0.45), radius: 10, x: 0, y: 2)
                            .padding(.horizontal, 36)
                            .padding(.vertical, 12)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(0.05))
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                LinearGradient(
                                                    colors: [.yellow.opacity(0.7), .clear, .yellow.opacity(0.7)],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                ),
                                                lineWidth: 1.5
                                            )
                                    )
                            )
                    }
                    .padding(.vertical, 8)

                    // أرقام الإصدارات
                    VStack(spacing: 10) {
                        infoRow(label: "رقم إصدار التطبيق", value: GeneralSettingsView.appVersionString)
                        Divider().background(Color.white.opacity(0.12))
                        infoRow(label: "إصدار نموذج الترجمة", value: modelManager.activeModelVersionString)
                        Divider().background(Color.white.opacity(0.12))
                        infoRow(label: "الجهاز المستهدف", value: "iPhone 15 (iOS 17.0 / iOS 18.0+)")
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(16)

                    // إخلاء المسؤولية الرسمي (القسم 1 والقسم 15)
                    VStack(spacing: 8) {
                        Text("إشعار قانوني وإخلاء مسؤولية")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.yellow)
                        Text("تطبيق «ترجم لي» (TARJIM LI) هو تطبيق مستقل وغير رسمي، وليس تابعاً أو معتمداً من شركة Sony Interactive Entertainment أو شركة Apple Inc. أو شركة Rockstar Games. جميع العلامات التجارية المذكورة تخص أصحابها.")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.04))
                    .cornerRadius(14)

                    Spacer(minLength: 20)
                }
                .padding(20)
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

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)
        }
    }
}

// MARK: - شاشة توثيق رخص المشاريع مفتوحة المصدر المضمنة (AGPL-3.0 وغيرها - القسم 17 و20)

struct OpenSourceLicensesView: View {
    @Environment(\.dismiss) private var dismiss

    private let components: [(name: String, license: String, summary: String)] = [
        ("chiaki-ng & ChiakiKit", "GNU AGPL-3.0-only", "نواة بروتوكول الاتصال والبث المحلي لجهاز PS5 Remote Play. يتوفر الكود المصدري الكامل للتطبيق ومكوناته بموجب رخصة AGPL-3.0."),
        ("iPlay5 Reference Core", "GNU AGPL-3.0-only", "جسر الاتصال مع VideoToolbox وMetal ومراقب الشبكة المحلية لنظام iOS."),
        ("Mbed TLS 3.6 LTS", "Apache License 2.0", "مكتبة التشفير القياسي لحزم جلسة Remote Play."),
        ("Opus Audio Codec", "BSD 3-Clause License", "مكتبة فك ترميز التدفق الصوتي."),
        ("nanopb", "zlib License", "مكتبة فك وترميز رسائل بروتوكول Takion Protobuf."),
        ("Jerasure & GF-Complete", "BSD 3-Clause License", "مكتبة تصحيح أخطاء حزم الفيديو الأمامي (FEC)."),
        ("خطوط Cairo / Tajawal / Amiri", "SIL Open Font License 1.1", "خطوط عربية مفتوحة المصدر مسموح بتضمينها وتوزيعها بحرية."),
        ("خط ثمانية (Thmanyah Font)", "رخصة شركة ثمانية الرسمية", "يُتاح استيراده محلياً من قِبل المستخدم مباشرة من الموقع الرسمي font.thmanyah.com التزاماً بعدم إعادة توزيع ملفات الخط الخام خارج الموقع الرسمي.")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("يلتزم تطبيق «ترجم لي» بشروط رخصة GNU Affero General Public License v3.0 (AGPL-3.0) وكافة رخص المكتبات مفتوحة المصدر المستخدمة:")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.85))

                    ForEach(components, id: \.name) { comp in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(comp.name)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.yellow)
                                Spacer()
                                Text(comp.license)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.yellow)
                                    .cornerRadius(6)
                            }
                            Text(comp.summary)
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.8))
                        }
                        .padding(14)
                        .background(Color.white.opacity(0.06))
                        .cornerRadius(12)
                    }
                }
                .padding(16)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("تراخيص المصادر المفتوحة")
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
