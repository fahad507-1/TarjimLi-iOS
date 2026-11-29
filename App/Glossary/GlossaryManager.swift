// SPDX-License-Identifier: AGPL-3.0-only
// GlossaryManager.swift
// ترجم لي (TARJIM LI) - قاموس الأسماء والمصطلحات المخصص وقواعد التعريب الصوتي الخمس

import Foundation

/// تصنيفات قاموس الأسماء والمصطلحات وفق القسم 9 والقسم 10
enum GlossaryCategory: String, Codable, CaseIterable, Identifiable {
    case character = "أسماء الشخصيات"
    case weapon = "أسماء الأسلحة"
    case vehicle = "أسماء المركبات"
    case companyOrBrand = "أسماء الشركات والعلامات"
    case placeOrStreet = "أسماء الأماكن والشوارع"
    case recurringTerm = "المصطلحات المتكررة"
    case userCustom = "أسماء مضافة من المستخدم"

    var id: String { rawValue }

    /// القاعدة المطبقة على هذا التصنيف وفق القسم 9
    var ruleDescriptionArabic: String {
        switch self {
        case .character:
            return "تُكتب بالعربية صوتياً (نقحرة صوتية)"
        case .placeOrStreet:
            return "تبقى باللغة الإنجليزية كما هي دون ترجمة"
        case .companyOrBrand:
            return "تُكتب بالعربية صوتياً ولا يُترجم معناها الحرفي"
        case .weapon, .vehicle:
            return "الأسماء الخاصة تُكتب صوتياً بالعربية، والوصفية يُترجم معناها"
        case .recurringTerm, .userCustom:
            return "تُطبق الصيغة المعتمدة في القاموس"
        }
    }
}

/// عنصر واحد داخل قاموس الأسماء والمصطلحات
struct GlossaryEntry: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    /// الاسم الأصلي بالإنجليزية (مثل Gold Lion أو Arthur Morgan)
    var englishTerm: String
    /// الصيغة المعتمدة بالعربية (أو الإنجليزية للأماكن مثل Saint Denis)
    var arabicOutput: String
    /// الصيغة الافتراضية الأصلية لاستعادتها عند الضغط على «استعادة الاسم الافتراضي»
    var defaultArabicOutput: String
    /// التصنيف
    var category: GlossaryCategory
    /// هل أُضيف تلقائياً عند اكتشاف اسم جديد أثناء اللعب؟
    var isAutoDiscovered: Bool = false
    /// هل هو عنصر افتراضي أساسي في التطبيق؟
    var isBuiltInDefault: Bool = false
    /// تاريخ الإضافة أو التعديل
    var updatedAt: Date = Date()
}

/// تعارض عند استيراد اسم موجود مسبقاً في القاموس (تُعرض رسالة للمستخدم للسؤال قبل استبداله)
struct GlossaryImportConflict: Identifiable, Equatable {
    let id = UUID()
    let existingEntry: GlossaryEntry
    let importedEntry: GlossaryEntry
}

/// محرك النقحرة الصوتية الإنجليزية-العربية التلقائي للأسماء المكتشفة حديثاً
enum PhoneticArabicTransliterator {
    /// يحول أي اسم علم إنجليزي إلى كتابة عربية صوتية دقيقة (مثل Gold Lion -> غولد ليون)
    static func transliterate(_ englishName: String) -> String {
        let words = englishName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
        return words.map { transliterateSingleWord($0) }.joined(separator: " ")
    }

    private static let knownPhoneticWords: [String: String] = [
        "gold": "غولد",
        "lion": "ليون",
        "arthur": "آرثر",
        "morgan": "مورغان",
        "john": "جون",
        "marston": "مارستون",
        "dutch": "داتش",
        "sadie": "سادي",
        "adler": "أدلر",
        "micah": "مايكا",
        "bell": "بيل",
        "hosea": "هوزيا",
        "charles": "تشارلز",
        "franklin": "فرانكلين",
        "michael": "مايكل",
        "trevor": "تريفور",
        "lester": "ليستر",
        "lamar": "لامار",
        "kratos": "كريتوس",
        "atreus": "أتريوس",
        "freya": "فريا",
        "mimir": "ميمير",
        "ellie": "إيلي",
        "joel": "جويل",
        "abby": "آبي",
        "nathan": "ناثان",
        "drake": "دريك",
        "sully": "سالي",
        "aloy": "آلوي",
        "geralt": "جيرالت",
        "ciri": "سيري",
        "yennefer": "ينفر",
        "leon": "ليون",
        "kennedy": "كينيدي",
        "ada": "إيدا",
        "wong": "وونغ",
        "chris": "كريس",
        "redfield": "ريدفيلد",
        "cloud": "كلاود",
        "strife": "سترايف",
        "tifa": "تيفا",
        "sephiroth": "سيفيروث",
        "excalibur": "إكسكاليبر",
        "lancaster": "لانكستر",
        "repeater": "ريبيتر",
        "winchester": "وينشستر",
        "oppressor": "أوبريسور",
        "mk": "إم كي",
        "ii": "٢",
        "nightshark": "نايت شارك",
        "pegasus": "بيغاسوس",
        "arasaka": "أراساكا",
        "militech": "ميليتيك",
        "abstergo": "أبستيرغو",
        "umbrella": "أمبريلا",
        "shinra": "شينرا",
        "wayne": "واين",
        "stark": "ستارك",
        "silverhand": "سيلفرهاند",
        "johnny": "جوني"
    ]

