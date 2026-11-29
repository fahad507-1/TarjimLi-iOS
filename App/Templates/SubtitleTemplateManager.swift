// SPDX-License-Identifier: AGPL-3.0-only
// SubtitleTemplateManager.swift
// ترجم لي (TARJIM LI) - نظام أوضاع العرض الثلاثة ومحرر مظهر الترجمة والقوالب المتقدمة (القسم 5 والقسم 12)

import Foundation
import SwiftUI
import CoreText
import UIKit

/// أوضاع العرض الثلاثة داخل جلسة اللعب (القسم 5)
/// شرط إلزامي: لا يُحفظ آخر وضع استُخدم؛ عند فتح التطبيق يكون الوضع الافتراضي دائماً هو «الوضع العادي»
enum StreamDisplayMode: String, Codable, CaseIterable, Identifiable {
    case normalSplit = "الوضع العادي"
    case fullScreenGame = "ملء شاشة اللعبة"
    case fullScreenDialogueOnly = "ملء شاشة الحوارات"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .normalSplit:
            return "rectangle.split.1x2.fill"
        case .fullScreenGame:
            return "arrow.up.left.and.arrow.down.right.rectangle.fill"
        case .fullScreenDialogueOnly:
            return "text.bubble.fill"
        }
    }

    var descriptionArabic: String {
        switch self {
        case .normalSplit:
            return "صورة اللعبة في الأعلى ومساحة ترجمة سوداء ثابتة ومستقلة في الأسفل"
        case .fullScreenGame:
            return "صورة اللعبة بكامل الشاشة مع ترجمة الحوارات والمهمات والأسلحة والقوائم في مواقعها"
        case .fullScreenDialogueOnly:
            return "شاشة سوداء بالكامل تعرض الحوار العربي فقط دون أي عناصر مشتتة"
        }
    }
}

/// أوزان الخطوط المدعومة في محرر القوالب
enum TemplateFontWeight: String, Codable, CaseIterable, Identifiable {
    case light = "خفيف"
    case regular = "عادي"
    case medium = "متوسط"
    case semibold = "شبه عريض"
    case bold = "عريض"
    case heavy = "داكن جداً"

    var id: String { rawValue }

    var swiftUIWeight: Font.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }
}

/// خامات خلفية مربع الترجمة (Textures)
enum BackgroundTextureStyle: String, Codable, CaseIterable, Identifiable {
    case solid = "لون صافي بدون خامة"
    case cinemaGrain = "خامة سينمائية ناعمة"
    case carbonMatte = "ألياف كربون داكنة"
    case velvetGlow = "مخمل ليلي متدرج"
    case goldMesh = "نقش ذهبي فاخر"
    case customUserImage = "صورة مخصصة من المستخدم"

    var id: String { rawValue }
}

/// موضع اسم الشخصية بالنسبة للحوار
enum SpeakerNamePlacement: String, Codable, CaseIterable, Identifiable {
    case aboveRight = "أعلى اليمين"
    case aboveCenter = "أعلى المنتصف"
    case aboveLeft = "أعلى اليسار"
    case inlineRight = "بجانب بداية الحوار"

    var id: String { rawValue }
}

