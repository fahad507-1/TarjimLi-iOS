// SPDX-License-Identifier: AGPL-3.0-only
// OCRService.swift
// ترجم لي (TARJIM LI) - محرك قراءة النصوص المحلي عبر Apple Vision مع إدارة ذكية للحرارة والبطارية

import Foundation
import Vision
import CoreVideo
import CoreGraphics

/// فئات النصوص المكتشفة على شاشة اللعبة (الحوارات + الفئات غير الحوارية للوضع الثاني)
enum GameTextCategory: String, Codable, CaseIterable, Identifiable {
    case dialogue = "الحوارات"
    case missionTitle = "أسماء المهمات"
    case missionDescription = "وصف المهمات"
    case objective = "الأهداف والتعليمات"
    case phoneMessage = "رسائل الهاتف داخل اللعبة"
    case weapon = "الأسلحة"
    case vehicle = "المركبات"
    case notification = "الإشعارات والتنبيهات"
    case menu = "القوائم"
    case controlPrompt = "أزرار التحكم والتعليمات"
    case itemInfo = "أسماء العناصر والمعلومات"

    var id: String { rawValue }
    var isDialogue: Bool { self == .dialogue }
}

/// كتلة نصية إنجليزية مكتشفة من إطار بث اللعبة مع إحداثياتها الدقيقة
struct RecognizedTextBlock: Identifiable, Equatable {
    var id: String
    /// النص الإنجليزي المقروء بعد التنظيف
    var englishText: String
    /// اسم الشخصية المتحدثة إن ظهر في السطر (مثل Arthur Morgan)
    var detectedSpeaker: String?
    /// المؤثرات الصوتية النصية المرتبطة بالجملة مثل [Laughs] أو [Screams]
    var soundEffects: [String]
    /// موقع النص على الشاشة في إحداثيات مطبعة (0.0 إلى 1.0، الأصل في أعلى اليسار لواجهة SwiftUI)
    var normalizedRect: CGRect
    /// تصنيف النص (حوار، مهمة، سلاح، رسالة هاتف، قائمة...)
    var category: GameTextCategory
    /// درجة ثقة Apple Vision (0.0 إلى 1.0)
    var confidence: Float
    /// هل الجملة مكتملة أم لا تزال تظهر تدريجياً (Typewriter)؟
    var isProgressivePartial: Bool
    /// هل جاءت من مشهد سينمائي (Letterbox)؟
    var isFromCinematicScene: Bool
}

/// محرك قراءة النصوص من إطارات بث PS5 عبر Apple Vision
@MainActor
final class OCRService: ObservableObject {
    static let shared = OCRService()

    @Published private(set) var isBlackLoadingScreenPaused: Bool = false
    @Published private(set) var isCinematicSceneActive: Bool = false
    @Published private(set) var latestRecognizedBlocks: [RecognizedTextBlock] = []

    /// يُستدعى عند اكتشاف نصوص جديدة أو تحديث جملة تدريجية
    var onBlocksUpdated: (([RecognizedTextBlock]) -> Void)?

    private let visionQueue = DispatchQueue(label: "com.fahad.tarjimli.vision.ocr", qos: .userInitiated)
    private var isProcessingFrame = false
    private var lastOCRTime: TimeInterval = 0
    private var lastLumaSignature: [UInt8] = []
    private var lastRecognizedFingerprints: Set<String> = []
    private var lastProgressiveDialogue: String = ""
    private var lowConfidenceRetryPending = false

    private init() {}

    /// إعادة ضبط حالة المحرك عند انتهاء جلسة اللعب
    func resetSessionState() {
        isBlackLoadingScreenPaused = false
        isCinematicSceneActive = false
        latestRecognizedBlocks.removeAll()
        lastLumaSignature.removeAll()
        lastRecognizedFingerprints.removeAll()
        lastProgressiveDialogue = ""
        lowConfidenceRetryPending = false
    }

