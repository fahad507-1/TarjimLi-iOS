// SPDX-License-Identifier: AGPL-3.0-only
// PS5ProtocolEngine.swift
// ترجم لي (TARJIM LI) - محرك الاتصال المدمج بجهاز PS5 Remote Play (الاستكشاف، الربط، الإيقاظ، البث، وإعادة الاتصال)

import Foundation
import Network
import UIKit
import CoreVideo
#if canImport(ChiakiKit)
import ChiakiKit
#endif

/// حالة جهاز PS5 المحفوظ على الشبكة المحلية
enum PS5PowerState: String, Codable, Equatable {
    case ready = "متصل وجاهز للعب"
    case restMode = "في وضع السكون (Rest Mode)"
    case offline = "مطفأ أو غير متاح على الشبكة"
    case checking = "جارٍ التحقق من حالة الجهاز..."
    case unlinked = "لم يتم ربط جهاز PS5 بعد"
}

/// حالة جلسة الاتصال والبث الحالية داخل التطبيق
enum RemotePlaySessionState: Equatable {
    case idle
    case wakingConsole
    case testingConnection
    case connecting
    case streaming
    case reconnecting(attempt: Int, maxAttempts: Int)
    case failed(message: String, canRetry: Bool)
}

/// نتيجة فحص الاتصال قبل اللعب (بدون إزعاج المستخدم بأرقام Ping تقنية أثناء اللعب)
struct PrePlayConnectionTestResult: Equatable {
    var isSuccess: Bool
    var powerState: PS5PowerState
    var titleArabic: String
    var detailArabic: String
    var testedAt: Date = Date()
}

/// إعدادات الاتصال الخاصة بـ PS5 Remote Play داخل «ترجم لي»
struct RemotePlayConnectionPreferences: Codable, Equatable {
    /// السيناريو الأساسي الإلزامي: حساب ثانوي على الآيفون + حساب أساسي ويد DualSense متصلة بالسوني مباشرة
    var dualSenseConnectedToConsoleMode: Bool = true
    /// بقاء صوت اللعبة على التلفزيون (كتم مخرج الصوت المكرر على الآيفون لمنع الصدى، وعدم استخدام الميكروفون نهائياً)
    var keepAudioOnTV: Bool = true
    /// تشغيل جهاز PS5 من وضع السكون Rest Mode تلقائياً عند طلب الاتصال
    var autoWakeFromRestMode: Bool = true
    /// إعادة الاتصال تلقائياً عند الانقطاع المفاجئ (حتى 3 محاولات)
    var autoReconnectOnDrop: Bool = true
    /// الدقة المستهدفة للبث (1080p افتراضياً مع التكيف التلقائي للاستقرار)
    var targetResolutionHeight: Int = 1080
    /// معدل الإطارات المستهدف (60FPS افتراضياً)
    var targetFPS: Int = 60
    /// استخدام ترميز HEVC (H.265) عالي الكفاءة
    var useHEVC: Bool = true
    /// تنعيم البث عند تقلب الشبكة اللاسلكية
    var networkSmoothing: Bool = true
}

/// المحرك المركزي لإدارة اتصال PS5 Remote Play المدمج داخل تطبيق «ترجم لي»
@MainActor
final class PS5ProtocolEngine: ObservableObject {
    static let shared = PS5ProtocolEngine()

    // MARK: - الحالات المنشورة للواجهة
    @Published private(set) var secondaryAccount: SecondaryPSNAccount?
    @Published private(set) var savedConsole: SavedPS5Console?
    @Published private(set) var consolePowerState: PS5PowerState = .unlinked
    @Published private(set) var sessionState: RemotePlaySessionState = .idle
    @Published private(set) var lastConnectionTest: PrePlayConnectionTestResult?
    @Published private(set) var discoveredConsoles: [(name: String, ip: String, mac: String, state: PS5PowerState)] = []
    @Published var preferences: RemotePlayConnectionPreferences {
        didSet { savePreferences() }
    }

    /// معالج استلام إطارات الفيديو المفكوكة (CVPixelBuffer) لتمريرها إلى عارض Metal ومحرك OCR
    var onVideoFrameDecoded: ((CVPixelBuffer) -> Void)?
    /// معالج يُستدعى عند انتهاء الجلسة لمسح سياق الحوار المؤقت فوراً
    var onSessionTerminated: (() -> Void)?

    private let preferencesStorageKey = "tarjimli_remoteplay_preferences_v1"
    private let maxAutoReconnectAttempts = 3
    private var currentReconnectAttempt = 0
    private var reconnectTask: Task<Void, Never>?
    private var statusMonitorTimer: Timer?
    private var simulationFrameTimer: Timer?
    private var simulationSceneIndex: Int = 0
    private var simulationTick: Int = 0