/// لون قابل للتخزين بصيغة RGBA Hex
struct CodableRGBA: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double = 1.0

    var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(_ color: Color) {
        let ui = UIColor(color)
        var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.red = Double(r)
        self.green = Double(g)
        self.blue = Double(b)
        self.alpha = Double(a)
    }

    static let pureWhite = CodableRGBA(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    static let pureBlack = CodableRGBA(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
    static let cinemaGold = CodableRGBA(red: 0.96, green: 0.78, blue: 0.26, alpha: 1.0)
    static let gamingCyan = CodableRGBA(red: 0.22, green: 0.86, blue: 0.98, alpha: 1.0)
    static let softSilver = CodableRGBA(red: 0.88, green: 0.90, blue: 0.94, alpha: 1.0)
    static let emeraldAccent = CodableRGBA(red: 0.20, green: 0.88, blue: 0.58, alpha: 1.0)
}

/// تخصيص اسم الشخصية بشكل مستقل تماماً عن الحوار (القسم 12)
struct SpeakerBadgeStyle: Codable, Equatable {
    var showSpeakerName: Bool = true
    var fontFamilyName: String = "SF Arabic"
    var fontSize: Double = 16.0
    var fontWeight: TemplateFontWeight = .bold
    var textColor: CodableRGBA = .cinemaGold
    var backgroundColor: CodableRGBA = CodableRGBA(red: 0.14, green: 0.12, blue: 0.05, alpha: 0.85)
    var backgroundOpacity: Double = 0.85
    var cornerRadius: Double = 8.0
    var shadowRadius: Double = 4.0
    var shadowColor: CodableRGBA = CodableRGBA(red: 0, green: 0, blue: 0, alpha: 0.9)
    var strokeWidth: Double = 1.0
    var strokeColor: CodableRGBA = CodableRGBA(red: 0.96, green: 0.78, blue: 0.26, alpha: 0.45)
    var placement: SpeakerNamePlacement = .aboveRight
    var isRTL: Bool = true
    var iconSystemName: String = "person.crop.circle.fill"
}

/// النموذج الكامل لقالب مظهر الترجمة المتقدم (القسم 12)
struct SubtitleStyleTemplate: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var nameArabic: String
    var categoryTag: String

    // 1. الخطوط
    var fontFamilyName: String = "SF Arabic"
    var fontSize: Double = 21.0
    var fontWeight: TemplateFontWeight = .semibold
    var letterSpacing: Double = 0.0
    var lineSpacing: Double = 6.0

    // 2. الألوان والتأثيرات
    var textColor: CodableRGBA = .pureWhite
    var useTextGradient: Bool = false
    var secondaryGradientColor: CodableRGBA = .cinemaGold
    var textOpacity: Double = 1.0
    var shadowColor: CodableRGBA = CodableRGBA(red: 0, green: 0, blue: 0, alpha: 0.92)
    var shadowRadius: Double = 5.0
    var shadowOffsetX: Double = 0.0
    var shadowOffsetY: Double = 2.0
    var strokeWidth: Double = 1.2
    var strokeColor: CodableRGBA = CodableRGBA(red: 0, green: 0, blue: 0, alpha: 0.95)
    var glowRadius: Double = 0.0
    var glowColor: CodableRGBA = .cinemaGold
    var depth3DOffset: Double = 0.0

    // 3. الخلفية والخامات والمسافات
    var backgroundColor: CodableRGBA = CodableRGBA(red: 0.06, green: 0.06, blue: 0.08, alpha: 1.0)
    var backgroundOpacity: Double = 0.78
    var backgroundCornerRadius: Double = 14.0
    var horizontalPadding: Double = 18.0
    var verticalPadding: Double = 12.0
    var outerMarginHorizontal: Double = 16.0
    var outerMarginVertical: Double = 14.0
    var textureStyle: BackgroundTextureStyle = .solid
    var customBackgroundImageData: Data?

    // 4. تخصيص اسم الشخصية المستقل
    var speakerStyle: SpeakerBadgeStyle = SpeakerBadgeStyle()

    // 5. موضع الترجمة القابل للسحب والاتجاه
    /// الإحداثيات النسبية في المعاينة (0.5, 0.85 = منتصف أسفل الشاشة)
    var normalizedOffsetX: Double = 0.0
    var normalizedOffsetY: Double = 0.0
    var textAlignmentRTL: Bool = true

    // 6. الحماية والقفل بـ Face ID
    var isBuiltInPrimaryProtected: Bool = false
    var isProtectedFromAccidentalEdits: Bool = false
    var isLockedWithFaceID: Bool = false
    var isDefaultTemplate: Bool = false
}

/// خط عربي متاح في محرر القوالب (الخطوط المضمنة + خطوط النظام + الخطوط المستوردة من المستخدم مثل خط ثمانية)
struct ArabicFontOption: Identifiable, Equatable {
    var id: String { postScriptName }
    var displayNameArabic: String
    var postScriptName: String
    var licenseNote: String
    var isUserImported: Bool
}

/// مدير أوضاع العرض الثلاثة ومحرر القوالب المتقدم
@MainActor
final class SubtitleTemplateManager: ObservableObject {
    static let shared = SubtitleTemplateManager()

