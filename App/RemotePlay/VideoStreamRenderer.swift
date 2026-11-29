// SPDX-License-Identifier: AGPL-3.0-only
// VideoStreamRenderer.swift
// ترجم لي (TARJIM LI) - فك ترميز الفيديو عتادياً عبر VideoToolbox وعرض بث اللعبة بنسبة الأبعاد الأصلية 16:9

import Foundation
import CoreMedia
import CoreVideo
import CoreImage
import VideoToolbox
import SwiftUI
import UIKit

/// فاك ترميز الفيديو العتادي (Hardware H.264 / HEVC Decoder) لإطارات بث PS5 Remote Play
final class VideoStreamDecoder {
    var onDecodedFrame: ((CVPixelBuffer) -> Void)?

    private let isHEVC: Bool
    private var decompressionSession: VTDecompressionSession?
    private var formatDescription: CMVideoFormatDescription?
    private var parameterSets: [Data] = []

    init(hevc: Bool) {
        self.isHEVC = hevc
    }

    deinit {
        invalidate()
    }

    func invalidate() {
        if let session = decompressionSession {
            VTDecompressionSessionWaitForAsynchronousFrames(session)
            VTDecompressionSessionInvalidate(session)
        }
        decompressionSession = nil
    }

    /// فك ترميز وحدة Annex-B واردة من بث Takion UDP
    func decodeAnnexB(_ bytes: UnsafePointer<UInt8>, count: Int) -> Bool {
        let nals = Self.splitAnnexBNALs(bytes, count: count)
        var newParams: [Int: Data] = [:]
        var payloadRanges: [Range<Int>] = []

        for nal in nals where !nal.isEmpty {
            let header = bytes[nal.lowerBound]
            if isHEVC {
                let type = Int((header >> 1) & 0x3F)
                switch type {
                case 32, 33, 34:
                    newParams[type] = Data(bytes: bytes + nal.lowerBound, count: nal.count)
                case 35:
                    continue
                default:
                    payloadRanges.append(nal)
                }
            } else {
                let type = Int(header & 0x1F)
                switch type {
                case 7, 8:
                    newParams[type] = Data(bytes: bytes + nal.lowerBound, count: nal.count)
                case 9:
                    continue
                default:
                    payloadRanges.append(nal)
                }
            }
        }

        if !newParams.isEmpty {
            let ordered = newParams.keys.sorted().compactMap { newParams[$0] }
            if ordered != parameterSets {
                parameterSets = ordered
                if !rebuildFormatDescription() { return false }
            }
        }

        guard let formatDescription, !payloadRanges.isEmpty else {
            return formatDescription != nil
        }

        if decompressionSession == nil, !createDecompressionSession(formatDescription) {
            return false
        }
        guard let session = decompressionSession,
              let sampleBuffer = createSampleBuffer(bytes, nals: payloadRanges, format: formatDescription) else {
            return false
        }

        var infoFlags = VTDecodeInfoFlags()
        let status = VTDecompressionSessionDecodeFrame(
            session,
            sampleBuffer: sampleBuffer,
            flags: [._1xRealTimePlayback],
            infoFlagsOut: &infoFlags
        ) { [weak self] status, _, imageBuffer, _, _ in
            guard status == noErr, let imageBuffer else { return }
            self?.onDecodedFrame?(imageBuffer)
        }

        return status == noErr
    }

    private func rebuildFormatDescription() -> Bool {
        let expected = isHEVC ? 3 : 2
        guard parameterSets.count == expected else { return false }

        let allocated = parameterSets.map { data -> UnsafeMutablePointer<UInt8> in
            let ptr = UnsafeMutablePointer<UInt8>.allocate(capacity: data.count)
            data.copyBytes(to: ptr, count: data.count)
            return ptr
        }
        defer { allocated.forEach { $0.deallocate() } }

        let pointers = allocated.map { UnsafePointer($0) }
        let sizes = parameterSets.map(\.count)

        var newFormat: CMVideoFormatDescription?
        let status: OSStatus
        if isHEVC {
            status = CMVideoFormatDescriptionCreateFromHEVCParameterSets(
                allocator: kCFAllocatorDefault,
                parameterSetCount: pointers.count,
                parameterSetPointers: pointers,
                parameterSetSizes: sizes,
                nalUnitHeaderLength: 4,
                extensions: nil,
                formatDescriptionOut: &newFormat
            )
        } else {
            status = CMVideoFormatDescriptionCreateFromH264ParameterSets(
                allocator: kCFAllocatorDefault,
                parameterSetCount: pointers.count,
                parameterSetPointers: pointers,
                parameterSetSizes: sizes,
                nalUnitHeaderLength: 4,
                formatDescriptionOut: &newFormat
            )
        }
        guard status == noErr, let newFormat else { return false }
        invalidate()
        formatDescription = newFormat
        return true
    }

