// SPDX-License-Identifier: AGPL-3.0-only
// TranslationSettingsView.swift
// ترجم لي (TARJIM LI) - صفحة إعدادات الترجمة المستقلة (القسم 11 بالكامل مع الحفظ التلقائي)

import SwiftUI

/// صفحة إعدادات الترجمة المستقلة (القسم 11)
/// تحفظ جميع التغييرات تلقائياً فور تعديلها
struct TranslationSettingsView: View {
    @ObservedObject var translationEngine = TranslationEngine.shared
    @State private var showResetConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 1. اللغة المصدر واللغة المستهدفة
                settingsCard(title: "اللغات المعتمدة", icon: "globe") {
                    HStack {
                        Text("اللغة المصدر (قراءة النصوص)")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white)
                        Spacer()
                        Text(translationEngine.preferences.sourceLanguage)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.yellow)
                    }
                    Divider().background(Color.white.opacity(0.15))
                    HStack {
                        Text("اللغة المستهدفة (الترجمة)")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white)
                        Spacer()
                        Text(translationEngine.preferences.targetLanguage)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.yellow)
                    }
                }

                // 2. وضع السرعة والدقة (سريع / متوازن [الافتراضي] / دقيق)
                settingsCard(title: "وضع سرعة ودقة الترجمة", icon: "gauge.with.dots.needle.67percent") {
                    Picker("وضع الترجمة", selection: $translationEngine.preferences.speedAccuracyMode) {
                        ForEach(TranslationSpeedAccuracyMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(translationEngine.preferences.speedAccuracyMode.descriptionArabic)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)

                    settingSlider(
                        title: "سرعة استجابة الترجمة",
                        value: $translationEngine.preferences.translationSpeedMultiplier,
                        range: 0.5...2.0,
                        format: "%.1fx"
                    )

                    settingSlider(
                        title: "حساسية دقة التحقق السياقي",
                        value: $translationEngine.preferences.accuracySensitivity,
                        range: 0.5...1.0,
                        format: "%.0f%%",
                        multiplierForDisplay: 100
                    )
                }

                // 3. عرض الحوارات والحركة والتلاشي والشفافية
                settingsCard(title: "سلوك شريط الحوارات والحركة والتلاشي", icon: "film.stack") {
                    Toggle("ظهور دائم للحوارات (إيقاف الاختفاء التلقائي)", isOn: $translationEngine.preferences.permanentDialogueDisplay)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)

                    if !translationEngine.preferences.permanentDialogueDisplay {
                        settingSlider(
                            title: "مدة ظهور الحوار قبل التلاشي",
                            value: $translationEngine.preferences.dialogueVisibilityDurationSeconds,
                            range: 2.0...12.0,
                            format: "%.1f ثانية"
                        )
                    }

                    settingSlider(
                        title: "سرعة حركة انتقال النص للأعلى",
                        value: $translationEngine.preferences.textMovementAnimationSpeed,
                        range: 0.15...0.80,
                        format: "%.2f ثانية"
                    )

                    settingSlider(
                        title: "سرعة التلاشي التدريجي",
                        value: $translationEngine.preferences.fadeOutDurationSeconds,
                        range: 0.3...2.0,
                        format: "%.1f ثانية"
                    )

                    settingSlider(
                        title: "المسافة بين الأسطر",
                        value: $translationEngine.preferences.lineSpacingPoints,
                        range: 2.0...16.0,
                        format: "%.0f pt"
                    )

                    settingSlider(
                        title: "شفافية النص الجديد (الأحدث في الأسفل)",
                        value: $translationEngine.preferences.newestDialogueOpacity,
                        range: 0.5...1.0,
                        format: "%.0f%%",
                        multiplierForDisplay: 100
                    )

                    settingSlider(
                        title: "شفافية الحوارات القديمة (الأعلى)",
                        value: $translationEngine.preferences.olderDialogueOpacity,
                        range: 0.2...0.9,
                        format: "%.0f%%",
                        multiplierForDisplay: 100
                    )
                }

                // 4. خيارات اسم الشخصية وعلامات الترقيم
                settingsCard(title: "أسماء الشخصيات وعلامات الترقيم", icon: "person.text.rectangle") {
                    Toggle("إظهار اسم الشخصية فوق الحوار عند توفره", isOn: $translationEngine.preferences.showSpeakerName)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)

                    Toggle("إظهار علامات الترقيم العربية في الترجمة", isOn: $translationEngine.preferences.includePunctuation)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)
                }

                // 5. خيارات مستقلة لترجمة فئات النصوص غير الحوارية (الوضع الثاني: ملء شاشة اللعبة)
                settingsCard(title: "فئات النصوص غير الحوارية (لوضع ملء شاشة اللعبة)", icon: "rectangle.3.group.bubble.left.fill") {
                    Text("تعمل هذه الخيارات المستقلة في «الوضع الثاني: ملء شاشة اللعبة» المسؤول وحده عن ترجمة عناصر واجهة اللعبة:")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)

                    ForEach(GameTextCategory.allCases.filter { !$0.isDialogue }) { category in
                        Toggle(
                            category.rawValue,
                            isOn: Binding(
                                get: { translationEngine.preferences.isCategoryEnabled(category) },
                                set: { enabled in translationEngine.preferences.setCategory(category, enabled: enabled) }
                            )
                        )
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .tint(.yellow)
                    }
                }

                // 6. إعادة ضبط إعدادات الترجمة
                Button {
                    showResetConfirmation = true
                } label: {
                    Label("إعادة ضبط إعدادات الترجمة للوضع الافتراضي", systemImage: "arrow.counterclockwise")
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
        .navigationTitle("إعدادات الترجمة")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft)
        .confirmationDialog(
            "هل تريد إعادة ضبط جميع إعدادات الترجمة إلى القيم الافتراضية (وضع متوازن، 5 ثوانٍ، وتفعيل كافة الفئات)؟",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("إعادة الضبط", role: .destructive) {
                translationEngine.resetPreferencesToDefault()
            }
            Button("إلغاء", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func settingsCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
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

    @ViewBuilder
    private func settingSlider(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        format: String,
        multiplierForDisplay: Double = 1.0
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.9))
                Spacer()
                Text(String(format: format, value.wrappedValue * multiplierForDisplay))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.yellow)
            }
            Slider(value: value, in: range)
                .tint(.yellow)
        }
    }
}