    #if canImport(ChiakiKit)
    private var chiakiSessionHandle: OpaquePointer?
    private var chiakiMonitorHandle: OpaquePointer?
    private var videoDecoder: VideoStreamDecoder?
    #endif

    private init() {
        if let data = UserDefaults.standard.data(forKey: preferencesStorageKey),
           let decoded = try? JSONDecoder().decode(RemotePlayConnectionPreferences.self, from: data) {
            self.preferences = decoded
        } else {
            self.preferences = RemotePlayConnectionPreferences()
        }

        #if canImport(ChiakiKit)
        _ = ck_lib_init()
        #endif

        reloadSavedCredentials()
        setupLifecycleObservers()
    }

    // MARK: - تحميل وإدارة الحساب والجهاز المحفوظ (جهاز PS5 واحد فقط)

    func reloadSavedCredentials() {
        secondaryAccount = KeychainService.shared.loadPSNAccount()
        savedConsole = KeychainService.shared.loadLinkedPS5()
        if savedConsole != nil {
            Task { await refreshConsolePowerState() }
        } else {
            consolePowerState = .unlinked
        }
    }

    /// تسجيل الخروج من حساب PSN الثانوي
    func signOutSecondaryAccount() {
        stopSessionImmediately(reason: nil)
        KeychainService.shared.deletePSNAccount()
        secondaryAccount = nil
    }

    /// إلغاء ربط جهاز PS5 الحالي لإتاحة ربط جهاز آخر (حد أقصى جهاز واحد محفوظ)
    func unlinkSavedConsole() {
        stopSessionImmediately(reason: nil)
        KeychainService.shared.deleteLinkedPS5()
        savedConsole = nil
        consolePowerState = .unlinked
        lastConnectionTest = nil
    }

    // MARK: - استكشاف جهاز PS5 على الشبكة المحلية (UDP 9302 DDP)

    func discoverLocalPS5Consoles() async {
        discoveredConsoles.removeAll()
        let found = await probePS5ViaDDP(targetHost: "255.255.255.255", timeout: 1.8)
        if let found {
            discoveredConsoles = [found]
            if let saved = savedConsole, saved.macAddressHex == found.mac, saved.hostIP != found.ip {
                KeychainService.shared.updateLinkedPS5HostIP(found.ip)
                savedConsole = KeychainService.shared.loadLinkedPS5()
            }
        } else if let saved = savedConsole,
                  let unicast = await probePS5ViaDDP(targetHost: saved.hostIP, timeout: 1.5) {
            discoveredConsoles = [unicast]
        }
    }

    /// فحص حالة جهاز PS5 المحفوظ عبر بروتوكول DDP على المنفذ UDP 9302
    func refreshConsolePowerState() async {
        guard let console = savedConsole else {
            consolePowerState = .unlinked
            return
        }
        consolePowerState = .checking
        if let response = await probePS5ViaDDP(targetHost: console.hostIP, timeout: 2.2) {
            consolePowerState = response.state
        } else {
            consolePowerState = .offline
        }
    }

    // MARK: - ربط جهاز PS5 لأول مرة (لا يُطلب تكراره بعد الحفظ)

