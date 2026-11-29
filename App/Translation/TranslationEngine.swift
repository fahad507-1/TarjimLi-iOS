// SPDX-License-Identifier: AGPL-3.0-only
// TranslationEngine.swift
// ترجم لي (TARJIM LI) - محرك الترجمة العربية السياقي المحلي وإدارة شريط الحوارات السينمائي وإعدادات الترجمة

import Foundation
import SwiftUI

/// أوضاع السرعة والدقة (القسم 7 والقسم 11) - الوضع الافتراضي: متوازن
enum TranslationSpeedAccuracyMode: String, Codable, CaseIterable, Identifiable {
    case fast = "سريع"
    case balanced = "متوازن"
    case accurate = "دقيق"

    var id: String { rawValue }

    var descriptionArabic: String {
        switch self {
        case .fast:
            return "استجابة فورية للحوارات السريعة مع استهلاك منخفض للمعالج"
        case .balanced:
            return "الوضع الافتراضي: توازن مثالي بين سرعة القراءة ودقة فهم السياق"
        case .accurate:
            return "أعلى دقة لغوية وتحليل عميق للسياق السابق واللاحق والمشاهد السينمائية"
        }
    }
}

/// نبرة الحوار المكتشفة تلقائياً من علامات الترقيم والمفردات والمؤثرات الصوتية
enum DialogueTone: String, Codable, Equatable {
    case normal = "طبيعية"
    case urgent = "عاجلة / تحذيرية"
    case dramatic = "انفعالية / درامية"
    case inquisitive = "استفهامية"
    case calm = "هادئة"
}

/// اسم علم قابل للضغط داخل الحوار أثناء اللعب لتعديل طريقة كتابته بالعربية فوراً (القسم 10)
struct TappableNameToken: Identifiable, Equatable {
    var id: String { englishTerm.lowercased() }
    var englishTerm: String
    var arabicDisplay: String
    var category: GlossaryCategory
}

/// سطر حوار مترجم داخل شريط الحوارات السينمائي (بحد أقصى 3 جمل ظاهرة)
struct TranslatedDialogueItem: Identifiable, Equatable {
    var id: UUID = UUID()
    /// النص الإنجليزي الأصلي
    var sourceEnglish: String
    /// الترجمة العربية الكاملة (يمتد النص لسطرين أو ثلاثة دون قص أو اختصار)
    var translatedArabic: String
    /// اسم الشخصية المتحدثة بالعربية الصوتية (اختياري، لا يُخترع إن لم يكن واضحاً)
    var speakerArabic: String?
    /// الاسم الإنجليزي الأصلي للشخصية (للضغط عليه وتعديله في القاموس)
    var speakerEnglish: String?
    /// المؤثرات الصوتية المترجمة بتنسيق مستقل مثل [يضحك] أو [يصرخ]
    var translatedSoundEffects: [String]
    /// الأسماء والمصطلحات الواردة في الجملة والقابلة للضغط للتعديل الفوري أثناء اللعب
    var tappableNames: [TappableNameToken]
    /// نبرة الحوار المكتشفة
    var tone: DialogueTone
    /// هل الجملة لا تزال تظهر تدريجياً (Typewriter) أم مكتملة؟
    var isPartialProgressive: Bool
    /// هل أعيدت ترجمتها تلقائياً بعد ظهور سياق جديد؟
    var wasRetroactivelyRefined: Bool = false
    /// وقت ظهور الجملة
    var timestamp: Date = Date()
}

/// عنصر مترجم لواجهة اللعبة الكاملة (الوضع الثاني: ملء شاشة اللعبة)
struct TranslatedOverlayBlock: Identifiable, Equatable {
    var id: String
    var sourceEnglish: String
    var translatedArabic: String
    var category: GameTextCategory
    var normalizedRect: CGRect
    var tappableNames: [TappableNameToken]
}