    /// معالجة إطار بث جديد (CVPixelBuffer) مع موازنة السرعة والدقة والحرارة والبطارية
    func processStreamFrame(
        _ pixelBuffer: CVPixelBuffer,
        speedMode: TranslationSpeedAccuracyMode,
        includeNonDialogueCategories: Bool,
        enabledCategories: Set<GameTextCategory>
    ) {
        guard !isProcessingFrame else { return }

        let now = ProcessInfo.processInfo.systemUptime
        let minInterval = effectiveFrameInterval(for: speedMode)
        if !lowConfidenceRetryPending && (now - lastOCRTime) < minInterval {
            return
        }

        // 1. فحص شاشة التحميل السوداء والمشاهد السينمائية وبصمة تغير البكسلات في أقل من 0.15ms
        let analysis = Self.analyzeFrameLuminance(pixelBuffer)

        if analysis.isBlackLoadingScreen {
            if !isBlackLoadingScreenPaused {
                isBlackLoadingScreenPaused = true
            }
            return
        } else if isBlackLoadingScreenPaused {
            isBlackLoadingScreenPaused = false
        }

        if isCinematicSceneActive != analysis.isCinematicLetterbox {
            isCinematicSceneActive = analysis.isCinematicLetterbox
        }

        // إذا لم تتغير بكسلات الصورة ولم نكن بانتظار إعادة قراءة لنص غير واضح، نتخطى استدعاء Vision توفيراً للبطارية والحرارة
        if !lowConfidenceRetryPending && !Self.hasSignificantTextRegionChange(current: analysis.signature, previous: lastLumaSignature) {
            return
        }

        isProcessingFrame = true
        lastOCRTime = now
        let capturedSignature = analysis.signature
        let isCinematic = analysis.isCinematicLetterbox
        let retryRequested = lowConfidenceRetryPending

        visionQueue.async { [weak self] in
            let recognitionResults = Self.runAppleVisionOCR(
                on: pixelBuffer,
                speedMode: retryRequested ? .accurate : speedMode,
                isCinematic: isCinematic
            )

            Task { @MainActor in
                guard let self else { return }
                self.isProcessingFrame = false
                self.lastLumaSignature = capturedSignature

                if recognitionResults.needsRetry {
                    // إعادة قراءة النص إذا كانت النتيجة غير واضحة بدلاً من اختراع نص
                    self.lowConfidenceRetryPending = true
                    return
                }
                self.lowConfidenceRetryPending = false

                let filteredBlocks = recognitionResults.blocks.filter { block in
                    if block.category.isDialogue {
                        return true
                    }
                    guard includeNonDialogueCategories else { return false }
                    return enabledCategories.contains(block.category)
                }

                // منع تكرار ترجمة النص نفسه طالما لم يتغير
                let currentFingerprints = Set(filteredBlocks.map { "\($0.category.rawValue):\($0.englishText)" })
                guard currentFingerprints != self.lastRecognizedFingerprints else {
                    return
                }
                self.lastRecognizedFingerprints = currentFingerprints
                self.latestRecognizedBlocks = filteredBlocks
                self.onBlocksUpdated?(filteredBlocks)
            }
        }
    }

    /// تحديد الفترة الزمنية بين عمليات OCR وفق وضع السرعة وحرارة الجهاز
    private func effectiveFrameInterval(for mode: TranslationSpeedAccuracyMode) -> TimeInterval {
        let base: TimeInterval
        switch mode {
        case .fast:
            base = 0.16
        case .balanced:
            base = 0.24
        case .accurate:
            base = 0.32
        }

        switch ProcessInfo.processInfo.thermalState {
        case .nominal, .fair:
            return base
        case .serious:
            return base * 1.45
        case .critical:
            return base * 2.0
        @unknown default:
            return base
        }
    }

    // MARK: - تحليل الإضاءة (Luma Analysis) لاكتشاف شاشات التحميل السوداء والمشاهد السينمائية

    private struct FrameLumaAnalysis {
        let isBlackLoadingScreen: Bool
        let isCinematicLetterbox: Bool
        let signature: [UInt8]
    }

    private static func analyzeFrameLuminance(_ pixelBuffer: CVPixelBuffer) -> FrameLumaAnalysis {
        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else {
            return FrameLumaAnalysis(isBlackLoadingScreen: false, isCinematicLetterbox: false, signature: [])
        }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return FrameLumaAnalysis(isBlackLoadingScreen: false, isCinematicLetterbox: false, signature: [])
        }

