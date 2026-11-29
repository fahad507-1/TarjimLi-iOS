// SPDX-License-Identifier: AGPL-3.0-only
// TarjimLiTests.swift
// ترجم لي (TARJIM LI) - اختبارات الوحدة والتكامل الشاملة لجميع محركات التطبيق (المرحلة السادسة)

import XCTest
@testable import TarjimLi

@MainActor
final class TarjimLiTests: XCTestCase {

    override func setUp() {
        super.setUp()
        GlossaryManager.shared.restoreAllDefaults()
        TranslationEngine.shared.resetPreferencesToDefault()
        TranslationEngine.shared.wipeSessionContextOnEnd()
        SubtitleTemplateManager.shared.restoreBuiltInDefaults()
    }

    // MARK: - 1. اختبار التمييز السياقي للمعاني الأربعة لكلمة Right (القسم 7)

    func testContextualDisambiguationOfRight() {
        let engine = TranslationEngine.shared

        // 1) Right في بداية الجملة بمعنى «حسناً» + right now بمعنى «الآن»
        let res1 = engine.translateSentenceWithContext(
            english: "Right, let's ride to Saint Denis right now.",
            speakerEnglish: "Arthur Morgan",
            soundEffects: []
        )
        XCTAssertTrue(res1.arabicText.contains("حسناً"), "يجب ترجمة Right في مطلع الجملة إلى حسناً")
        XCTAssertTrue(res1.arabicText.contains("الآن"), "يجب ترجمة right now إلى الآن")

        // 2) You're right بمعنى «معك حق / صحيح» + Turn right بمعنى «انعطف يميناً»
        let res2 = engine.translateSentenceWithContext(
            english: "You're right. Turn right by the old bridge!",
            speakerEnglish: "Dutch",
            soundEffects: ["[Laughs]"]
        )
        XCTAssertTrue(res2.arabicText.contains("معك حق"), "يجب ترجمة You're right إلى معك حق")
        XCTAssertTrue(res2.arabicText.contains("يميناً"), "يجب ترجمة Turn right إلى انعطف يميناً")
        XCTAssertEqual(res2.translatedEffects, ["[يضحك]"])

        // 3) right behind you بمعنى «خلفك مباشرةً»
        let res3 = engine.translateSentenceWithContext(
            english: "They are right behind you!",
            speakerEnglish: "Sadie Adler",
            soundEffects: []
        )
        XCTAssertTrue(res3.arabicText.contains("خلفك مباشرةً"))
    }

    // MARK: - 2. اختبار القواعد الخمس لترجمة الأسماء والمصطلحات (القسم 9)

    func testFiveNamingAndTerminologyRules() {
        let engine = TranslationEngine.shared

        // القاعدة 1: أسماء الشخصيات تُكتب بالعربية صوتياً
        // القاعدة 2: أسماء الأماكن والشوارع والأحياء تبقى بالإنجليزية (Saint Denis)
        // القاعدة 3: أسماء الشركات والعلامات التجارية تُكتب بالعربية صوتياً ولا يُترجم معناها (Gold Lion -> غولد ليون وليس الأسد الذهبي)
        let res = engine.translateSentenceWithContext(
            english: "Meet John Marston in Saint Denis before Gold Lion guards spot us.",
            speakerEnglish: "Arthur Morgan",
            soundEffects: []
        )

        XCTAssertEqual(res.speakerArabic, "آرثر مورغان")
        XCTAssertTrue(res.arabicText.contains("جون مارستون"), "القاعدة 1: اسم الشخصية يجب أن يُكتب صوتياً بالعربية")
        XCTAssertTrue(res.arabicText.contains("Saint Denis"), "القاعدة 2: اسم المكان يجب أن يبقى باللغة الإنجليزية")
        XCTAssertTrue(res.arabicText.contains("غولد ليون"), "القاعدة 3: Gold Lion يجب أن يصبح غولد ليون")
        XCTAssertFalse(res.arabicText.contains("الأسد الذهبي"), "ممنوع ترجمة Gold Lion حرفياً إلى الأسد الذهبي")

        // القاعدة 4 و5: الأسلحة الخاصة صوتياً (Excalibur -> إكسكاليبر) والوصفية معناها (Heavy Sniper Rifle -> بندقية قنص ثقيلة)
        let weaponSpecial = engine.translateNonDialogueBlock(english: "WEAPON: Excalibur Custom Pistol", category: .weapon)
        XCTAssertTrue(weaponSpecial.arabicText.contains("إكسكاليبر"))

        let weaponDescriptive = engine.translateNonDialogueBlock(english: "WEAPON: Heavy Sniper Rifle", category: .weapon)
        XCTAssertTrue(weaponDescriptive.arabicText.contains("بندقية قنص ثقيلة"))
    }

    // MARK: - 3. اختبار تخفيف الألفاظ البذيئة والمؤثرات الصوتية النصية (القسم 7 و8)