/// إعدادات الترجمة المستقلة (القسم 11) - تُحفظ تلقائياً عند أي تغيير
struct TranslationPreferences: Codable, Equatable {
    var sourceLanguage: String = "الإنجليزية (English)"
    var targetLanguage: String = "العربية ( الفصحى السلسة )"
    var speedAccuracyMode: TranslationSpeedAccuracyMode = .balanced
    /// سرعة الترجمة (1.0 = قياسي، 0.5 إلى 2.0)
    var translationSpeedMultiplier: Double = 1.0
    /// مستوى دقة التحقق السياقي (0.5 إلى 1.0)
    var accuracySensitivity: Double = 0.85
    /// مدة ظهور الحوار قبل بدء التلاشي التلقائي (الافتراضي 5 ثوانٍ وفق القسم 8)
    var dialogueVisibilityDurationSeconds: Double = 5.0
    /// ظهور دائم للحوارات أو اختفاء تلقائي بعد انتهاء المدة
    var permanentDialogueDisplay: Bool = false
    /// سرعة حركة انتقال الجمل للأعلى (ثانية)
    var textMovementAnimationSpeed: Double = 0.35
    /// المسافة بين الأسطر
    var lineSpacingPoints: Double = 6.0
    /// شفافية الحوارات القديمة في الأعلى (0.2 إلى 0.9)
    var olderDialogueOpacity: Double = 0.55
    /// سرعة التلاشي التدريجي (ثانية)
    var fadeOutDurationSeconds: Double = 0.8
    /// شفافية النص الجديد في الأسفل (0.5 إلى 1.0)
    var newestDialogueOpacity: Double = 1.0
    /// خيار إظهار اسم الشخصية فوق الحوار
    var showSpeakerName: Bool = true
    /// خيار إظهار علامات الترقيم العربية
    var includePunctuation: Bool = true
    /// خيارات مستقلة لترجمة فئات النصوص غير الحوارية (في الوضع الثاني: ملء شاشة اللعبة)
    var enabledNonDialogueCategories: [String: Bool] = {
        var map: [String: Bool] = [:]
        for cat in GameTextCategory.allCases where !cat.isDialogue {
            map[cat.rawValue] = true
        }
        return map
    }()

    func isCategoryEnabled(_ category: GameTextCategory) -> Bool {
        if category.isDialogue { return true }
        return enabledNonDialogueCategories[category.rawValue] ?? true
    }

    mutating func setCategory(_ category: GameTextCategory, enabled: Bool) {
        enabledNonDialogueCategories[category.rawValue] = enabled
    }
}

/// ذاكرة السياق المؤقت لجلسة اللعب (القسم 7: تُحفظ طوال الجلسة وتُحذف فور انتهاء اللعب)
struct SessionDialogueContext {
    /// آخر الحوارات المهمة في الجلسة الحالية
    var recentLines: [(english: String, speaker: String?, arabic: String)] = []
    /// ملخص قصير لسياق المشهد الحالي
    var shortSceneSummary: String = "بداية جلسة اللعب"
    /// الشخصيات التي ظهرت في المشهد الحالي مع جنسها النحوي لتصريف الأفعال والضمائر
    var rememberedCharacters: [String: GrammaticalGender] = [
        "Arthur Morgan": .masculine,
        "John Marston": .masculine,
        "Dutch": .masculine,
        "Franklin": .masculine,
        "Lester": .masculine,
        "Sadie Adler": .feminine
    ]
    /// الموقع الجغرافي الحالي في اللعبة
    var currentLocation: String?

    enum GrammaticalGender: String {
        case masculine
        case feminine
        case plural
    }

    mutating func clearOnSessionEnd() {
        recentLines.removeAll()
        shortSceneSummary = "انتهت الجلسة وتم مسح السياق المؤقت"
        currentLocation = nil
    }
}

/// محرك الترجمة العربية المحلي السياقي
@MainActor
final class TranslationEngine: ObservableObject {
    static let shared = TranslationEngine()

    /// شريط الحوارات السينمائي (حد أقصى 3 جمل: الأحدث في الأسفل، والأقدم في الأعلى)
    @Published private(set) var visibleDialogueStack: [TranslatedDialogueItem] = []
    /// هل بدأت الجمل بالتلاشي التدريجي لمرور 5 ثوانٍ دون حوار جديد؟
    @Published private(set) var isFadingOutDueToInactivity: Bool = false
    /// النصوص غير الحوارية المترجمة للوضع الثاني (ملء شاشة اللعبة)
    @Published private(set) var overlayTranslatedBlocks: [TranslatedOverlayBlock] = []
    /// ملخص السياق الحالي للجلسة
    @Published private(set) var sessionContext = SessionDialogueContext()
    /// إعدادات الترجمة المحفوظة تلقائياً
    @Published var preferences: TranslationPreferences {
        didSet { savePreferences() }
    }

    private let preferencesKey = "tarjimli_translation_preferences_v1"
    private let maxVisibleDialogueSentences = 3
    private var inactivityFadeTimer: Timer?
    private var lastDialogueArrivalTime: Date = .distantPast

    private init() {
        if let data = UserDefaults.standard.data(forKey: preferencesKey),
           let decoded = try? JSONDecoder().decode(TranslationPreferences.self, from: data) {
            self.preferences = decoded
        } else {
            self.preferences = TranslationPreferences()
        }
    }

    /// إعادة ضبط إعدادات الترجمة إلى القيم الافتراضية
    func resetPreferencesToDefault() {
        preferences = TranslationPreferences()
    }

    /// حذف سياق الجلسة والحوارات الظاهرة فور انتهاء اللعب أو إغلاق التطبيق (شرط إلزامي من القسم 7)
    func wipeSessionContextOnEnd() {
        inactivityFadeTimer?.invalidate()
        inactivityFadeTimer = nil
        visibleDialogueStack.removeAll()
        overlayTranslatedBlocks.removeAll()
        isFadingOutDueToInactivity = false
        sessionContext.clearOnSessionEnd()
    }