    /// الوضع الحالي أثناء اللعب — يبدأ دائماً بـ «الوضع العادي» عند فتح التطبيق ولا يُحفظ آخر وضع استُخدم (شرط القسم 5)
    @Published var currentDisplayMode: StreamDisplayMode = .normalSplit

    /// القوالب الجاهزة والمخصصة
    @Published private(set) var templates: [SubtitleStyleTemplate] = []
    /// إعدادات المظهر المستقلة المحفوظة لكل وضع من أوضاع العرض الثلاثة
    @Published private(set) var modeIndependentStyles: [String: SubtitleStyleTemplate] = [:]

    /// الخطوط العربية المتوفرة في المحرر
    @Published private(set) var availableFonts: [ArabicFontOption] = []

    /// مكدس التراجع والإعادة (Undo / Redo) داخل محرر القوالب
    @Published private(set) var undoStack: [SubtitleStyleTemplate] = []
    @Published private(set) var redoStack: [SubtitleStyleTemplate] = []

    private let templatesKey = "tarjimli_subtitle_templates_v1"
    private let modeStylesKey = "tarjimli_mode_independent_styles_v1"
    private let importedFontsKey = "tarjimli_user_imported_fonts_v1"

    private init() {
        // الوضع الافتراضي عند فتح التطبيق هو الوضع العادي دائماً
        self.currentDisplayMode = .normalSplit
        loadAvailableFonts()
        loadTemplatesAndModeStyles()
    }

    // MARK: - الحصول على مظهر الوضع الحالي المستقل

    func activeStyle(for mode: StreamDisplayMode? = nil) -> SubtitleStyleTemplate {
        let targetMode = mode ?? currentDisplayMode
        if let saved = modeIndependentStyles[targetMode.rawValue] {
            return saved
        }
        return templates.first(where: \.isDefaultTemplate) ?? Self.cinematicPreset
    }

    /// تحديث مظهر وضع معين بشكل مستقل وحفظه تلقائياً
    func updateStyle(_ style: SubtitleStyleTemplate, for mode: StreamDisplayMode, recordUndo: Bool = true) {
        if recordUndo, let current = modeIndependentStyles[mode.rawValue] {
            undoStack.append(current)
            if undoStack.count > 30 { undoStack.removeFirst() }
            redoStack.removeAll()
        }
        modeIndependentStyles[mode.rawValue] = style
        saveAll()
    }

    /// تطبيق القالب المعدل على جميع أوضاع العرض الثلاثة (بعد تأكيد المستخدم كما يطلب القسم 12)
    func applyStyleToAllDisplayModes(_ style: SubtitleStyleTemplate) {
        for mode in StreamDisplayMode.allCases {
            modeIndependentStyles[mode.rawValue] = style
        }
        saveAll()
    }

    // MARK: - التراجع والإعادة (Undo / Redo)

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    func undo(for mode: StreamDisplayMode) -> SubtitleStyleTemplate? {
        guard let previous = undoStack.popLast() else { return nil }
        if let current = modeIndependentStyles[mode.rawValue] {
            redoStack.append(current)
        }
        modeIndependentStyles[mode.rawValue] = previous
        saveAll()
        return previous
    }

    func redo(for mode: StreamDisplayMode) -> SubtitleStyleTemplate? {
        guard let next = redoStack.popLast() else { return nil }
        if let current = modeIndependentStyles[mode.rawValue] {
            undoStack.append(current)
        }
        modeIndependentStyles[mode.rawValue] = next
        saveAll()
        return next
    }

    // MARK: - إدارة القوالب (إنشاء، حفظ، تعديل، نسخ، حذف، استعادة، تحديد افتراضي، قفل بـ Face ID)

    func createNewTemplate(name: String, baseOn existing: SubtitleStyleTemplate? = nil) -> SubtitleStyleTemplate {
        var fresh = existing ?? activeStyle()
        fresh.id = UUID()
        fresh.nameArabic = name.trimmingCharacters(in: .whitespaces).isEmpty ? "قالب مخصص جديد" : name
        fresh.categoryTag = "مخصص"
        fresh.isBuiltInPrimaryProtected = false
        fresh.isProtectedFromAccidentalEdits = false
        fresh.isLockedWithFaceID = false
        fresh.isDefaultTemplate = false
        templates.append(fresh)
        saveAll()
        return fresh
    }