    private static func transliterateSingleWord(_ word: String) -> String {
        let clean = word.trimmingCharacters(in: .punctuationCharacters)
        let lower = clean.lowercased()
        if let exact = knownPhoneticWords[lower] {
            return exact
        }

        // تحويل صوتي مقطعي للكلمات غير المسجلة مسبقاً
        var s = lower
        let digraphs: [(String, String)] = [
            ("tion", "شن"),
            ("sion", "جن"),
            ("sh", "ش"),
            ("ch", "تش"),
            ("th", "ث"),
            ("ph", "ف"),
            ("kh", "خ"),
            ("gh", "غ"),
            ("ck", "ك"),
            ("qu", "كو"),
            ("oo", "و"),
            ("ee", "ي"),
            ("ea", "ي"),
            ("ou", "او"),
            ("ow", "او"),
            ("ai", "اي"),
            ("ay", "اي")
        ]
        for (en, ar) in digraphs {
            s = s.replacingOccurrences(of: en, with: ar)
        }

        var result = ""
        for (idx, ch) in s.enumerated() {
            switch ch {
            case "a": result += (idx == 0 ? "أ" : "ا")
            case "b": result += "ب"
            case "c": result += "ك"
            case "d": result += "د"
            case "e": result += (idx == 0 ? "إي" : "ي")
            case "f": result += "ف"
            case "g": result += "غ"
            case "h": result += "ه"
            case "i": result += (idx == 0 ? "إ" : "ي")
            case "j": result += "ج"
            case "k": result += "ك"
            case "l": result += "ل"
            case "m": result += "م"
            case "n": result += "ن"
            case "o": result += (idx == 0 ? "أو" : "و")
            case "p": result += "ب"
            case "q": result += "ك"
            case "r": result += "ر"
            case "s": result += "س"
            case "t": result += "ت"
            case "u": result += "و"
            case "v": result += "ف"
            case "w": result += "و"
            case "x": result += "كس"
            case "y": result += "ي"
            case "z": result += "ز"
            default: result.append(ch)
            }
        }
        return result.isEmpty ? word : result
    }
}

/// مدير قاموس الأسماء والمصطلحات المخصص داخل تطبيق «ترجم لي»
@MainActor
final class GlossaryManager: ObservableObject {
    static let shared = GlossaryManager()

    @Published private(set) var entries: [GlossaryEntry] = []
    /// قائمة التعارضات المعلقة عند استيراد قاموس يحتوي على أسماء موجودة مسبقاً (للسؤال قبل الاستبدال)
    @Published var pendingImportConflicts: [GlossaryImportConflict] = []
    /// تفعيل الإضافة التلقائية عند اكتشاف اسم علم جديد مناسب أثناء اللعب
    @Published var autoDiscoverNewNames: Bool = true

    private let storageKey = "tarjimli_custom_glossary_entries_v1"

    /// المؤشرات الجغرافية التي تدل على أسماء الأماكن والشوارع والأحياء لتبقى بالإنجليزية (القاعدة 2)
    private let placeIndicators: Set<String> = [
        "saint", "denis", "los", "santos", "vinewood", "hills", "blackwater",
        "strawberry", "valentine", "rhodes", "annesburg", "armadillo", "tumbleweed",
        "liberty", "vice", "city", "street", "st.", "avenue", "ave.", "boulevard",
        "blvd", "road", "rd.", "bayou", "nwa", "port", "docks", "plaza", "station",
        "valley", "canyon", "mount", "mt.", "lake", "river", "island", "county", "district"
    ]