        let ptr = base.assumingMemoryBound(to: UInt8.self)
        let isPlanar = CVPixelBufferIsPlanar(pixelBuffer)
        let planeBase = isPlanar ? CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)?.assumingMemoryBound(to: UInt8.self) : ptr
        let planeStride = isPlanar ? CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0) : bytesPerRow
        guard let activePtr = planeBase else {
            return FrameLumaAnalysis(isBlackLoadingScreen: false, isCinematicLetterbox: false, signature: [])
        }

        let cols = 32
        let rows = 18
        var signature = [UInt8](repeating: 0, count: cols * rows)
        var totalLuma = 0
        var topBandLuma = 0
        var bottomBandLuma = 0
        var centerBandLuma = 0
        var topCount = 0
        var bottomCount = 0
        var centerCount = 0

        for r in 0..<rows {
            let y = (r * height) / rows + (height / (rows * 2))
            let rowOffset = y * planeStride
            for c in 0..<cols {
                let x = (c * width) / cols + (width / (cols * 2))
                let luma: UInt8
                if isPlanar {
                    luma = activePtr[rowOffset + x]
                } else {
                    let px = rowOffset + x * 4
                    let b = Int(activePtr[px])
                    let g = Int(activePtr[px + 1])
                    let rVal = Int(activePtr[px + 2])
                    luma = UInt8((rVal * 77 + g * 150 + b * 29) >> 8)
                }
                signature[r * cols + c] = luma
                let val = Int(luma)
                totalLuma += val
                if r <= 1 {
                    topBandLuma += val
                    topCount += 1
                } else if r >= rows - 2 {
                    bottomBandLuma += val
                    bottomCount += 1
                } else if r >= 5 && r <= 12 {
                    centerBandLuma += val
                    centerCount += 1
                }
            }
        }

        let meanLuma = totalLuma / max(1, cols * rows)
        let isBlack = meanLuma < 8
        let topMean = topBandLuma / max(1, topCount)
        let bottomMean = bottomBandLuma / max(1, bottomCount)
        let centerMean = centerBandLuma / max(1, centerCount)
        let isLetterbox = !isBlack && topMean < 10 && bottomMean < 18 && centerMean > 22

        return FrameLumaAnalysis(
            isBlackLoadingScreen: isBlack,
            isCinematicLetterbox: isLetterbox,
            signature: signature
        )
    }

    private static func hasSignificantTextRegionChange(current: [UInt8], previous: [UInt8]) -> Bool {
        guard !current.isEmpty, current.count == previous.count else { return true }
        var changedSamples = 0
        for i in 0..<current.count {
            if abs(Int(current[i]) - Int(previous[i])) > 10 {
                changedSamples += 1
                if changedSamples >= 2 { return true }
            }
        }
        return false
    }

    // MARK: - تنفيذ Apple Vision VNRecognizeTextRequest وتقسيم الحوارات وتصنيف النصوص

    private nonisolated static func runAppleVisionOCR(
        on pixelBuffer: CVPixelBuffer,
        speedMode: TranslationSpeedAccuracyMode,
        isCinematic: Bool
    ) -> (blocks: [RecognizedTextBlock], needsRetry: Bool) {
        var recognizedBlocks: [RecognizedTextBlock] = []
        var sawLowConfidenceText = false

        let request = VNRecognizeTextRequest { req, _ in
            guard let observations = req.results as? [VNRecognizedTextObservation] else { return }

            for obs in observations {
                guard let candidate = obs.topCandidates(1).first else { continue }
                let rawString = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawString.isEmpty else { continue }

                // اكتشاف النصوص الإنجليزية فقط في الإصدار الأول وتجاهل اللغات الأخرى
                guard isEnglishTextValid(rawString) else { continue }

                // إذا كانت الثقة منخفضة جداً، نطلب إعادة القراءة ولا نخترع نصاً
                if candidate.confidence < 0.45 {
                    sawLowConfidenceText = true
                    continue
                }

                // تحويل إحداثيات Vision (الأصل أسفل اليسار) إلى إحداثيات الشاشة (الأصل أعلى اليسار)
                let box = obs.boundingBox
                let uiRect = CGRect(
                    x: box.origin.x,
                    y: 1.0 - box.origin.y - box.size.height,
                    width: box.size.width,
                    height: box.size.height
                )

                // تقسيم حوارات الشخصيات إذا ظهر أكثر من متحدث في نفس الكتلة النصية
                let splitDialogues = splitMultiSpeakerLines(rawString)
                for (subIndex, line) in splitDialogues.enumerated() {
                    let parsed = parseSpeakerAndSoundEffects(from: line)
                    guard !parsed.cleanText.isEmpty || !parsed.soundEffects.isEmpty else { continue }

                    let category = classifyTextBlock(
                        text: line,
                        speaker: parsed.speaker,
                        rect: uiRect,
                        isCinematic: isCinematic
                    )

                    let isPartial = detectProgressiveIncompleteSentence(parsed.cleanText)
                    let blockID = "\(category.rawValue)_\(Int(uiRect.minY * 100))_\(subIndex)_\(parsed.cleanText.prefix(24))"

                    recognizedBlocks.append(
                        RecognizedTextBlock(
                            id: blockID,
                            englishText: parsed.cleanText,
                            detectedSpeaker: parsed.speaker,
                            soundEffects: parsed.soundEffects,
                            normalizedRect: uiRect,
                            category: category,
                            confidence: candidate.confidence,
                            isProgressivePartial: isPartial,
                            isFromCinematicScene: isCinematic
                        )
                    )
                }
            }
        }

        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = true
        request.recognitionLevel = (speedMode == .fast && !isCinematic) ? .fast : .accurate
        request.minimumTextHeight = 0.014

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        try? handler.perform([request])

        // ترتيب النصوص بحيث تكون الحوارات والمشاهد السينمائية في الصدارة وبحسب موقعها الرأسي
        recognizedBlocks.sort { a, b in
            if a.category.isDialogue != b.category.isDialogue {
                return a.category.isDialogue
            }
            return a.normalizedRect.minY < b.normalizedRect.minY
        }

        let needsRetry = recognizedBlocks.isEmpty && sawLowConfidenceText
        return (recognizedBlocks, needsRetry)
    }

    // MARK: - التحقق من اللغة الإنجليزية وتقسيم المتحدثين واستخراج المؤثرات الصوتية

    nonisolated static func isEnglishTextValid(_ text: String) -> Bool {
        var latinLetters = 0
        var nonAsciiLetters = 0
        for scalar in text.unicodeScalars {
            if (scalar.value >= 65 && scalar.value <= 90) || (scalar.value >= 97 && scalar.value <= 122) {
                latinLetters += 1
            } else if CharacterSet.letters.contains(scalar) {
                nonAsciiLetters += 1
            }
        }
        return latinLetters >= 2 && nonAsciiLetters == 0
    }

    /// تقسيم حوارات الشخصيات عند ظهور أكثر من متحدث في الوقت نفسه
    nonisolated static func splitMultiSpeakerLines(_ raw: String) -> [String] {
        let lines = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var results: [String] = []
        for line in lines {
            // إذا كان السطر يحتوي على شرطتين حواريتين "- Speaker A ... - Speaker B ..."
            if line.hasPrefix("- "), let secondDash = line.dropFirst(2).range(of: " - ") {
                let firstPart = String(line[..<secondDash.lowerBound]).trimmingCharacters(in: .whitespaces)
                let secondPart = String(line[secondDash.upperBound...]).trimmingCharacters(in: .whitespaces)
                results.append(firstPart)
                results.append(secondPart)
            } else {
                results.append(line)
            }
        }
        return results
    }

    /// استخراج اسم الشخصية (إن كان واضحاً بصيغة `Name: Dialogue`) والمؤثرات الصوتية مثل `[Laughs]` و`[Screams]`
    nonisolated static func parseSpeakerAndSoundEffects(from line: String) -> (speaker: String?, cleanText: String, soundEffects: [String]) {
        var working = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if working.hasPrefix("- ") {
            working = String(working.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        }

        // استخراج المؤثرات الصوتية النصية المحاطة بأقواس مربعة [Laughs] أو دائرية (Screams)
        var soundEffects: [String] = []
        let pattern = #"\[([A-Za-z\s]+)\]"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let nsRange = NSRange(working.startIndex..<working.endIndex, in: working)
            let matches = regex.matches(in: working, range: nsRange)
            for match in matches.reversed() {
                if let range = Range(match.range, in: working) {
                    let effectToken = String(working[range])
                    soundEffects.insert(effectToken, at: 0)
                    working.removeSubrange(range)
                }
            }
        }
        working = working.trimmingCharacters(in: .whitespacesAndNewlines)

        // استخراج اسم الشخصية فقط إذا كان واضحاً قبل النقطتين الرأسيتين وليس بادئة مهمة أو سلاح
        let nonSpeakerPrefixes: Set<String> = [
            "MISSION", "OBJECTIVE", "WEAPON", "VEHICLE", "PHONE MSG", "NEW MESSAGE",
            "ALERT", "WARNING", "TIP", "HINT", "LOCATION", "SETTINGS"
        ]

        var speaker: String?
        if let colonIndex = working.firstIndex(of: ":") {
            let prefixCandidate = String(working[..<colonIndex]).trimmingCharacters(in: .whitespaces)
            let upperCandidate = prefixCandidate.uppercased()
            let wordCount = prefixCandidate.split(separator: " ").count
            if wordCount >= 1 && wordCount <= 3 && prefixCandidate.count <= 24 && !nonSpeakerPrefixes.contains(upperCandidate) {
                if let firstChar = prefixCandidate.first, firstChar.isUppercase {
                    speaker = prefixCandidate
                    working = String(working[working.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
                }
            }
        }

        return (speaker, working, soundEffects)
    }

    /// تصنيف النص المكتشف إلى حوار أو أحد عناصر واجهة اللعبة للوضع الثاني
    nonisolated static func classifyTextBlock(
        text: String,
        speaker: String?,
        rect: CGRect,
        isCinematic: Bool
    ) -> GameTextCategory {
        let upper = text.uppercased()
        if upper.hasPrefix("MISSION:") || upper.contains("MISSION COMPLETE") || upper.contains("NEW MISSION") {
            return .missionTitle
        }
        if upper.hasPrefix("OBJECTIVE:") || upper.hasPrefix("GOAL:") || upper.hasPrefix("REACH ") || upper.hasPrefix("GO TO ") {
            return .objective
        }
        if upper.hasPrefix("WEAPON:") || upper.contains("AMMO ") || upper.contains("RIFLE") || upper.contains("PISTOL") || upper.contains("SHOTGUN") {
            if rect.minY < 0.68 { return .weapon }
        }
        if upper.hasPrefix("VEHICLE:") || upper.contains("CHOPPER") || upper.contains("ARMORED") {
            if rect.minY < 0.68 { return .vehicle }
        }
        if upper.hasPrefix("PHONE MSG:") || upper.hasPrefix("NEW MESSAGE:") || upper.hasPrefix("SMS:") {
            return .phoneMessage
        }
        if upper.hasPrefix("ALERT:") || upper.hasPrefix("WARNING:") || upper.hasPrefix("WANTED") {
            return .notification
        }
        if upper.contains("PRESS [") || upper.contains("HOLD [") || upper.contains("[L2]") || upper.contains("[R2]") || upper.contains("[OPTIONS]") {
            return .controlPrompt
        }
        if upper.contains("SETTINGS") || upper.contains("INVENTORY") || upper.contains("MAIN MENU") || upper.contains("PAUSE") {
            return .menu
        }

        // المنطقة السفلية من الشاشة (أو وجود اسم متحدث، أو مشهد سينمائي) تُصنف كحوار
        if speaker != nil || isCinematic || (rect.minY >= 0.68 && rect.midX >= 0.20 && rect.midX <= 0.80) {
            return .dialogue
        }

        if rect.minY < 0.35 && rect.minX < 0.5 {
            return .missionDescription
        }
        return .itemInfo
    }

    /// اكتشاف الجمل التي لا تزال تظهر تدريجياً (Typewriter) مقابل الجمل المكتملة
    nonisolated static func detectProgressiveIncompleteSentence(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if let last = trimmed.last, [".", "!", "?", "\"", "'", "…"].contains(last) {
            return false
        }
        let trailingIncompleteWords: Set<String> = ["to", "the", "a", "an", "and", "or", "before", "with", "at", "in", "of", "for"]
        if let lastWord = trimmed.split(separator: " ").last?.lowercased(),
           trailingIncompleteWords.contains(lastWord) {
            return true
        }
        return trimmed.count < 18
    }
}