    private func createDecompressionSession(_ format: CMVideoFormatDescription) -> Bool {
        let attrs: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary
        ]
        var session: VTDecompressionSession?
        let status = VTDecompressionSessionCreate(
            allocator: kCFAllocatorDefault,
            formatDescription: format,
            decoderSpecification: nil,
            imageBufferAttributes: attrs as CFDictionary,
            outputCallback: nil,
            decompressionSessionOut: &session
        )
        guard status == noErr, let session else { return false }
        VTSessionSetProperty(session, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
        decompressionSession = session
        return true
    }

    private func createSampleBuffer(_ bytes: UnsafePointer<UInt8>, nals: [Range<Int>], format: CMVideoFormatDescription) -> CMSampleBuffer? {
        let totalBytes = nals.reduce(0) { $0 + 4 + $1.count }
        var blockBuffer: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: totalBytes,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: totalBytes,
            flags: kCMBlockBufferAssureMemoryNowFlag,
            blockBufferOut: &blockBuffer
        ) == noErr, let blockBuffer else {
            return nil
        }

        var offset = 0
        for nal in nals {
            var bigLen = UInt32(nal.count).bigEndian
            CMBlockBufferReplaceDataBytes(with: &bigLen, blockBuffer: blockBuffer, offsetIntoDestination: offset, dataLength: 4)
            CMBlockBufferReplaceDataBytes(with: bytes + nal.lowerBound, blockBuffer: blockBuffer, offsetIntoDestination: offset + 4, dataLength: nal.count)
            offset += 4 + nal.count
        }

        var sampleBuffer: CMSampleBuffer?
        var sampleSize = totalBytes
        guard CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault,
            dataBuffer: blockBuffer,
            formatDescription: format,
            sampleCount: 1,
            sampleTimingEntryCount: 0,
            sampleTimingArray: nil,
            sampleSizeEntryCount: 1,
            sampleSizeArray: &sampleSize,
            sampleBufferOut: &sampleBuffer
        ) == noErr else {
            return nil
        }
        return sampleBuffer
    }

    static func splitAnnexBNALs(_ ptr: UnsafePointer<UInt8>, count: Int) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        var start: Int?
        var i = 0
        while i + 2 < count {
            if ptr[i] == 0 && ptr[i + 1] == 0 && ptr[i + 2] == 1 {
                if let s = start {
                    var end = i
                    if end > s && ptr[end - 1] == 0 { end -= 1 }
                    ranges.append(s..<end)
                }
                i += 3
                start = i
            } else {
                i += 1
            }
        }
        if let s = start, s < count {
            ranges.append(s..<count)
        }
        return ranges
    }
}

/// عارض بث اللعبة داخل التطبيق: يحافظ بصرامة على نسبة الأبعاد الأصلية (16:9) دون قص أو تشويه ومع حواف سوداء نقية
struct GameStreamSurfaceView: View {
    let currentFrameImage: CGImage?
    let isLoadingBlackScreen: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // خلفية سوداء نقية 100% لأي حواف ناتجة عن اختلاف الأبعاد
                Color.black

                if let cgImage = currentFrameImage {
                    Image(decorative: cgImage, scale: 1.0, orientation: .up)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                        .clipped()
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                        Text("جارٍ استقبال إطارات بث PS5...")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color.black)
        }
    }
}