    private init() {
        loadEntries()
    }

    // MARK: - إدارة العناصر (إضافة، تعديل، حذف، استعادة الافتراضي، منع التكرار)

    /// إضافة اسم جديد يدوياً أو تلقائياً مع منع التكرارات
    @discardableResult
    func addOrUpdateEntry(
        englishTerm: String,
        arabicOutput: String,
        category: GlossaryCategory,
        isAutoDiscovered: Bool = false
    ) -> Bool {
        let cleanedEnglish = englishTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedArabic = arabicOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedEnglish.isEmpty, !cleanedArabic.isEmpty else { return false }

        // القاعدة 2: الأماكن والشوارع تبقى بالإنجليزية
        let effectiveOutput = (category == .placeOrStreet) ? cleanedEnglish : cleanedArabic

        // منع التكرارات (فحص غير حساس لحالة الأحرف)
        if let existingIndex = entries.firstIndex(where: { $0.englishTerm.caseInsensitiveCompare(cleanedEnglish) == .orderedSame }) {
            if isAutoDiscovered {
                return false // لا نكتب فوق اسم موجود مسبقاً عند الاكتشاف التلقائي
            }
            entries[existingIndex].arabicOutput = effectiveOutput
            entries[existingIndex].category = category
            entries[existingIndex].updatedAt = Date()
            saveEntries()
            return true
        }

        let newEntry = GlossaryEntry(
            englishTerm: cleanedEnglish,
            arabicOutput: effectiveOutput,
            defaultArabicOutput: effectiveOutput,
            category: category,
            isAutoDiscovered: isAutoDiscovered,
            isBuiltInDefault: false,
            updatedAt: Date()
        )
        entries.insert(newEntry, at: 0)
        saveEntries()
        return true
    }