    func saveOrUpdateTemplate(_ template: SubtitleStyleTemplate) -> (success: Bool, messageArabic: String) {
        if let idx = templates.firstIndex(where: { $0.id == template.id }) {
            if templates[idx].isBuiltInPrimaryProtected || templates[idx].isProtectedFromAccidentalEdits {
                return (false, "هذا القالب محمي من التعديل غير المقصود. يمكنك نسخه كقالب جديد أو إلغاء قفل الحماية أولاً.")
            }
            templates[idx] = template
        } else {
            templates.append(template)
        }
        modeIndependentStyles[currentDisplayMode.rawValue] = template
        saveAll()
        return (true, "تم حفظ القالب «\(template.nameArabic)» بنجاح.")
    }

    func duplicateTemplate(_ template: SubtitleStyleTemplate) -> SubtitleStyleTemplate {
        var copy = template
        copy.id = UUID()
        copy.nameArabic = "\(template.nameArabic) (نسخة)"
        copy.categoryTag = "مخصص"
        copy.isBuiltInPrimaryProtected = false
        copy.isProtectedFromAccidentalEdits = false
        copy.isLockedWithFaceID = false
        copy.isDefaultTemplate = false
        templates.append(copy)
        saveAll()
        return copy
    }

    func deleteTemplate(id: UUID) -> (success: Bool, messageArabic: String) {
        guard let idx = templates.firstIndex(where: { $0.id == id }) else {
            return (false, "القالب غير موجود.")
        }
        if templates[idx].isBuiltInPrimaryProtected {
            return (false, "لا يمكن حذف القالب الأساسي المحمي. يمكنك استعادته أو إنشاء قالب مخصص.")
        }
        if templates[idx].isProtectedFromAccidentalEdits {
            return (false, "هذا القالب محمي ضد الحذف. يرجى إيقاف الحماية أولاً.")
        }
        let wasDefault = templates[idx].isDefaultTemplate
        templates.remove(at: idx)
        if wasDefault, !templates.isEmpty {
            templates[0].isDefaultTemplate = true
        }
        saveAll()
        return (true, "تم حذف القالب بنجاح.")
    }

    func setDefaultTemplate(id: UUID) {
        for idx in templates.indices {
            templates[idx].isDefaultTemplate = (templates[idx].id == id)
        }
        if let chosen = templates.first(where: { $0.id == id }) {
            modeIndependentStyles[currentDisplayMode.rawValue] = chosen
        }
        saveAll()
    }

    func toggleProtection(id: UUID) {
        guard let idx = templates.firstIndex(where: { $0.id == id }) else { return }
        templates[idx].isProtectedFromAccidentalEdits.toggle()
        saveAll()
    }

    func toggleFaceIDLock(id: UUID) async -> (success: Bool, messageArabic: String) {
        guard let idx = templates.firstIndex(where: { $0.id == id }) else {
            return (false, "القالب غير موجود.")
        }
        let auth = await BiometricAuthService.shared.authenticate(
            reason: "يرجى التحقق عبر Face ID لتغيير حالة قفل القالب «\(templates[idx].nameArabic)»"
        )
        guard auth.success else {
            return (false, auth.errorMessage ?? "فشل التحقق عبر Face ID.")
        }
        templates[idx].isLockedWithFaceID.toggle()
        saveAll()
        let locked = templates[idx].isLockedWithFaceID
        return (true, locked ? "تم قفل القالب بـ Face ID بنجاح." : "تم فتح قفل Face ID عن القالب.")
    }

    /// استعادة القالب الافتراضي الأصلي
    func restoreBuiltInDefaults() {
        templates = Self.builtInPresets
        modeIndependentStyles = [
            StreamDisplayMode.normalSplit.rawValue: Self.cinematicPreset,
            StreamDisplayMode.fullScreenGame.rawValue: Self.gamingPreset,
            StreamDisplayMode.fullScreenDialogueOnly.rawValue: Self.minimalPreset
        ]
        undoStack.removeAll()
        redoStack.removeAll()
        saveAll()
    }

    // MARK: - توليد تصميم عشوائي متناسق (Random Design Generator)