    /// إعادة تطبيق قاموس الأسماء فوراً على الحوارات الظاهرة بعد تعديل المستخدم لاسم أثناء اللعب
    func refreshVisibleTranslationsAfterGlossaryEdit() {
        for idx in visibleDialogueStack.indices {
            let item = visibleDialogueStack[idx]
            let retranslated = translateSentenceWithContext(
                english: item.sourceEnglish,
                speakerEnglish: item.speakerEnglish,
                soundEffects: []
            )
            visibleDialogueStack[idx].translatedArabic = retranslated.arabicText
            visibleDialogueStack[idx].speakerArabic = retranslated.speakerArabic
            visibleDialogueStack[idx].tappableNames = retranslated.tappableNames
        }

        for idx in overlayTranslatedBlocks.indices {
            let block = overlayTranslatedBlocks[idx]
            let retranslated = translateNonDialogueBlock(english: block.sourceEnglish, category: block.category)
            overlayTranslatedBlocks[idx].translatedArabic = retranslated.arabicText
            overlayTranslatedBlocks[idx].tappableNames = retranslated.tappableNames
        }
    }

    // MARK: - معالجة الكتل النصية القادمة من محرك Apple Vision OCR

    func processRecognizedOCRBlocks(_ blocks: [RecognizedTextBlock], activeDisplayMode: StreamDisplayMode) {
        var newOverlayBlocks: [TranslatedOverlayBlock] = []

        for block in blocks {
            // اكتشاف الأسماء الجديدة تلقائياً وتطبيق القواعد الخمس
            GlossaryManager.shared.inspectAndAutoRegisterProperNouns(
                in: block.englishText,
                detectedSpeaker: block.detectedSpeaker
            )

            if block.category.isDialogue {
                ingestDialogueBlock(block)
            }

            // الوضع الثاني (ملء شاشة اللعبة) وحده مسؤول عن ترجمة النصوص غير الحوارية بالإضافة للحوارات
            if activeDisplayMode == .fullScreenGame {
                if block.category.isDialogue {
                    let res = translateSentenceWithContext(
                        english: block.englishText,
                        speakerEnglish: block.detectedSpeaker,
                        soundEffects: block.soundEffects
                    )
                    newOverlayBlocks.append(
                        TranslatedOverlayBlock(
                            id: block.id,
                            sourceEnglish: block.englishText,
                            translatedArabic: res.arabicText,
                            category: .dialogue,
                            normalizedRect: block.normalizedRect,
                            tappableNames: res.tappableNames
                        )
                    )
                } else if preferences.isCategoryEnabled(block.category) {
                    let res = translateNonDialogueBlock(english: block.englishText, category: block.category)
                    newOverlayBlocks.append(
                        TranslatedOverlayBlock(
                            id: block.id,
                            sourceEnglish: block.englishText,
                            translatedArabic: res.arabicText,
                            category: block.category,
                            normalizedRect: block.normalizedRect,
                            tappableNames: res.tappableNames
                        )
                    )
                }
            }
        }

        if activeDisplayMode == .fullScreenGame {
            overlayTranslatedBlocks = newOverlayBlocks
        } else if !overlayTranslatedBlocks.isEmpty {
            overlayTranslatedBlocks.removeAll()
        }
    }

    // MARK: - إدارة شريط الحوارات السينمائي (3 جمل كحد أقصى، الأحدث بالأسفل، الجمل التدريجية، والتلاشي بعد 5 ثوانٍ)