    /// تعديل اسم موجود في القاموس (أو عند الضغط على الاسم مباشرة أثناء اللعب)
    func updateEntry(id: UUID, newArabicOutput: String, newCategory: GlossaryCategory? = nil) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = newArabicOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let newCategory {
            entries[idx].category = newCategory
        }
        entries[idx].arabicOutput = (entries[idx].category == .placeOrStreet) ? entries[idx].englishTerm : trimmed
        entries[idx].isAutoDiscovered = false
        entries[idx].updatedAt = Date()
        saveEntries()
    }

    /// حذف اسم من القاموس
    func deleteEntry(id: UUID) {
        entries.removeAll { $0.id == id }
        saveEntries()
    }

    /// استعادة الاسم الافتراضي لعنصر تم تعديله
    func restoreDefault(id: UUID) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[idx].arabicOutput = entries[idx].defaultArabicOutput
        entries[idx].updatedAt = Date()
        saveEntries()
    }

    /// استعادة القاموس الافتراضي بالكامل
    func restoreAllDefaults() {
        entries = Self.defaultSeededEntries
        saveEntries()
    }

    // MARK: - الاكتشاف التلقائي للأسماء وتطبيق القواعد الخمس على النصوص

    /// يبحث عن العنصر المطابق للاسم الإنجليزي
    func findEntry(for englishTerm: String) -> GlossaryEntry? {
        let cleaned = englishTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.first { $0.englishTerm.caseInsensitiveCompare(cleaned) == .orderedSame }
    }

    /// يكتشف الأسماء الجديدة في الجملة الإنجليزية ويضيفها تلقائياً وفق القواعد الخمس
    func inspectAndAutoRegisterProperNouns(in englishSentence: String, detectedSpeaker: String?) {
        guard autoDiscoverNewNames else { return }

        if let speaker = detectedSpeaker?.trimmingCharacters(in: .whitespacesAndNewlines),
           !speaker.isEmpty,
           findEntry(for: speaker) == nil {
            let phonetic = PhoneticArabicTransliterator.transliterate(speaker)
            addOrUpdateEntry(
                englishTerm: speaker,
                arabicOutput: phonetic,
                category: .character,
                isAutoDiscovered: true
            )
        }

        // فحص الأسماء المركبة التي تبدأ بحروف كبيرة في وسط الجملة
        let tokens = englishSentence.components(separatedBy: .whitespaces)
        guard tokens.count >= 2 else { return }

        let commonSentenceStarters: Set<String> = [
            "the", "a", "an", "we", "you", "they", "he", "she", "it", "i",
            "right", "turn", "meet", "press", "hold", "mission", "objective",
            "weapon", "vehicle", "alert", "new", "message", "phone", "calm", "damn", "that's"
        ]

        var idx = 1
        while idx < tokens.count {
            let word = tokens[idx].trimmingCharacters(in: .punctuationCharacters)
            if let firstChar = word.first,
               firstChar.isUppercase,
               word.count >= 3,
               !commonSentenceStarters.contains(word.lowercased()) {
                var phraseWords = [word]
                var nextIdx = idx + 1
                while nextIdx < tokens.count {
                    let nextWord = tokens[nextIdx].trimmingCharacters(in: .punctuationCharacters)
                    if let nf = nextWord.first, nf.isUppercase, nextWord.count >= 2 {
                        phraseWords.append(nextWord)
                        nextIdx += 1
                    } else {
                        break
                    }
                }
                let candidate = phraseWords.joined(separator: " ")
                if findEntry(for: candidate) == nil {
                    let lowerWords = phraseWords.map { $0.lowercased() }
                    if lowerWords.contains(where: { placeIndicators.contains($0) }) {
                        // القاعدة 2: أسماء الأماكن والشوارع والأحياء تبقى بالإنجليزية
                        addOrUpdateEntry(
                            englishTerm: candidate,
                            arabicOutput: candidate,
                            category: .placeOrStreet,
                            isAutoDiscovered: true
                        )
                    } else {
                        // القاعدة 1 و3 و4: تعريب صوتي
                        let phonetic = PhoneticArabicTransliterator.transliterate(candidate)
                        addOrUpdateEntry(
                            englishTerm: candidate,
                            arabicOutput: phonetic,
                            category: .character,
                            isAutoDiscovered: true
                        )
                    }
                }
                idx = nextIdx
            } else {
                idx += 1
            }
        }
    }

    // MARK: - تصدير واستيراد القاموس (مع السؤال قبل استبدال أي اسم موجود)

    func exportGlossaryJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(entries)
    }

    /// استيراد قاموس من ملف JSON: يضيف الأسماء الجديدة فوراً، ويضع الأسماء الموجودة في قائمة تأكيد الاستبدال
    func importGlossaryJSON(_ data: Data) throws -> (addedCount: Int, conflictCount: Int) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let importedList = try decoder.decode([GlossaryEntry].self, from: data)

        var added = 0
        var conflicts: [GlossaryImportConflict] = []

        for item in importedList {
            let cleanEn = item.englishTerm.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanEn.isEmpty else { continue }
            if let existing = findEntry(for: cleanEn) {
                if existing.arabicOutput != item.arabicOutput || existing.category != item.category {
                    conflicts.append(GlossaryImportConflict(existingEntry: existing, importedEntry: item))
                }
            } else {
                entries.append(item)
                added += 1
            }
        }

        if added > 0 {
            saveEntries()
        }
        pendingImportConflicts = conflicts
        return (added, conflicts.count)
    }

    /// قبول استبدال اسم متعارض بعد موافقة المستخدم
    func resolveImportConflict(_ conflict: GlossaryImportConflict, replaceExisting: Bool) {
        if replaceExisting,
           let idx = entries.firstIndex(where: { $0.id == conflict.existingEntry.id }) {
            entries[idx].arabicOutput = conflict.importedEntry.arabicOutput
            entries[idx].category = conflict.importedEntry.category
            entries[idx].updatedAt = Date()
            saveEntries()
        }
        pendingImportConflicts.removeAll { $0.id == conflict.id }
    }

    /// حسم جميع التعارضات دفعة واحدة بناءً على قرار المستخدم
    func resolveAllImportConflicts(replaceAll: Bool) {
        if replaceAll {
            for conflict in pendingImportConflicts {
                if let idx = entries.firstIndex(where: { $0.id == conflict.existingEntry.id }) {
                    entries[idx].arabicOutput = conflict.importedEntry.arabicOutput
                    entries[idx].category = conflict.importedEntry.category
                    entries[idx].updatedAt = Date()
                }
            }
            saveEntries()
        }
        pendingImportConflicts.removeAll()
    }

    // MARK: - الحفظ والتحميل المحلي

    private func loadEntries() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([GlossaryEntry].self, from: data),
           !decoded.isEmpty {
            self.entries = decoded
        } else {
            self.entries = Self.defaultSeededEntries
            saveEntries()
        }
    }

    private func saveEntries() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    // MARK: - البيانات الأساسية المسبقة (تطبق القواعد الخمس بدقة، بما فيها مثال Gold Lion -> غولد ليون)

    static let defaultSeededEntries: [GlossaryEntry] = [
        // القاعدة 3: أسماء الشركات والعلامات التجارية تُكتب بالعربية صوتياً ولا يُترجم معناها
        GlossaryEntry(englishTerm: "Gold Lion", arabicOutput: "غولد ليون", defaultArabicOutput: "غولد ليون", category: .companyOrBrand, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Arasaka", arabicOutput: "أراساكا", defaultArabicOutput: "أراساكا", category: .companyOrBrand, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Abstergo", arabicOutput: "أبستيرغو", defaultArabicOutput: "أبستيرغو", category: .companyOrBrand, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Umbrella Corp", arabicOutput: "أمبريلا كورب", defaultArabicOutput: "أمبريلا كورب", category: .companyOrBrand, isBuiltInDefault: true),

        // القاعدة 1: أسماء الشخصيات تُكتب بالعربية صوتياً
        GlossaryEntry(englishTerm: "Arthur Morgan", arabicOutput: "آرثر مورغان", defaultArabicOutput: "آرثر مورغان", category: .character, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "John Marston", arabicOutput: "جون مارستون", defaultArabicOutput: "جون مارستون", category: .character, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Dutch", arabicOutput: "داتش", defaultArabicOutput: "داتش", category: .character, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Sadie Adler", arabicOutput: "سادي أدلر", defaultArabicOutput: "سادي أدلر", category: .character, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Franklin", arabicOutput: "فرانكلين", defaultArabicOutput: "فرانكلين", category: .character, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Lester", arabicOutput: "ليستر", defaultArabicOutput: "ليستر", category: .character, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Kratos", arabicOutput: "كريتوس", defaultArabicOutput: "كريتوس", category: .character, isBuiltInDefault: true),

        // القاعدة 2: أسماء الأماكن والشوارع والأحياء تبقى باللغة الإنجليزية
        GlossaryEntry(englishTerm: "Saint Denis", arabicOutput: "Saint Denis", defaultArabicOutput: "Saint Denis", category: .placeOrStreet, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Bayou Nwa", arabicOutput: "Bayou Nwa", defaultArabicOutput: "Bayou Nwa", category: .placeOrStreet, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Los Santos", arabicOutput: "Los Santos", defaultArabicOutput: "Los Santos", category: .placeOrStreet, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Vinewood Hills", arabicOutput: "Vinewood Hills", defaultArabicOutput: "Vinewood Hills", category: .placeOrStreet, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Blackwater", arabicOutput: "Blackwater", defaultArabicOutput: "Blackwater", category: .placeOrStreet, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Strawberry", arabicOutput: "Strawberry", defaultArabicOutput: "Strawberry", category: .placeOrStreet, isBuiltInDefault: true),

        // القاعدة 4: الأسماء الخيالية والأسلحة والمركبات ذات الأسماء الخاصة تُكتب صوتياً بالعربية
        GlossaryEntry(englishTerm: "Excalibur", arabicOutput: "إكسكاليبر", defaultArabicOutput: "إكسكاليبر", category: .weapon, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Lancaster Repeater", arabicOutput: "لانكستر ريبيتر", defaultArabicOutput: "لانكستر ريبيتر", category: .weapon, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Oppressor Mk II", arabicOutput: "أوبريسور إم كي ٢", defaultArabicOutput: "أوبريسور إم كي ٢", category: .vehicle, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Nightshark", arabicOutput: "نايت شارك", defaultArabicOutput: "نايت شارك", category: .vehicle, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Pegasus Swift", arabicOutput: "بيغاسوس سويفت", defaultArabicOutput: "بيغاسوس سويفت", category: .vehicle, isBuiltInDefault: true),

        // القاعدة 5: الأسماء الوصفية العادية والمصطلحات المتكررة يُترجم معناها
        GlossaryEntry(englishTerm: "Heavy Sniper Rifle", arabicOutput: "بندقية قنص ثقيلة", defaultArabicOutput: "بندقية قنص ثقيلة", category: .recurringTerm, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Tactical Carbine Rifle", arabicOutput: "بندقية كاربين تكتيكية", defaultArabicOutput: "بندقية كاربين تكتيكية", category: .recurringTerm, isBuiltInDefault: true),
        GlossaryEntry(englishTerm: "Heavy Armor", arabicOutput: "درع ثقيل", defaultArabicOutput: "درع ثقيل", category: .recurringTerm, isBuiltInDefault: true)
    ]
}