    func generateRandomDesign(basedOn current: SubtitleStyleTemplate) -> SubtitleStyleTemplate {
        var randomStyle = current
        let fonts = availableFonts.map(\.postScriptName)
        randomStyle.fontFamilyName = fonts.randomElement() ?? "SF Arabic"
        randomStyle.fontSize = Double(Int.random(in: 18...26))
        randomStyle.fontWeight = TemplateFontWeight.allCases.randomElement() ?? .bold

        let palettes: [(text: CodableRGBA, speaker: CodableRGBA, bg: CodableRGBA, glow: CodableRGBA)] = [
            (.pureWhite, .cinemaGold, CodableRGBA(red: 0.05, green: 0.05, blue: 0.07, alpha: 1), .cinemaGold),
            (.pureWhite, .gamingCyan, CodableRGBA(red: 0.03, green: 0.09, blue: 0.14, alpha: 1), .gamingCyan),
            (.cinemaGold, .emeraldAccent, CodableRGBA(red: 0.08, green: 0.06, blue: 0.03, alpha: 1), .cinemaGold),
            (.softSilver, .pureWhite, CodableRGBA(red: 0.09, green: 0.04, blue: 0.12, alpha: 1), .gamingCyan)
        ]
        if let chosen = palettes.randomElement() {
            randomStyle.textColor = chosen.text
            randomStyle.speakerStyle.textColor = chosen.speaker
            randomStyle.backgroundColor = chosen.bg
            randomStyle.glowColor = chosen.glow
        }
        randomStyle.useTextGradient = Bool.random()
        randomStyle.secondaryGradientColor = .cinemaGold
        randomStyle.backgroundOpacity = Double.random(in: 0.65...0.92)
        randomStyle.backgroundCornerRadius = Double(Int.random(in: 8...22))
        randomStyle.shadowRadius = Double(Int.random(in: 3...9))
        randomStyle.strokeWidth = Double.random(in: 0.5...2.2)
        randomStyle.glowRadius = Bool.random() ? Double(Int.random(in: 3...8)) : 0.0
        randomStyle.textureStyle = BackgroundTextureStyle.allCases.filter { $0 != .customUserImage }.randomElement() ?? .solid
        return randomStyle
    }

    // MARK: - استيراد خط عربي آمن من ملفات المستخدم (بما في ذلك خط ثمانية من font.thmanyah.com)

    func importUserFontSafely(from fileURL: URL) -> (success: Bool, messageArabic: String, fontName: String?) {
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }

        let ext = fileURL.pathExtension.lowercased()
        guard ["ttf", "otf"].contains(ext) else {
            return (false, "صيغة الملف غير مدعومة. يرجى اختيار ملف خط بصيغة .ttf أو .otf فقط.", nil)
        }