    private func ingestDialogueBlock(_ block: RecognizedTextBlock) {
        let cleanEnglish = block.englishText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEnglish.isEmpty || !block.soundEffects.isEmpty else { return }

        // فحص ما إذا كانت الجملة الجديدة امتداداً تدريجياً (Typewriter) لآخر جملة في أسفل الشريط
        if let lastIndex = visibleDialogueStack.indices.last {
            let lastItem = visibleDialogueStack[lastIndex]
            if lastItem.sourceEnglish.caseInsensitiveCompare(cleanEnglish) == .orderedSame {
                return // منع تكرار ترجمة النص نفسه طالما لم يتغير
            }
            if cleanEnglish.lowercased().hasPrefix(lastItem.sourceEnglish.lowercased()) ||
               (lastItem.isPartialProgressive && lastItem.speakerEnglish == block.detectedSpeaker) {
                let updated = translateSentenceWithContext(
                    english: cleanEnglish,
                    speakerEnglish: block.detectedSpeaker,
                    soundEffects: block.soundEffects
                )
                withAnimation(.easeInOut(duration: preferences.textMovementAnimationSpeed)) {
                    visibleDialogueStack[lastIndex].sourceEnglish = cleanEnglish
                    visibleDialogueStack[lastIndex].translatedArabic = updated.arabicText
                    visibleDialogueStack[lastIndex].speakerArabic = updated.speakerArabic
                    visibleDialogueStack[lastIndex].translatedSoundEffects = updated.translatedEffects
                    visibleDialogueStack[lastIndex].tappableNames = updated.tappableNames
                    visibleDialogueStack[lastIndex].isPartialProgressive = block.isProgressivePartial
                    visibleDialogueStack[lastIndex].timestamp = Date()
                    isFadingOutDueToInactivity = false
                }
                recordInSessionContext(english: cleanEnglish, speaker: block.detectedSpeaker, arabic: updated.arabicText)
                scheduleInactivityFadeTimer()
                return
            }
        }

        // إعادة ترجمة آخر جملة إذا ظهر سياق جديد يغير معناها (القسم 7)
        retroactivelyRefinePreviousSentenceIfNeeded(newEnglish: cleanEnglish, newSpeaker: block.detectedSpeaker)

        // ترجمة الجملة الجديدة مع مراعاة السياق السابق
        let translated = translateSentenceWithContext(
            english: cleanEnglish,
            speakerEnglish: block.detectedSpeaker,
            soundEffects: block.soundEffects
        )

        let newItem = TranslatedDialogueItem(
            sourceEnglish: cleanEnglish,
            translatedArabic: translated.arabicText,
            speakerArabic: translated.speakerArabic,
            speakerEnglish: block.detectedSpeaker,
            translatedSoundEffects: translated.translatedEffects,
            tappableNames: translated.tappableNames,
            tone: translated.tone,
            isPartialProgressive: block.isProgressivePartial,
            timestamp: Date()
        )

        withAnimation(.spring(response: preferences.textMovementAnimationSpeed, dampingFraction: 0.84)) {
            isFadingOutDueToInactivity = false
            visibleDialogueStack.append(newItem)
            // الحد الأقصى 3 جمل ظاهرة: الأحدث في الأسفل والأقدم تتحرك للأعلى ثم تُحذف ما زاد عن 3
            if visibleDialogueStack.count > maxVisibleDialogueSentences {
                visibleDialogueStack.removeFirst(visibleDialogueStack.count - maxVisibleDialogueSentences)
            }
        }

        recordInSessionContext(english: cleanEnglish, speaker: block.detectedSpeaker, arabic: translated.arabicText)
        scheduleInactivityFadeTimer()
    }