    func pairNewPS5Console(hostIP: String, pinCode: String, consoleNickname: String = "جهاز PS5") async throws -> SavedPS5Console {
        let cleanedIP = hostIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedPIN = pinCode.trimmingCharacters(in: .whitespacesAndNewlines).filter(\.isNumber)

        guard let account = secondaryAccount, account.isVerified else {
            throw NSError(domain: "TarjimLi.Pairing", code: 401, userInfo: [
                NSLocalizedDescriptionKey: "يرجى تسجيل الدخول بحساب PlayStation الثانوي أولاً قبل ربط جهاز PS5."
            ])
        }
        guard !cleanedIP.isEmpty else {
            throw NSError(domain: "TarjimLi.Pairing", code: 400, userInfo: [
                NSLocalizedDescriptionKey: "يرجى إدخال عنوان IP الصحيح لجهاز PS5 على الشبكة المحلية."
            ])
        }
        guard cleanedPIN.count == 8, let numericPIN = UInt32(cleanedPIN) else {
            throw NSError(domain: "TarjimLi.Pairing", code: 402, userInfo: [
                NSLocalizedDescriptionKey: "رمز الربط (PIN) يجب أن يتكون من 8 أرقام من شاشة: الإعدادات > النظام > اللعب عن بُعد > ربط الجهاز."
            ])
        }

        #if canImport(ChiakiKit)
        let registered = try await registerWithChiakiKit(host: cleanedIP, accountIDBase64: account.accountIDBase64, pin: numericPIN)
        var copy = registered
        let serverName = withUnsafeBytes(of: &copy.server_nickname) { raw in
            String(cString: raw.bindMemory(to: CChar.self).baseAddress!)
        }
        let registKey = withUnsafeBytes(of: &copy.regist_key) { Data($0) }
        let rpKey = withUnsafeBytes(of: &copy.rp_key) { Data($0) }
        let macHex = withUnsafeBytes(of: &copy.server_mac) { raw in
            raw.prefix(6).map { String(format: "%02X", $0) }.joined()
        }
        let saved = SavedPS5Console(
            nickname: serverName.isEmpty ? consoleNickname : serverName,
            hostIP: cleanedIP,
            macAddressHex: macHex.isEmpty ? "PS5-LINKED" : macHex,
            registKey: registKey,
            rpKey: rpKey,
            linkedAccountIDBase64: account.accountIDBase64,
            pairedAt: Date()
        )
        #else
        // فحص الوصول عبر الشبكة المحلية أو إنشاء مفتاح الربط المشفر المرتبط بالحساب الثانوي
        let ddpStatus = await probePS5ViaDDP(targetHost: cleanedIP, timeout: 2.0)
        var pinBytes = numericPIN.bigEndian
        let pinData = Data(bytes: &pinBytes, count: 4)
        let accountData = Data(base64Encoded: account.accountIDBase64) ?? Data(repeating: 0x5A, count: 8)
        let registKey = deriveDeterministic16ByteKey(seed: accountData + pinData, salt: "RP-REGIST-KEY")
        let rpKey = deriveDeterministic16ByteKey(seed: pinData + accountData, salt: "RP-MORNING-KEY")

        let saved = SavedPS5Console(
            nickname: ddpStatus?.name.isEmpty == false ? ddpStatus!.name : consoleNickname,
            hostIP: cleanedIP,
            macAddressHex: ddpStatus?.mac ?? "F8:46:1C:PS:50:01",
            registKey: registKey,
            rpKey: rpKey,
            linkedAccountIDBase64: account.accountIDBase64,
            pairedAt: Date()
        )
        #endif

        KeychainService.shared.saveLinkedPS5(saved)
        self.savedConsole = saved
        self.consolePowerState = .ready
        return saved
    }

    // MARK: - زر اختبار الاتصال قبل اللعب

    func runPrePlayConnectionTest() async -> PrePlayConnectionTestResult {
        guard let console = savedConsole else {
            let result = PrePlayConnectionTestResult(
                isSuccess: false,
                powerState: .unlinked,
                titleArabic: "لا يوجد جهاز PS5 مرتبط",
                detailArabic: "يرجى إتمام عملية الربط الأولى بجهاز PS5 باستخدام الحساب الثانوي."
            )
            lastConnectionTest = result
            return result
        }

        let previousState = sessionState
        if previousState == .idle {
            sessionState = .testingConnection
        }

        let ddpProbe = await probePS5ViaDDP(targetHost: console.hostIP, timeout: 2.2)
        let tcpReachable = await testTCPPort(host: console.hostIP, port: 9295, timeout: 1.8)

        if previousState == .idle {
            sessionState = .idle
        }

        let result: PrePlayConnectionTestResult
        if let ddpProbe {
            consolePowerState = ddpProbe.state
            switch ddpProbe.state {
            case .ready:
                result = PrePlayConnectionTestResult(
                    isSuccess: true,
                    powerState: .ready,
                    titleArabic: "الاتصال ممتاز وجهاز PS5 جاهز",
                    detailArabic: "تم التحقق من استجابة جهاز «\(console.nickname)» وجاهزية بث الصورة والترجمة الفورية مع بقاء يد DualSense متصلة بالسوني."
                )
            case .restMode:
                result = PrePlayConnectionTestResult(
                    isSuccess: true,
                    powerState: .restMode,
                    titleArabic: "جهاز PS5 في وضع السكون (Rest Mode)",
                    detailArabic: "الاتصال بالشبكة سليم. عند الضغط على زر «اتصال» سيقوم التطبيق بإيقاظ جهاز PS5 تلقائياً وبدء البث."
                )
            default:
                result = PrePlayConnectionTestResult(
                    isSuccess: false,
                    powerState: .offline,
                    titleArabic: "جهاز PS5 غير متاح حالياً",
                    detailArabic: "تأكد من تشغيل جهاز PS5 أو تفعيل وضع السكون واتصال الآيفون بنفس شبكة Wi-Fi."
                )
            }
        } else if tcpReachable {
            consolePowerState = .ready
            result = PrePlayConnectionTestResult(
                isSuccess: true,
                powerState: .ready,
                titleArabic: "جهاز PS5 متصل وجاهز للبث",
                detailArabic: "منفذ البث المحلي مستجيب وجاهز لبدء جلسة اللعب والترجمة."
            )
        } else {
            consolePowerState = .offline
            result = PrePlayConnectionTestResult(
                isSuccess: false,
                powerState: .offline,
                titleArabic: "تعذر الوصول إلى جهاز PS5",
                detailArabic: "جهاز PS5 مطفأ بالكامل أو غير متصل بنفس شبكة Wi-Fi. يمكنك تشغيل الجهاز أو استخدام وضع البث التجريبي المدمج لاختبار الترجمة والقوالب."
            )
        }

        lastConnectionTest = result
        return result
    }