        guard let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return (false, "تعذر الوصول إلى مجلد الخطوط الآمن داخل التطبيق.", nil)
        }
        let fontsDir = docsDir.appendingPathComponent("UserFonts", isDirectory: true)
        try? FileManager.default.createDirectory(at: fontsDir, withIntermediateDirectories: true)

        let destinationURL = fontsDir.appendingPathComponent(fileURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try? FileManager.default.removeItem(at: destinationURL)
        }

        do {
            let fontData = try Data(contentsOf: fileURL)
            // التحقق الأمني من حجم الملف (لا يتجاوز 15MB لمنع الملفات الضارة)
            guard fontData.count > 1024 && fontData.count < 15 * 1024 * 1024 else {
                return (false, "حجم ملف الخط غير صالح أو يتجاوز الحد الآمن.", nil)
            }
            try fontData.write(to: destinationURL, options: .atomic)

            var cfError: Unmanaged<CFError>?
            let registered = CTFontManagerRegisterFontsForURL(destinationURL as CFURL, .process, &cfError)
            guard registered || cfError == nil else {
                return (false, "تعذر تسجيل ملف الخط في النظام. تأكد من سلامة ملف الخط.", nil)
            }

            let postScriptName: String
            if let descriptors = CTFontManagerCreateFontDescriptorsFromURL(destinationURL as CFURL) as? [CTFontDescriptor],
               let firstDesc = descriptors.first,
               let psName = CTFontDescriptorCopyAttribute(firstDesc, kCTFontNameAttribute) as? String {
                postScriptName = psName
            } else {
                postScriptName = destinationURL.deletingPathExtension().lastPathComponent
            }

            let displayTitle = postScriptName.lowercased().contains("thmanyah")
                ? "خط ثمانية (\(postScriptName))"
                : "خط مستورد (\(postScriptName))"

            let newOption = ArabicFontOption(
                displayNameArabic: displayTitle,
                postScriptName: postScriptName,
                licenseNote: "مستورد محلياً من ملفات المستخدم",
                isUserImported: true
            )
            if !availableFonts.contains(where: { $0.postScriptName == postScriptName }) {
                availableFonts.append(newOption)
            }
            saveImportedFontPath(destinationURL.lastPathComponent, postScriptName: postScriptName)
            return (true, "تم استيراد وتفعيل الخط «\(displayTitle)» بنجاح وأصبح متاحاً في قائمة الخطوط.", postScriptName)
        } catch {
            return (false, "فشل استيراد ملف الخط: \(error.localizedDescription)", nil)
        }
    }

    private func loadAvailableFonts() {
        var list: [ArabicFontOption] = [
            ArabicFontOption(displayNameArabic: "خط النظام الحديث (SF Arabic)", postScriptName: "SF Arabic", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط الجيزة الكلاسيكي (Geeza Pro)", postScriptName: "GeezaPro", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط دمشق الواضح (Damascus)", postScriptName: "Damascus", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط النيل السينمائي (Al Nile)", postScriptName: "AlNile", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط بيروت العريض (Beirut)", postScriptName: "Beirut", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط بغداد التراثي (Baghdad)", postScriptName: "Baghdad", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط فرح الفني (Farah)", postScriptName: "Farah", licenseNote: "خط نظام iOS الأصلي", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط القاهرة للألعاب (Cairo - OFL)", postScriptName: "Cairo-Bold", licenseNote: "رخصة الخطوط المفتوحة SIL OFL 1.1", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط تجول العصري (Tajawal - OFL)", postScriptName: "Tajawal-Medium", licenseNote: "رخصة الخطوط المفتوحة SIL OFL 1.1", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط أميري الأدبي (Amiri - OFL)", postScriptName: "Amiri-Regular", licenseNote: "رخصة الخطوط المفتوحة SIL OFL 1.1", isUserImported: false),
            ArabicFontOption(displayNameArabic: "خط ثمانية سانس (Thmanyah Sans - عند استيراده)", postScriptName: "Thmanyahsans1.2-Regular", licenseNote: "يُستورد من font.thmanyah.com التزاماً برخصة ثمانية", isUserImported: true)
        ]

        // إعادة تسجيل أي خطوط استوردها المستخدم سابقاً
        if let savedMap = UserDefaults.standard.dictionary(forKey: importedFontsKey) as? [String: String],
           let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let fontsDir = docsDir.appendingPathComponent("UserFonts", isDirectory: true)
            for (psName, fileName) in savedMap {
                let url = fontsDir.appendingPathComponent(fileName)
                if FileManager.default.fileExists(atPath: url.path) {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                    if !list.contains(where: { $0.postScriptName == psName }) {
                        list.append(ArabicFontOption(
                            displayNameArabic: "خط مستورد (\(psName))",
                            postScriptName: psName,
                            licenseNote: "مستورد محلياً من ملفات المستخدم",
                            isUserImported: true
                        ))
                    }
                }
            }
        }
        availableFonts = list
    }

    private func saveImportedFontPath(_ fileName: String, postScriptName: String) {
        var map = (UserDefaults.standard.dictionary(forKey: importedFontsKey) as? [String: String]) ?? [:]
        map[postScriptName] = fileName
        UserDefaults.standard.set(map, forKey: importedFontsKey)
    }

    private func loadTemplatesAndModeStyles() {
        if let data = UserDefaults.standard.data(forKey: templatesKey),
           let decoded = try? JSONDecoder().decode([SubtitleStyleTemplate].self, from: data),
           !decoded.isEmpty {
            templates = decoded
        } else {
            templates = Self.builtInPresets
        }

        if let modeData = UserDefaults.standard.data(forKey: modeStylesKey),
           let decodedModes = try? JSONDecoder().decode([String: SubtitleStyleTemplate].self, from: modeData),
           !decodedModes.isEmpty {
            modeIndependentStyles = decodedModes
        } else {
            modeIndependentStyles = [
                StreamDisplayMode.normalSplit.rawValue: Self.cinematicPreset,
                StreamDisplayMode.fullScreenGame.rawValue: Self.gamingPreset,
                StreamDisplayMode.fullScreenDialogueOnly.rawValue: Self.minimalPreset
            ]
        }
    }

    private func saveAll() {
        if let data = try? JSONEncoder().encode(templates) {
            UserDefaults.standard.set(data, forKey: templatesKey)
        }
        if let modeData = try? JSONEncoder().encode(modeIndependentStyles) {
            UserDefaults.standard.set(modeData, forKey: modeStylesKey)
        }
    }

    // MARK: - القوالب الجاهزة الأربعة (سينمائي، ألعاب، بسيط، كلاسيكي)

    static let cinematicPreset: SubtitleStyleTemplate = {
        var t = SubtitleStyleTemplate(
            nameArabic: "سينمائي (القالب الأساسي)",
            categoryTag: "سينمائي"
        )
        t.fontFamilyName = "SF Arabic"
        t.fontSize = 21.0
        t.fontWeight = .semibold
        t.textColor = .pureWhite
        t.shadowRadius = 6.0
        t.strokeWidth = 1.4
        t.backgroundOpacity = 0.72
        t.backgroundCornerRadius = 14.0
        t.textureStyle = .cinemaGrain
        t.speakerStyle.textColor = .cinemaGold
        t.speakerStyle.iconSystemName = "film.fill"
        t.isBuiltInPrimaryProtected = true
        t.isProtectedFromAccidentalEdits = true
        t.isDefaultTemplate = true
        return t
    }()

    static let gamingPreset: SubtitleStyleTemplate = {
        var t = SubtitleStyleTemplate(
            nameArabic: "ألعاب (Gaming HUD)",
            categoryTag: "ألعاب"
        )
        t.fontFamilyName = "SF Arabic"
        t.fontSize = 20.0
        t.fontWeight = .bold
        t.textColor = .pureWhite
        t.useTextGradient = true
        t.secondaryGradientColor = .gamingCyan
        t.glowRadius = 4.0
        t.glowColor = .gamingCyan
        t.backgroundColor = CodableRGBA(red: 0.04, green: 0.08, blue: 0.13, alpha: 1.0)
        t.backgroundOpacity = 0.84
        t.backgroundCornerRadius = 12.0
        t.textureStyle = .carbonMatte
        t.speakerStyle.textColor = .gamingCyan
        t.speakerStyle.iconSystemName = "gamecontroller.fill"
        return t
    }()

    static let minimalPreset: SubtitleStyleTemplate = {
        var t = SubtitleStyleTemplate(
            nameArabic: "بسيط (Minimal Pure)",
            categoryTag: "بسيط"
        )
        t.fontFamilyName = "Damascus"
        t.fontSize = 22.0
        t.fontWeight = .medium
        t.textColor = .pureWhite
        t.backgroundOpacity = 0.45
        t.backgroundCornerRadius = 10.0
        t.strokeWidth = 0.8
        t.shadowRadius = 3.0
        t.textureStyle = .solid
        t.speakerStyle.textColor = .softSilver
        t.speakerStyle.iconSystemName = "sparkles"
        return t
    }()

    static let classicPreset: SubtitleStyleTemplate = {
        var t = SubtitleStyleTemplate(
            nameArabic: "كلاسيكي (Classic Yellow)",
            categoryTag: "كلاسيكي"
        )
        t.fontFamilyName = "GeezaPro"
        t.fontSize = 21.0
        t.fontWeight = .bold
        t.textColor = .cinemaGold
        t.backgroundColor = CodableRGBA(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
        t.backgroundOpacity = 0.88
        t.backgroundCornerRadius = 8.0
        t.strokeWidth = 1.8
        t.textureStyle = .velvetGlow
        t.speakerStyle.textColor = .pureWhite
        t.speakerStyle.iconSystemName = "crown.fill"
        return t
    }()

    static let builtInPresets: [SubtitleStyleTemplate] = [
        cinematicPreset,
        gamingPreset,
        minimalPreset,
        classicPreset
    ]
}