    func testProfanitySofteningAndSoundEffects() {
        let engine = TranslationEngine.shared
        let res = engine.translateSentenceWithContext(
            english: "Damn it, what the hell happened to the Gold Lion shipment?!",
            speakerEnglish: "John Marston",
            soundEffects: ["[Screams]"]
        )
        XCTAssertTrue(res.arabicText.contains("تباً لذلك"))
        XCTAssertTrue(res.arabicText.contains("ما الذي حدث بحق السماء"))
        XCTAssertEqual(res.translatedEffects, ["[يصرخ]"])
        XCTAssertEqual(res.tone, .dramatic)
    }

    // MARK: - 4. اختبار قاموس الأسماء والمصطلحات والاستيراد مع السؤال قبل الاستبدال (القسم 10)

    func testGlossaryCRUDAndImportConflictDetection() throws {
        let glossary = GlossaryManager.shared
        let initialCount = glossary.entries.count

        // إضافة اسم جديد يدوياً
        let added = glossary.addOrUpdateEntry(
            englishTerm: "Silver Hawk",
            arabicOutput: "سيلفر هوك",
            category: .companyOrBrand
        )
        XCTAssertTrue(added)
        XCTAssertEqual(glossary.entries.count, initialCount + 1)

        // تعديل الاسم ثم استعادة الافتراضي
        if let goldLion = glossary.findEntry(for: "Gold Lion") {
            glossary.updateEntry(id: goldLion.id, newArabicOutput: "غولد لايون المعدل")
            XCTAssertEqual(glossary.findEntry(for: "Gold Lion")?.arabicOutput, "غولد لايون المعدل")

            glossary.restoreDefault(id: goldLion.id)
            XCTAssertEqual(glossary.findEntry(for: "Gold Lion")?.arabicOutput, "غولد ليون")
        }

        // تصدير واستيراد مع تعارض للتأكد من السؤال قبل الاستبدال
        var conflictingEntry = GlossaryEntry(
            englishTerm: "Gold Lion",
            arabicOutput: "جولد ليون البديل",
            defaultArabicOutput: "غولد ليون",
            category: .companyOrBrand
        )
        let data = try JSONEncoder().encode([conflictingEntry])
        let importResult = try glossary.importGlossaryJSON(data)
        XCTAssertEqual(importResult.conflictCount, 1, "يجب اكتشاف الاسم الموجود والسؤال قبل استبداله")
        XCTAssertEqual(glossary.findEntry(for: "Gold Lion")?.arabicOutput, "غولد ليون", "لا يجوز استبدال الاسم قبل موافقة المستخدم")

        // موافقة المستخدم على الاستبدال
        if let conflict = glossary.pendingImportConflicts.first {
            glossary.resolveImportConflict(conflict, replaceExisting: true)
            XCTAssertEqual(glossary.findEntry(for: "Gold Lion")?.arabicOutput, "جولد ليون البديل")
        }
        _ = conflictingEntry.id
    }

    // MARK: - 5. اختبار أوضاع العرض الثلاثة ومحرر القوالب والتراجع والإعادة (القسم 5 و12)

    func testDisplayModesAndTemplateUndoRedo() {
        let manager = SubtitleTemplateManager.shared

        // الوضع الافتراضي عند فتح التطبيق هو الوضع العادي دائماً
        XCTAssertEqual(manager.currentDisplayMode, .normalSplit)

        // استقلال إعدادات كل وضع
        var customNormal = manager.activeStyle(for: .normalSplit)
        customNormal.fontSize = 28.0
        manager.updateStyle(customNormal, for: .normalSplit)

        let fullScreenStyle = manager.activeStyle(for: .fullScreenGame)
        XCTAssertNotEqual(fullScreenStyle.fontSize, 28.0, "يجب أن تكون إعدادات كل وضع مستقلة ومحفوظة")

        // اختبار التراجع والإعادة
        XCTAssertTrue(manager.canUndo)
        let undone = manager.undo(for: .normalSplit)
        XCTAssertNotNil(undone)
        XCTAssertNotEqual(manager.activeStyle(for: .normalSplit).fontSize, 28.0)

        XCTAssertTrue(manager.canRedo)
        let redone = manager.redo(for: .normalSplit)
        XCTAssertEqual(redone?.fontSize, 28.0)
    }

    // MARK: - 6. اختبار إدارة النماذج المحلية وسقف 2GB والرجوع للنسخة السابقة (القسم 13)

    func testModelManagerSizeLimitAndRollback() {
        let modelManager = ModelDownloadManager.shared
        XCTAssertLessThanOrEqual(modelManager.totalInstalledSizeMB, ModelDownloadManager.maxAllowedTotalSizeMB, "إجمالي النماذج يجب ألا يتجاوز 2GB")

        // اختبار الرجوع إلى النسخة السابقة
        modelManager.rollbackToPreviousVersion(modelID: "tarjimli-balanced-v2")
        let model = modelManager.models.first { $0.id == "tarjimli-balanced-v2" }
        XCTAssertEqual(model?.version, "1.9.5")
    }
}