/// مولد إطارات CVPixelBuffer بدقة 1920x1080 (16:9) لاختبار محرك Apple Vision OCR الفعلي وأوضاع العرض الثلاثة
enum InteractiveGameFrameRenderer {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func makeCGImage(from pixelBuffer: CVPixelBuffer) -> CGImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        return ciContext.createCGImage(ciImage, from: CGRect(x: 0, y: 0, width: width, height: height))
    }

    static func render1080pFrame(scene: PS5ProtocolEngine.InteractiveGameScene, tick: Int) -> CVPixelBuffer? {
        let width = 1920
        let height = 1080
        var pixelBuffer: CVPixelBuffer?
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        guard let context = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }

        // قلب الإحداثيات للرسم عبر UIKit
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1.0, y: -1.0)
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }

        let fullRect = CGRect(x: 0, y: 0, width: width, height: height)

        if scene.isBlackLoadingScreen {
            UIColor.black.setFill()
            UIRectFill(fullRect)
            return buffer
        }

        // خلفية مشهد اللعبة (تدرج سينمائي داكن)
        let bgColors = [
            UIColor(red: 0.08, green: 0.11, blue: 0.17, alpha: 1.0).cgColor,
            UIColor(red: 0.14, green: 0.18, blue: 0.24, alpha: 1.0).cgColor,
            UIColor(red: 0.05, green: 0.07, blue: 0.10, alpha: 1.0).cgColor
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: 0, y: height),
                options: []
            )
        }

        // شريطا المشهد السينمائي (Cinematic Letterbox Bars)
        if scene.isCinematicLetterbox {
            UIColor.black.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: width, height: 115))
            UIRectFill(CGRect(x: 0, y: height - 165, width: width, height: 165))
        }

        // رسم عناصر واجهة اللعبة غير الحوارية (للوضع الثاني: ملء شاشة اللعبة)
        drawHUDBlock(text: scene.missionTitle, rect: CGRect(x: 70, y: 130, width: 620, height: 48), fontSize: 28, color: .systemYellow)
        drawHUDBlock(text: scene.missionObjective, rect: CGRect(x: 70, y: 184, width: 780, height: 42), fontSize: 23, color: .white)
        drawHUDBlock(text: scene.weaponName, rect: CGRect(x: 1210, y: 130, width: 640, height: 44), fontSize: 23, color: .cyan)
        drawHUDBlock(text: scene.vehicleName, rect: CGRect(x: 1210, y: 182, width: 640, height: 42), fontSize: 22, color: .green)
        drawHUDBlock(text: scene.phoneMessage, rect: CGRect(x: 70, y: 245, width: 820, height: 44), fontSize: 22, color: .orange)
        drawHUDBlock(text: scene.locationName, rect: CGRect(x: 1360, y: 245, width: 490, height: 40), fontSize: 22, color: .white)
        drawHUDBlock(text: scene.promptHint, rect: CGRect(x: 70, y: 740, width: 920, height: 42), fontSize: 22, color: .lightGray)

        // محاكاة الظهور التدريجي للجمل (Typewriter Effect) في أول 4 نبضات من المشهد
        let progressiveLine: String
        if tick <= 2 && scene.dialogueLine.count > 24 {
            let cutIndex = scene.dialogueLine.index(scene.dialogueLine.startIndex, offsetBy: scene.dialogueLine.count / 2)
            progressiveLine = String(scene.dialogueLine[..<cutIndex])
        } else {
            progressiveLine = scene.dialogueLine
        }

        // رسم الحوار الإنجليزي في أسفل الشاشة ليقرأه Apple Vision OCR
        drawSubtitleBlock(
            text: progressiveLine,
            rect: CGRect(x: 220, y: 845, width: 1480, height: 56),
            fontSize: 33
        )

        if let secondary = scene.secondaryDialogueLine, tick >= 3 {
            drawSubtitleBlock(
                text: secondary,
                rect: CGRect(x: 220, y: 912, width: 1480, height: 56),
                fontSize: 31
            )
        }

        return buffer
    }

    private static func drawHUDBlock(text: String, rect: CGRect, fontSize: CGFloat, color: UIColor) {
        guard !text.isEmpty else { return }
        let bgPath = UIBezierPath(roundedRect: rect.insetBy(dx: -10, dy: -4), cornerRadius: 8)
        UIColor.black.withAlphaComponent(0.68).setFill()
        bgPath.fill()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize, weight: .bold),
            .foregroundColor: color
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }

    private static func drawSubtitleBlock(text: String, rect: CGRect, fontSize: CGFloat) {
        guard !text.isEmpty else { return }
        let bgPath = UIBezierPath(roundedRect: rect.insetBy(dx: -16, dy: -6), cornerRadius: 10)
        UIColor.black.withAlphaComponent(0.82).setFill()
        bgPath.fill()

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize, weight: .semibold),
            .foregroundColor: UIColor.white,
            .paragraphStyle: paragraph
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }
}