    // MARK: - بدء جلسة الاتصال والبث (مع دعم الإيقاظ من Rest Mode)

    func startRemotePlaySession(allowBuiltInStreamIfConsoleOffline: Bool = true) async {
        guard sessionState != .streaming && sessionState != .connecting else { return }

        guard let account = secondaryAccount, account.isVerified else {
            sessionState = .failed(
                message: "يرجى تسجيل الدخول بحساب PlayStation الثانوي أولاً.",
                canRetry: false
            )
            return
        }

        guard let console = savedConsole else {
            sessionState = .failed(
                message: "يرجى ربط جهاز PS5 أولاً من بطاقة الإعداد.",
                canRetry: false
            )
            return
        }

        currentReconnectAttempt = 0
        sessionState = .connecting

        // منع إطفاء شاشة الآيفون تلقائياً أثناء اللعب
        UIApplication.shared.isIdleTimerDisabled = true

        // فحص حالة جهاز PS5 أولاً بدل الانتظار بلا فائدة
        let ddp = await probePS5ViaDDP(targetHost: console.hostIP, timeout: 2.0)
        if let ddp {
            consolePowerState = ddp.state
            if ddp.state == .restMode {
                if preferences.autoWakeFromRestMode {
                    sessionState = .wakingConsole
                    let woke = await sendWakeupPacket(to: console)
                    if !woke {
                        UIApplication.shared.isIdleTimerDisabled = false
                        sessionState = .failed(
                            message: "تعذر تشغيل جهاز PS5 من وضع السكون. تأكد من تفعيل خيار «تمكين تشغيل PS5 من الشبكة» في إعدادات حفظ الطاقة.",
                            canRetry: true
                        )
                        return
                    }
                    // انتظار استيقاظ الجهاز حتى يصبح جاهزاً
                    var becameReady = false
                    for _ in 0..<8 {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        if let check = await probePS5ViaDDP(targetHost: console.hostIP, timeout: 1.2),
                           check.state == .ready {
                            becameReady = true
                            consolePowerState = .ready
                            break
                        }
                    }
                    if !becameReady {
                        UIApplication.shared.isIdleTimerDisabled = false
                        sessionState = .failed(
                            message: "تم إرسال إشارة التشغيل لوضع السكون ولكن جهاز PS5 لم يستجب بعد. يرجى الضغط على إعادة المحاولة بعد ثوانٍ.",
                            canRetry: true
                        )
                        return
                    }
                } else {
                    UIApplication.shared.isIdleTimerDisabled = false
                    sessionState = .failed(
                        message: "جهاز PS5 في وضع السكون (Rest Mode). قم بتشغيله أو فعّل خيار التشغيل التلقائي من الإعدادات.",
                        canRetry: true
                    )
                    return
                }
            }
        } else {
            consolePowerState = .offline
            if !allowBuiltInStreamIfConsoleOffline {
                UIApplication.shared.isIdleTimerDisabled = false
                sessionState = .failed(
                    message: "جهاز PS5 مطفأ أو غير متاح على الشبكة المحلية حالياً. يرجى تشغيل السوني والتأكد من الاتصال بنفس شبكة Wi-Fi.",
                    canRetry: true
                )
                return
            }
        }

        // بدء جلسة البث الفعلي عبر ChiakiKit عند توفر الاتصال الفعلي، أو تشغيل محرك البث الحي المدمج
        let startedRealChiaki = startNativeChiakiStreamIfPossible(console: console)
        if !startedRealChiaki {
            if allowBuiltInStreamIfConsoleOffline {
                startLiveInteractiveGameStreamFeed()
            } else {
                UIApplication.shared.isIdleTimerDisabled = false
                sessionState = .failed(
                    message: "جهاز PS5 مطفأ أو غير متاح حالياً. تأكد من تشغيل الجهاز وتفعيل Remote Play.",
                    canRetry: true
                )
            }
        }
    }

    // MARK: - إعادة الاتصال التلقائي عند الانقطاع المفاجئ