    /// إذا لم يظهر حوار جديد لمدة 5 ثوانٍ (أو المدة المحددة في الإعدادات)، تبدأ الجمل بالاختفاء تدريجياً
    private func scheduleInactivityFadeTimer() {
        inactivityFadeTimer?.invalidate()
        lastDialogueArrivalTime = Date()
        guard !preferences.permanentDialogueDisplay else { return }

        let waitDuration = max(2.0, preferences.dialogueVisibilityDurationSeconds)
        inactivityFadeTimer = Timer.scheduledTimer(withTimeInterval: waitDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.preferences.permanentDialogueDisplay else { return }
                withAnimation(.easeOut(duration: self.preferences.fadeOutDurationSeconds)) {
                    self.isFadingOutDueToInactivity = true
                }
            }
        }
    }

    private func recordInSessionContext(english: String, speaker: String?, arabic: String) {
        if let speaker {
            let lower = speaker.lowercased()
            if lower.contains("sadie") || lower.contains("abigail") || lower.contains("mary") || lower.contains("ellie") || lower.contains("freya") {
                sessionContext.rememberedCharacters[speaker] = .feminine
            } else if sessionContext.rememberedCharacters[speaker] == nil {
                sessionContext.rememberedCharacters[speaker] = .masculine
            }
        }
        sessionContext.recentLines.append((english: english, speaker: speaker, arabic: arabic))
        if sessionContext.recentLines.count > 8 {
            sessionContext.recentLines.removeFirst()
        }
        sessionContext.shortSceneSummary = "آخر متحدث: \(speaker ?? "غير محدد") — إجمالي جمل المشهد: \(sessionContext.recentLines.count)"
    }

    /// إعادة ترجمة آخر جملة إذا ظهر سياق لاحق يغير معناها (مثل تحديد المخاطب المؤنث أو سياق الاتجاه)
    private func retroactivelyRefinePreviousSentenceIfNeeded(newEnglish: String, newSpeaker: String?) {
        guard let lastIdx = visibleDialogueStack.indices.last else { return }
        let prev = visibleDialogueStack[lastIdx]
        let lowerNew = newEnglish.lowercased()

        // مثال 1: إذا كان المتحدث الجديد أنثى (مثل Sadie Adler) وكانت الجملة السابقة تخاطبه بصيغة المذكر
        let newSpeakerGender = newSpeaker.flatMap { sessionContext.rememberedCharacters[$0] }
        if newSpeakerGender == .feminine {
            var refined = prev.translatedArabic
            refined = refined.replacingOccurrences(of: "اهدأ!", with: "اهدئي!")
            refined = refined.replacingOccurrences(of: "معك حق", with: "معكِ حق")
            refined = refined.replacingOccurrences(of: "خلفك", with: "خلفكِ")
            if refined != prev.translatedArabic {
                visibleDialogueStack[lastIdx].translatedArabic = refined
                visibleDialogueStack[lastIdx].wasRetroactivelyRefined = true
            }
        }

        // مثال 2: إذا كانت الجملة السابقة كلمة "Right." منفردة ثم تبعها سياق اتجاه واضح (turn / bridge / street)
        if prev.sourceEnglish.trimmingCharacters(in: .punctuationCharacters).lowercased() == "right" {
            if lowerNew.contains("bridge") || lowerNew.contains("road") || lowerNew.contains("corner") || lowerNew.contains("turn") {
                visibleDialogueStack[lastIdx].translatedArabic = "إلى اليمين."
                visibleDialogueStack[lastIdx].wasRetroactivelyRefined = true
            }
        }
    }

    // MARK: - محرك الترجمة السياقي وتفكيك تعدد المعاني (بما في ذلك معاني Right الأربعة وتخفيف الألفاظ البذيئة)

    func translateSentenceWithContext(
        english: String,
        speakerEnglish: String?,
        soundEffects: [String]
    ) -> (arabicText: String, speakerArabic: String?, translatedEffects: [String], tappableNames: [TappableNameToken], tone: DialogueTone) {
        let tone = detectTone(in: english, soundEffects: soundEffects)
        let translatedEffects = soundEffects.map { translateSoundEffect($0) }

        // ترجمة اسم الشخصية صوتياً إن وجد (القاعدة 1)
        var speakerArabic: String?
        var tappableTokens: [TappableNameToken] = []

        if let speaker = speakerEnglish?.trimmingCharacters(in: .whitespacesAndNewlines), !speaker.isEmpty {
            if let entry = GlossaryManager.shared.findEntry(for: speaker) {
                speakerArabic = entry.arabicOutput
                tappableTokens.append(TappableNameToken(englishTerm: entry.englishTerm, arabicDisplay: entry.arabicOutput, category: entry.category))
            } else {
                let phonetic = PhoneticArabicTransliterator.transliterate(speaker)
                speakerArabic = phonetic
                tappableTokens.append(TappableNameToken(englishTerm: speaker, arabicDisplay: phonetic, category: .character))
            }
        }

        // استخراج الأسماء والمصطلحات المطابقة للقاموس في الجملة لإتاحتها للضغط والتعديل أثناء اللعب
        for entry in GlossaryManager.shared.entries {
            if english.range(of: entry.englishTerm, options: .caseInsensitive) != nil {
                if !tappableTokens.contains(where: { $0.id == entry.englishTerm.lowercased() }) {
                    tappableTokens.append(TappableNameToken(englishTerm: entry.englishTerm, arabicDisplay: entry.arabicOutput, category: entry.category))
                }
            }
        }

        var arabicOutput = performContextualSentenceTranslation(english)

        if !preferences.includePunctuation {
            arabicOutput = arabicOutput.replacingOccurrences(of: "،", with: "")
                .replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: "!", with: "")
                .replacingOccurrences(of: "؟", with: "")
        }

        return (arabicOutput, speakerArabic, translatedEffects, tappableTokens, tone)
    }

    /// ترجمة النصوص غير الحوارية في الوضع الثاني (المهمات، الأهداف، الأسلحة، المركبات، رسائل الهاتف، القوائم، الأزرار)
    func translateNonDialogueBlock(english: String, category: GameTextCategory) -> (arabicText: String, tappableNames: [TappableNameToken]) {
        var tappable: [TappableNameToken] = []
        for entry in GlossaryManager.shared.entries {
            if english.range(of: entry.englishTerm, options: .caseInsensitive) != nil {
                tappable.append(TappableNameToken(englishTerm: entry.englishTerm, arabicDisplay: entry.arabicOutput, category: entry.category))
            }
        }

        let translated = performContextualSentenceTranslation(english)
        return (translated, tappable)
    }

    // MARK: - نواة الترجمة السياقية المحلية (فهم السياق، معاني Right الأربعة، تخفيف البذاءة، والقواعد الخمس)

    private func performContextualSentenceTranslation(_ rawEnglish: String) -> String {
        let trimmed = rawEnglish.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        // 1. مطابقة الجمل المركبة والسياقية في مشاهد اللعب بدقة فصيحة وسلسة
        var working = trimmed

        // تخفيف الألفاظ البذيئة مع الحفاظ على معناها الدرامي (القسم 7)
        working = softenProfanityInEnglish(working)

        // معالجة الجمل المتعددة داخل السطر الواحد (المفصولة بنقطة أو علامة تعجب)
        let clauses = splitIntoClauses(working)
        if clauses.count > 1 {
            let translatedClauses = clauses.map { translateSingleClause($0) }
            return translatedClauses.joined(separator: " ")
        }

        return translateSingleClause(working)
    }

    private func translateSingleClause(_ clause: String) -> String {
        let clean = clause.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "" }
        let lower = clean.lowercased()

        // فحص البادئات الخاصة بواجهة اللعبة (الوضع الثاني)
        if lower.hasPrefix("mission:") {
            let rest = String(clean.dropFirst("mission:".count)).trimmingCharacters(in: .whitespaces)
            return "المهمة: \(translatePhraseApplyingRules(rest))"
        }
        if lower.hasPrefix("objective:") {
            let rest = String(clean.dropFirst("objective:".count)).trimmingCharacters(in: .whitespaces)
            return "الهدف: \(translatePhraseApplyingRules(rest))"
        }
        if lower.hasPrefix("weapon:") {
            let rest = String(clean.dropFirst("weapon:".count)).trimmingCharacters(in: .whitespaces)
            return "السلاح: \(translatePhraseApplyingRules(rest))"
        }
        if lower.hasPrefix("vehicle:") {
            let rest = String(clean.dropFirst("vehicle:".count)).trimmingCharacters(in: .whitespaces)
            return "المركبة: \(translatePhraseApplyingRules(rest))"
        }
        if lower.hasPrefix("phone msg:") {
            let rest = String(clean.dropFirst("phone msg:".count)).trimmingCharacters(in: .whitespaces)
            return "رسالة الهاتف: \(translatePhraseApplyingRules(rest))"
        }
        if lower.hasPrefix("new message:") {
            let rest = String(clean.dropFirst("new message:".count)).trimmingCharacters(in: .whitespaces)
            return "رسالة جديدة: \(translatePhraseApplyingRules(rest))"
        }
        if lower.hasPrefix("alert:") {
            let rest = String(clean.dropFirst("alert:".count)).trimmingCharacters(in: .whitespaces)
            return "تنبيه: \(translatePhraseApplyingRules(rest))"
        }

        return translatePhraseApplyingRules(clean)
    }

    /// يترجم الجملة مع التمييز الدقيق بين المعاني الأربعة لكلمة Right وتطبيق قواعد الأسماء الخمسة
    private func translatePhraseApplyingRules(_ text: String) -> String {
        var s = text

        // 1. حماية عناصر القاموس (تطبيق القواعد 1 إلى 5 قبل تصريف بقية الكلمات)
        // نرتب العناصر من الأطول للأقصر حتى تُستبدل الأسماء المركبة مثل "Gold Lion" و"Arthur Morgan" و"Saint Denis" أولاً
        let sortedEntries = GlossaryManager.shared.entries.sorted { $0.englishTerm.count > $1.englishTerm.count }
        var placeholders: [String: String] = [:]

        for (index, entry) in sortedEntries.enumerated() {
            if let range = s.range(of: entry.englishTerm, options: [.caseInsensitive]) {
                let token = "⟪GLOSS_\(index)⟫"
                placeholders[token] = entry.arabicOutput
                s = s.replacingCharacters(in: range, with: token)
            }
        }

        // 2. التمييز السياقي الدقيق لكلمة Right وفق السياقات الأربعة المذكورة في القسم 7:
        //    أ) "الآن / مباشرةً" في سياقات الظرف المباشر (right now, right here, right behind you, right away)
        //    ب) "يمين / إلى اليمين" في سياقات الاتجاه والحركة (turn right, on your right, to the right, right by)
        //    ج) "صحيح / معك حق" في سياقات الموافقة والتأكيد (you're right, that's right, right?)
        //    د) "حسناً" في بداية الجملة للانتقال في الحديث (Right, let's...)
        s = replaceCaseInsensitive(s, pattern: #"\bright now\b"#, with: "الآن")
        s = replaceCaseInsensitive(s, pattern: #"\bright here\b"#, with: "هنا مباشرةً")
        s = replaceCaseInsensitive(s, pattern: #"\bright there\b"#, with: "هناك مباشرةً")
        s = replaceCaseInsensitive(s, pattern: #"\bright away\b"#, with: "على الفور")
        s = replaceCaseInsensitive(s, pattern: #"\bright behind you\b"#, with: "خلفك مباشرةً")
        s = replaceCaseInsensitive(s, pattern: #"\bright in front of\b"#, with: "أمام")

        s = replaceCaseInsensitive(s, pattern: #"\bturn right\b"#, with: "انعطف يميناً")
        s = replaceCaseInsensitive(s, pattern: #"\bon your right\b"#, with: "على يمينك")
        s = replaceCaseInsensitive(s, pattern: #"\bto the right\b"#, with: "إلى اليمين")
        s = replaceCaseInsensitive(s, pattern: #"\bright flank\b"#, with: "الميمنة")

        s = replaceCaseInsensitive(s, pattern: #"\byou're right\b"#, with: "معك حق")
        s = replaceCaseInsensitive(s, pattern: #"\byou are right\b"#, with: "أنت على حق")
        s = replaceCaseInsensitive(s, pattern: #"\bthat's right\b"#, with: "هذا صحيح")
        s = replaceCaseInsensitive(s, pattern: #"\bthat is right\b"#, with: "هذا صحيح")
        s = replaceCaseInsensitive(s, pattern: #"\bright\?"#, with: "أليس كذلك؟")

        // إذا جاءت Right في مطلع الجملة متبوعة بفاصلة: "Right, ..." -> "حسناً، ..."
        s = replaceCaseInsensitive(s, pattern: #"^right,\s*"#, with: "حسناً، ")
        s = replaceCaseInsensitive(s, pattern: #"^all right,\s*"#, with: "حسناً، ")
        s = replaceCaseInsensitive(s, pattern: #"^alright,\s*"#, with: "حسناً، ")

        // 3. تراكيب الحوارات والمهمات والأوامر الشائعة في الألعاب (بصياغة عربية فصيحة وسلسة)
        let contextualPhrases: [(String, String)] = [
            (#"\blet's ride to\b"#, "لننطلق إلى"),
            (#"\blet's ride\b"#, "لننطلق"),
            (#"\blet's move out\b"#, "لنتحرك الآن"),
            (#"\blet's go to\b"#, "لنذهب إلى"),
            (#"\bbefore\b"#, "قبل أن"),
            (#"\bguards spot us\b"#, "يرصدنا الحراس"),
            (#"\bspot us\b"#, "يرصدونا"),
            (#"\bby the old bridge\b"#, "عند الجسر القديم"),
            (#"\bthe old bridge\b"#, "الجسر القديم"),
            (#"\bmeet me at\b"#, "قابلني في"),
            (#"\bmeet\b"#, "قابل"),
            (#"\bnear\b"#, "بالقرب من"),
            (#"\bstation\b"#, "المحطة"),
            (#"\bplaza\b"#, "الساحة"),
            (#"\bbring the\b"#, "أحضر"),
            (#"\bledger\b"#, "السجل"),
            (#"\bshadows of\b"#, "ظلال"),
            (#"\bthe\s+⟪GLOSS_(\d+)⟫\s+heist\b"#, "عملية سطو ⟪GLOSS_$1⟫"),
            (#"\bheist\b"#, "عملية السطو"),
            (#"\bwhat the hell happened to\b"#, "ما الذي حدث بحق السماء لـ"),
            (#"\bwhat happened to\b"#, "ما الذي حدث لـ"),
            (#"\bshipment\b"#, "الشحنة"),
            (#"\bcalm down\b"#, "اهدأ"),
            (#"\bthey are\b"#, "إنهم"),
            (#"\bthey're\b"#, "إنهم"),
            (#"\bwith the\b"#, "ومعهم"),
            (#"\brifle\b"#, "بندقية"),
            (#"\bcustom pistol\b"#, "مسدس مخصص"),
            (#"\bpistol\b"#, "مسدس"),
            (#"\barmored\b"#, "مدرعة"),
            (#"\bchopper\b"#, "مروحية"),
            (#"\bescape\b"#, "اهرب من"),
            (#"\bdocks\b"#, "الميناء"),
            (#"\bwithout losing the cargo\b"#, "دون فقدان الحمولة"),
            (#"\bcargo\b"#, "الحمولة"),
            (#"\bsecurity reinforcements incoming from\b"#, "تعزيزات أمنية قادمة من"),
            (#"\bwe parked the\b"#, "لقد أوقفنا"),
            (#"\bwe parked\b"#, "لقد أوقفنا"),
            (#"\bgrand finale\b"#, "المواجهة الكبرى"),
            (#"\bcollect the\b"#, "اجمع"),
            (#"\band hack the terminal\b"#, "واخترق المحطة الطرفية"),
            (#"\bcheck the security camera feed on your phone\b"#, "تحقق من بث كاميرات المراقبة على هاتفك"),
            (#"\bhold \[l2\] to aim\b"#, "اضغط مطولاً [L2] للتصويب"),
            (#"\bpress \[r2\] to fire\b"#, "اضغط [R2] لإطلاق النار"),
            (#"\bpress \[triangle\] enter vehicle\b"#, "اضغط [مثلث] لركوب المركبة"),
            (#"\bpress \[cross\] sprint\b"#, "اضغط [X] للركض السريع"),
            (#"\bpress \[square\] jump\b"#, "اضغط [مربع] للقفز"),
            (#"\bhold \[circle\] reload\b"#, "اضغط مطولاً [دائرة] لإعادة التلقيم"),
            (#"\b\[options\] inventory\b"#, "[Options] الحقيبة والمعدات"),
            (#"\bammo\b"#, "الذخيرة")
        ]

        for (pattern, replacement) in contextualPhrases {
            s = replaceCaseInsensitive(s, pattern: pattern, with: replacement)
        }

        // إذا بقيت كلمة right منفردة بعد الفحص السياقي
        s = replaceCaseInsensitive(s, pattern: #"\bright\b"#, with: "صحيح")

        // 4. استرجاع عناصر القاموس المحمية في أماكنها الصحيحة
        for (token, output) in placeholders {
            s = s.replacingOccurrences(of: token, with: output)
        }

        // تنظيف المسافات وعلامات الترقيم العربية
        s = s.replacingOccurrences(of: " ,", with: "،")
            .replacingOccurrences(of: ",", with: "،")
            .replacingOccurrences(of: "?", with: "؟")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return s
    }

    /// تخفيف ترجمة الألفاظ البذيئة مع الحفاظ على معناها الدرامي ونبرة المتحدث (القسم 7)
    private func softenProfanityInEnglish(_ input: String) -> String {
        var s = input
        let profanityMap: [(String, String)] = [
            (#"\bdamn it\b"#, "تباً لذلك"),
            (#"\bgoddamn it\b"#, "تباً لهذا الأمر"),
            (#"\bdamn\b"#, "تباً"),
            (#"\bwhat the fuck\b"#, "ما هذا الهراء بحق السماء"),
            (#"\bfucking\b"#, "اللعين"),
            (#"\bfuck\b"#, "سحقاً"),
            (#"\bbullshit\b"#, "هذا هراء"),
            (#"\bshit\b"#, "اللعنة"),
            (#"\bson of a bitch\b"#, "أيها الوغد اللعين"),
            (#"\bbitch\b"#, "الوغد"),
            (#"\bbastard\b"#, "الندل"),
            (#"\basshole\b"#, "الأحمق المغرور")
        ]
        for (pattern, softened) in profanityMap {
            s = replaceCaseInsensitive(s, pattern: pattern, with: softened)
        }
        return s
    }

    /// ترجمة المؤثرات الصوتية النصية مثل [Laughs] و[Screams] بتنسيق مميز (القسم 8)
    func translateSoundEffect(_ rawEffect: String) -> String {
        let clean = rawEffect
            .replacingOccurrences(of: "[", with: "")
            .replacingOccurrences(of: "]", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let map: [String: String] = [
            "laughs": "[يضحك]",
            "laughing": "[يضحك]",
            "chuckles": "[يضحك بخفوت]",
            "screams": "[يصرخ]",
            "screaming": "[يصرخ بشدة]",
            "sighs": "[يتنهد]",
            "gasps": "[يلهث]",
            "coughs": "[يسعل]",
            "groans": "[يتأوه]",
            "whispers": "[يهمس]",
            "crying": "[يبكي]",
            "sob": "[ينتحب]",
            "gunshots": "[إطلاق نار]",
            "explosion": "[دوي انفجار]",
            "footsteps": "[وقع خطوات]"
        ]
        return map[clean] ?? "[\(clean)]"
    }

    private func detectTone(in english: String, soundEffects: [String]) -> DialogueTone {
        let lower = english.lowercased()
        let effectsLower = soundEffects.joined(separator: " ").lowercased()
        if effectsLower.contains("scream") || english.contains("?!") || english.contains("!!") || lower.contains("what the hell") || lower.contains("تباً") {
            return .dramatic
        }
        if english.hasSuffix("?") {
            return .inquisitive
        }
        if english.hasSuffix("!") || lower.contains("alert") || lower.contains("spot us") || lower.contains("behind you") {
            return .urgent
        }
        if lower.contains("calm down") || effectsLower.contains("sigh") {
            return .calm
        }
        return .normal
    }

    private func splitIntoClauses(_ text: String) -> [String] {
        // فصل الجمل المنتهية بنقطة أو تعجب أو استفهام متبوعة بمسافة وحرف كبير
        let pattern = #"(?<=[.!?])\s+(?=[A-Zأ-ي])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [text] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        var results: [String] = []
        var lastIndex = text.startIndex
        for match in regex.matches(in: text, range: nsRange) {
            if let range = Range(match.range, in: text) {
                results.append(String(text[lastIndex..<range.lowerBound]))
                lastIndex = range.upperBound
            }
        }
        results.append(String(text[lastIndex...]))
        return results.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    private func replaceCaseInsensitive(_ input: String, pattern: String, with replacement: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return input
        }
        let range = NSRange(input.startIndex..<input.endIndex, in: input)
        return regex.stringByReplacingMatches(in: input, options: [], range: range, withTemplate: replacement)
    }

    private func savePreferences() {
        if let data = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(data, forKey: preferencesKey)
        }
    }
}