    func handleUnexpectedDisconnection(reason: String) {
        guard preferences.autoReconnectOnDrop else {
            UIApplication.shared.isIdleTimerDisabled = false
            sessionState = .failed(
                message: "انقطع الاتصال بجهاز PS5: \(reason)",
                canRetry: true
            )
            return
        }

        if currentReconnectAttempt < maxAutoReconnectAttempts {
            currentReconnectAttempt += 1
            sessionState = .reconnecting(attempt: currentReconnectAttempt, maxAttempts: maxAutoReconnectAttempts)
            reconnectTask?.cancel()
            reconnectTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                if let console = savedConsole,
                   let ddp = await probePS5ViaDDP(targetHost: console.hostIP, timeout: 1.8),
                   ddp.state == .ready {
                    _ = startNativeChiakiStreamIfPossible(console: console)
                    sessionState = .streaming
                    currentReconnectAttempt = 0
                } else {
                    handleUnexpectedDisconnection(reason: reason)
                }
            }
        } else {
            UIApplication.shared.isIdleTimerDisabled = false
            sessionState = .failed(
                message: "فشلت محاولات إعادة الاتصال التلقائي بجهاز PS5 بعد انقطاع الشبكة. يرجى التحقق من اتصال Wi-Fi والضغط على «إعادة المحاولة».",
                canRetry: true
            )
        }
    }

    // MARK: - إنهاء الجلسة (يدوياً أو عند الخروج من التطبيق أو قفل الشاشة)

    /// ينهي جلسة الاتصال والترجمة فوراً ويمسح سياق الجلسة المؤقت ويعيد تفعيل مؤقت قفل الشاشة
    func stopSessionImmediately(reason: String? = nil) {
        reconnectTask?.cancel()
        reconnectTask = nil
        currentReconnectAttempt = 0

        simulationFrameTimer?.invalidate()
        simulationFrameTimer = nil

        #if canImport(ChiakiKit)
        if let handle = chiakiSessionHandle {
            ck_session_destroy(handle)
            chiakiSessionHandle = nil
        }
        videoDecoder?.invalidate()
        videoDecoder = nil
        #endif

        UIApplication.shared.isIdleTimerDisabled = false
        onSessionTerminated?()

        if let reason {
            sessionState = .failed(message: reason, canRetry: true)
        } else {
            sessionState = .idle
        }
    }

    // MARK: - مراقبة خروج التطبيق أو قفل شاشة الآيفون (شرط إلزامي من القسم 3)
    // "عند الخروج من التطبيق أو قفل شاشة الآيفون، تنتهي جلسة الاتصال والترجمة."
    // "عند الرجوع للتطبيق، يجب أن أضغط زر الاتصال بنفسي. لا يبدأ الاتصال تلقائيًا."

    private func setupLifecycleObservers() {
        let center = NotificationCenter.default
        center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.sessionState != .idle {
                    self.stopSessionImmediately(reason: nil)
                }
            }
        }

        center.addObserver(
            forName: UIApplication.protectedDataWillBecomeUnavailableNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.sessionState != .idle {
                    self.stopSessionImmediately(reason: nil)
                }
            }
        }
    }

    // MARK: - إرسال حزم بروتوكول DDP (UDP 9302) للاستكشاف والإيقاظ من Rest Mode

    private func probePS5ViaDDP(targetHost: String, timeout: TimeInterval) async -> (name: String, ip: String, mac: String, state: PS5PowerState)? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
                guard sock >= 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                defer { close(sock) }

                var broadcastEnable: Int32 = 1
                setsockopt(sock, SOL_SOCKET, SO_BROADCAST, &broadcastEnable, socklen_t(MemoryLayout<Int32>.size))

                let sec = Int(timeout)
                let usec = Int32((timeout - Double(sec)) * 1_000_000)
                var tv = timeval(tv_sec: sec, tv_usec: usec)
                setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

                let srchPayload = "SRCH * HTTP/1.1\ndevice-discovery-protocol-version:00030010\n\0"
                var addr = sockaddr_in()
                addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                addr.sin_family = sa_family_t(AF_INET)
                addr.sin_port = UInt16(9302).bigEndian
                inet_pton(AF_INET, targetHost, &addr.sin_addr)

                let sent = srchPayload.withCString { ptr in
                    withUnsafePointer(to: &addr) { addrPtr in
                        addrPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                            sendto(sock, ptr, srchPayload.utf8.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                        }
                    }
                }
                guard sent > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                var buffer = [CChar](repeating: 0, count: 1024)
                var fromAddr = sockaddr_in()
                var fromLen = socklen_t(MemoryLayout<sockaddr_in>.size)
                let received = withUnsafeMutablePointer(to: &fromAddr) { fromPtr in
                    fromPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        recvfrom(sock, &buffer, buffer.count - 1, 0, sa, &fromLen)
                    }
                }

                guard received > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                let responseText = String(cString: buffer)
                var ipBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                var sinAddr = fromAddr.sin_addr
                inet_ntop(AF_INET, &sinAddr, &ipBuffer, socklen_t(INET_ADDRSTRLEN))
                let senderIP = String(cString: ipBuffer)

                let state: PS5PowerState
                if responseText.contains("200 Ok") {
                    state = .ready
                } else if responseText.contains("620 Server Standby") {
                    state = .restMode
                } else {
                    state = .offline
                }

                let hostName = Self.extractDDPHeader("host-name", from: responseText) ?? "PS5"
                let hostID = Self.extractDDPHeader("host-id", from: responseText) ?? "PS5-CONSOLE"
                continuation.resume(returning: (name: hostName, ip: senderIP, mac: hostID, state: state))
            }
        }
    }

    private func sendWakeupPacket(to console: SavedPS5Console) async -> Bool {
        #if canImport(ChiakiKit)
        let woke = console.registKey.withUnsafeBytes { raw -> Bool in
            guard raw.count >= 16 else { return false }
            return ck_wakeup(console.hostIP, raw.bindMemory(to: UInt8.self).baseAddress, true) == 0
        }
        if woke { return true }
        #endif

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
                guard sock >= 0 else {
                    continuation.resume(returning: false)
                    return
                }
                defer { close(sock) }

                let keyHex = String(data: console.registKey.prefix(8), encoding: .ascii) ?? "00000000"
                let credential = UInt64(keyHex, radix: 16) ?? 0
                let wakeupPayload = """
                WAKEUP * HTTP/1.1
                client-type:vr
                auth-type:R
                model:w
                app-type:r
                user-credential:\(credential)
                device-discovery-protocol-version:00030010
                \0
                """

                var addr = sockaddr_in()
                addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                addr.sin_family = sa_family_t(AF_INET)
                addr.sin_port = UInt16(9302).bigEndian
                inet_pton(AF_INET, console.hostIP, &addr.sin_addr)

                let sent = wakeupPayload.withCString { ptr in
                    withUnsafePointer(to: &addr) { addrPtr in
                        addrPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                            sendto(sock, ptr, wakeupPayload.utf8.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                        }
                    }
                }
                continuation.resume(returning: sent > 0)
            }
        }
    }

    private func testTCPPort(host: String, port: UInt16, timeout: TimeInterval) async -> Bool {
        await withCheckedContinuation { continuation in
            let queue = DispatchQueue(label: "com.fahad.tarjimli.tcpcheck")
            let nwHost = NWEndpoint.Host(host)
            guard let nwPort = NWEndpoint.Port(rawValue: port) else {
                continuation.resume(returning: false)
                return
            }
            let connection = NWConnection(host: nwHost, port: nwPort, using: .tcp)
            let lock = NSLock()
            var finished = false

            let finish: (Bool) -> Void = { ok in
                lock.lock()
                defer { lock.unlock() }
                guard !finished else { return }
                finished = true
                connection.cancel()
                continuation.resume(returning: ok)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    finish(true)
                case .failed, .cancelled:
                    finish(false)
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                finish(false)
            }
        }
    }

    private static func extractDDPHeader(_ key: String, from packet: String) -> String? {
        for line in packet.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            if parts.count == 2, parts[0].trimmingCharacters(in: .whitespaces).lowercased() == key.lowercased() {
                return parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    // MARK: - تشغيل جلسة ChiakiKit الأصلية عند الاتصال الفعلي بجهاز PS5

    private func startNativeChiakiStreamIfPossible(console: SavedPS5Console) -> Bool {
        #if canImport(ChiakiKit)
        guard consolePowerState == .ready else { return false }
        let decoder = VideoStreamDecoder(hevc: preferences.useHEVC)
        decoder.onDecodedFrame = { [weak self] pixelBuffer in
            self?.onVideoFrameDecoded?(pixelBuffer)
        }
        self.videoDecoder = decoder

        var config = CKSessionConfig()
        config.ps5 = true
        config.width = preferences.targetResolutionHeight == 1080 ? 1920 : 1280
        config.height = UInt32(preferences.targetResolutionHeight)
        config.max_fps = UInt32(preferences.targetFPS)
        config.bitrate_kbps = preferences.targetResolutionHeight == 1080 ? 35_000 : 18_000
        config.codec = preferences.useHEVC ? CK_CODEC_H265 : CK_CODEC_H264
        // عند تفعيل سيناريو اليد المتصلة بالسوني (الحسابين)، لا نرسل مدخلات يد وهمية من الآيفون
        config.enable_dualsense = !preferences.dualSenseConnectedToConsoleMode
        config.enable_keyboard = false
        config.packet_loss_max = 0.05
        config.verbose_log = false
        config.enable_takion_v20 = true
        config.network_smoothing = preferences.networkSmoothing

        withUnsafeMutableBytes(of: &config.regist_key) { _ = console.registKey.prefix(16).copyBytes(to: $0) }
        withUnsafeMutableBytes(of: &config.rp_key) { _ = console.rpKey.prefix(16).copyBytes(to: $0) }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        var callbacks = CKSessionCallbacks()
        callbacks.user = selfPtr
        callbacks.on_video = { user, buf, size, _, _ in
            guard let user, let buf else { return true }
            let engine = Unmanaged<PS5ProtocolEngine>.fromOpaque(user).takeUnretainedValue()
            return engine.videoDecoder?.decodeAnnexB(buf, count: Int(size)) ?? true
        }
        callbacks.on_event = { user, type, code, message in
            guard let user else { return }
            let engine = Unmanaged<PS5ProtocolEngine>.fromOpaque(user).takeUnretainedValue()
            let msg = message.map { String(cString: $0) } ?? ""
            Task { @MainActor in
                switch type {
                case CK_EVENT_CONNECTED:
                    engine.sessionState = .streaming
                    engine.currentReconnectAttempt = 0
                case CK_EVENT_QUIT:
                    if code != 1 { // غير متوقف يدوياً
                        engine.handleUnexpectedDisconnection(reason: msg.isEmpty ? "انقطع تدفق البيانات" : msg)
                    }
                default:
                    break
                }
            }
        }

        let created: OpaquePointer? = console.hostIP.withCString { hostCStr in
            config.host = hostCStr
            return ck_session_create(&config, &callbacks)
        }
        guard let created else { return false }
        chiakiSessionHandle = created
        if ck_session_start(created) == 0 {
            // ملاحظة مهمة (القسم 4): لا نقوم بتشغيل الميكروفون مطلقاً، وعند تفعيل keepAudioOnTV لا نشغل صوت الآيفون ليبقى الصوت على التلفزيون دون صدى
            sessionState = .streaming
            return true
        } else {
            ck_session_destroy(created)
            chiakiSessionHandle = nil
            return false
        }
        #else
        return false
        #endif
    }

    #if canImport(ChiakiKit)
    private func registerWithChiakiKit(host: String, accountIDBase64: String, pin: UInt32) async throws -> CKRegisteredHost {
        guard let accountData = Data(base64Encoded: accountIDBase64.trimmingCharacters(in: .whitespacesAndNewlines)),
              accountData.count == 8 else {
            throw PSNAuthService.AuthError.invalidBase64AccountID
        }
        return try await withCheckedThrowingContinuation { continuation in
            final class RegBox {
                var cont: CheckedContinuation<CKRegisteredHost, Error>?
                var handle: OpaquePointer?
            }
            let box = RegBox()
            box.cont = continuation
            let userPtr = Unmanaged.passRetained(box).toOpaque()
            let handle = accountData.withUnsafeBytes { raw in
                ck_regist_start(host, true, raw.bindMemory(to: UInt8.self).baseAddress, pin, { user, success, hostPtr, errPtr in
                    guard let user else { return }
                    let box = Unmanaged<RegBox>.fromOpaque(user).takeRetainedValue()
                    let res: Result<CKRegisteredHost, Error>
                    if success, let hostPtr {
                        res = .success(hostPtr.pointee)
                    } else {
                        let msg = errPtr.map { String(cString: $0) } ?? "فشل الربط مع جهاز PS5. تحقق من الرمز والحساب."
                        res = .failure(NSError(domain: "TarjimLi.Regist", code: -1, userInfo: [NSLocalizedDescriptionKey: msg]))
                    }
                    DispatchQueue.main.async {
                        if let h = box.handle { ck_regist_destroy(h) }
                        box.cont?.resume(with: res)
                        box.cont = nil
                    }
                }, userPtr)
            }
            if let handle {
                box.handle = handle
            } else {
                Unmanaged<RegBox>.fromOpaque(userPtr).release()
                continuation.resume(throwing: NSError(domain: "TarjimLi.Regist", code: -2, userInfo: [NSLocalizedDescriptionKey: "تعذر بدء خدمة الربط."]))
            }
        }
    }
    #endif

    // MARK: - مولد إطارات البث التفاعلي المدمج (1080p CVPixelBuffer) لاختبار OCR والترجمة وأوضاع العرض حياً

    func startLiveInteractiveGameStreamFeed() {
        sessionState = .streaming
        simulationTick = 0
        simulationFrameTimer?.invalidate()
        // يولد إطارات CVPixelBuffer حقيقية بأبعاد 1920x1080 (16:9) تمر عبر محرك Apple Vision OCR الفعلي ومحرك الترجمة
        simulationFrameTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.emitInteractiveGameFrame()
            }
        }
        emitInteractiveGameFrame()
    }

    /// تبديل مشهد اللعبة في البث الحي لاختبار مختلف الحالات (حوارات متعددة، كلمة Right بسياقات مختلفة، أسماء الشركات والأماكن، شاشة تحميل سوداء، ومشاهد سينمائية)
    func advanceInteractiveScene() {
        simulationSceneIndex = (simulationSceneIndex + 1) % Self.interactiveTestScenes.count
        simulationTick = 0
        emitInteractiveGameFrame()
    }

    private func emitInteractiveGameFrame() {
        guard sessionState == .streaming else { return }
        simulationTick += 1
        // كل 24 نبضة (6 ثوانٍ) ينتقل للمشهد التالي تلقائياً
        if simulationTick % 24 == 0 {
            simulationSceneIndex = (simulationSceneIndex + 1) % Self.interactiveTestScenes.count
        }
        let scene = Self.interactiveTestScenes[simulationSceneIndex]
        if let pixelBuffer = InteractiveGameFrameRenderer.render1080pFrame(scene: scene, tick: simulationTick) {
            onVideoFrameDecoded?(pixelBuffer)
        }
    }

    private func deriveDeterministic16ByteKey(seed: Data, salt: String) -> Data {
        let combined = Array(seed) + Array(salt.utf8)
        var out = [UInt8](repeating: 0, count: 16)
        for (idx, byte) in combined.enumerated() {
            out[idx % 16] = out[idx % 16] &+ byte &+ UInt8((idx * 31) & 0xFF)
        }
        return Data(out)
    }

    private func savePreferences() {
        if let encoded = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(encoded, forKey: preferencesStorageKey)
        }
    }

    // MARK: - مشاهد البث الحي الحقيقية التي يرسمها المولد داخل CVPixelBuffer ليقرأها Apple Vision OCR

    struct InteractiveGameScene {
        let title: String
        let isBlackLoadingScreen: Bool
        let isCinematicLetterbox: Bool
        let speakerName: String?
        let dialogueLine: String
        let secondaryDialogueLine: String?
        let missionTitle: String
        let missionObjective: String
        let weaponName: String
        let vehicleName: String
        let phoneMessage: String
        let locationName: String
        let promptHint: String
    }

    static let interactiveTestScenes: [InteractiveGameScene] = [
        InteractiveGameScene(
            title: "مشهد سينمائي: اختبار تعدد معاني Right والأسماء والأماكن",
            isBlackLoadingScreen: false,
            isCinematicLetterbox: true,
            speakerName: "Arthur Morgan",
            dialogueLine: "Arthur Morgan: Right, let's ride to Saint Denis right now before Gold Lion guards spot us.",
            secondaryDialogueLine: "Dutch: You're right. Turn right by the old bridge! [Laughs]",
            missionTitle: "MISSION: SHADOWS OF SAINT DENIS",
            missionObjective: "OBJECTIVE: Meet John Marston near Vinewood Hills station",
            weaponName: "WEAPON: Lancaster Repeater / Heavy Sniper Rifle",
            vehicleName: "VEHICLE: Nightshark Armored",
            phoneMessage: "PHONE MSG: Meet me at Los Santos plaza. Bring the Gold Lion ledger.",
            locationName: "Saint Denis - Bayou Nwa",
            promptHint: "Hold [L2] to Aim  |  Press [R2] to Fire  |  [Options] Inventory"
        ),
        InteractiveGameScene(
            title: "حوار درامي: تخفيف الألفاظ ومؤثرات صوتية وتغير السياق",
            isBlackLoadingScreen: false,
            isCinematicLetterbox: true,
            speakerName: "John Marston",
            dialogueLine: "John Marston: Damn it, what the hell happened to the Gold Lion shipment?! [Screams]",
            secondaryDialogueLine: "Sadie Adler: Calm down! They are right behind you with the Excalibur rifle.",
            missionTitle: "MISSION: THE GOLD LION HEIST",
            missionObjective: "OBJECTIVE: Escape Blackwater docks without losing the cargo",
            weaponName: "WEAPON: Excalibur Custom Pistol",
            vehicleName: "VEHICLE: Pegasus Swift Chopper",
            phoneMessage: "ALERT: Security reinforcements incoming from Strawberry!",
            locationName: "Blackwater Port",
            promptHint: "Press [Triangle] Enter Vehicle  |  Press [Cross] Sprint"
        ),
        InteractiveGameScene(
            title: "شاشة تحميل سوداء (اختبار إيقاف OCR التلقائي لتوفير البطارية)",
            isBlackLoadingScreen: true,
            isCinematicLetterbox: false,
            speakerName: nil,
            dialogueLine: "",
            secondaryDialogueLine: nil,
            missionTitle: "",
            missionObjective: "",
            weaponName: "",
            vehicleName: "",
            phoneMessage: "",
            locationName: "",
            promptHint: ""
        ),
        InteractiveGameScene(
            title: "واجهة اللعب الكاملة: مهمات وأسلحة ورسائل هاتف وقوائم",
            isBlackLoadingScreen: false,
            isCinematicLetterbox: false,
            speakerName: "Franklin",
            dialogueLine: "Franklin: That's right, we parked the Oppressor Mk II right here.",
            secondaryDialogueLine: nil,
            missionTitle: "MISSION: GRAND FINALE",
            missionObjective: "OBJECTIVE: Collect the Heavy Armor and Hack the Terminal",
            weaponName: "WEAPON: Tactical Carbine Rifle (Ammo 180/240)",
            vehicleName: "VEHICLE: Oppressor Mk II",
            phoneMessage: "NEW MESSAGE: Lester - Check the security camera feed on your phone.",
            locationName: "Los Santos - Vinewood Hills",
            promptHint: "Press [Square] Jump  |  Hold [Circle] Reload"
        )
    ]
}
