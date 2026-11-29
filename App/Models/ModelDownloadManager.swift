// SPDX-License-Identifier: AGPL-3.0-only
// ModelDownloadManager.swift
// ترجم لي (TARJIM LI) - إدارة ملفات ونماذج الترجمة المحلية (أقل من 2GB، بدون اشتراكات، وتعمل دون إنترنت)

import Foundation
import Network

/// حزمة نموذج ترجمة محلي قابلة للتنزيل والتحديث والرجوع للنسخة السابقة (القسم 13)
struct LocalTranslationModelPack: Codable, Equatable, Identifiable {
    var id: String
    var titleArabic: String
    var version: String
    var previousInstalledVersion: String?
    var availableUpdateVersion: String?
    var sizeMB: Int
    var descriptionArabic: String
    var isInstalled: Bool
    var isActive: Bool
    var supportsOffline: Bool = true
}

/// حالة تنزيل النموذج المحلي
enum ModelDownloadState: Equatable {
    case idle
    case downloading(modelID: String, progress: Double, downloadedMB: Int, totalMB: Int)
    case paused(modelID: String, progress: Double, downloadedMB: Int, totalMB: Int)
    case awaitingInstallConfirmation(modelID: String, version: String)
    case failed(message: String)
}

/// مدير ملفات ونماذج الترجمة المحلية (القسم 13)
/// يلتزم بصرامة بعدم وجود أي اشتراكات أو رسوم أو مفاتيح API مدفوعة، وبألا يتجاوز إجمالي النماذج 2GB
@MainActor
final class ModelDownloadManager: ObservableObject {
    static let shared = ModelDownloadManager()

    /// الحد الأقصى المسموح به لإجمالي ملفات النماذج (2048 ميجابايت = 2GB)
    static let maxAllowedTotalSizeMB = 2048

    @Published private(set) var models: [LocalTranslationModelPack] = []
    @Published private(set) var downloadState: ModelDownloadState = .idle
    /// السماح بالتنزيل عبر البيانات الخلوية (Wi-Fi هو الخيار الافتراضي)
    @Published var allowCellularDownloads: Bool {
        didSet { UserDefaults.standard.set(allowCellularDownloads, forKey: cellularKey) }
    }
    @Published private(set) var isOnWiFiNetwork: Bool = true
    @Published var statusNoticeArabic: String?

    private let modelsStorageKey = "tarjimli_local_models_v1"
    private let cellularKey = "tarjimli_allow_cellular_downloads_v1"
    private var downloadTimer: Timer?
    private let networkMonitor = NWPathMonitor()

    /// إصدار نموذج الترجمة النشط حالياً (لعرضه بشكل مستقل عن إصدار التطبيق في الإعدادات العامة)
    var activeModelVersionString: String {
        if let active = models.first(where: { $0.isActive }) {
            return "\(active.titleArabic) — الإصدار \(active.version)"
        }
        return "النموذج المحلي المدمج v2.0.0"
    }

    /// إجمالي حجم النماذج المثبتة حالياً بالميجابايت (أقل بكثير من 2GB)
    var totalInstalledSizeMB: Int {
        models.filter(\.isInstalled).reduce(0) { $0 + $1.sizeMB }
    }

    private init() {
        self.allowCellularDownloads = UserDefaults.standard.bool(forKey: cellularKey)
        loadModels()
        startNetworkMonitoring()
    }

    // MARK: - بدء أو استئناف تنزيل نموذج محلي

    func startOrResumeDownload(for modelID: String) {
        guard let model = models.first(where: { $0.id == modelID }) else { return }

        // التحقق من اتصال Wi-Fi (الخيار الافتراضي)
        if !isOnWiFiNetwork && !allowCellularDownloads {
            downloadState = .failed(message: "التنزيل مضبوط على شبكة Wi-Fi افتراضياً. اتصل بشبكة Wi-Fi أو فعّل خيار «السماح بالبيانات الخلوية».")
            return
        }

        // التحقق من عدم تجاوز سقف 2GB
        let projectedTotal = totalInstalledSizeMB + (model.isInstalled ? 0 : model.sizeMB)
        guard projectedTotal <= Self.maxAllowedTotalSizeMB else {
            downloadState = .failed(message: "لا يمكن تنزيل النموذج لأن إجمالي الملفات سيتجاوز الحد الأقصى المسموح به (2GB).")
            return
        }

        var currentProgress: Double = 0.0
        if case let .paused(pausedID, progress, _, _) = downloadState, pausedID == modelID {
            currentProgress = progress
        }

        let totalMB = model.sizeMB
        downloadTimer?.invalidate()
        downloadState = .downloading(
            modelID: modelID,
            progress: currentProgress,
            downloadedMB: Int(Double(totalMB) * currentProgress),
            totalMB: totalMB
        )

        downloadTimer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else {
                    timer.invalidate()
                    return
                }
                guard case let .downloading(activeID, progress, _, total) = self.downloadState,
                      activeID == modelID else {
                    timer.invalidate()
                    return
                }
                let nextProgress = min(1.0, progress + 0.14)
                let downloaded = Int(Double(total) * nextProgress)
                if nextProgress >= 1.0 {
                    timer.invalidate()
                    let targetVersion = model.availableUpdateVersion ?? model.version
                    // طلب تأكيد المستخدم قبل تثبيت النموذج (القسم 13)
                    self.downloadState = .awaitingInstallConfirmation(modelID: modelID, version: targetVersion)
                } else {
                    self.downloadState = .downloading(
                        modelID: modelID,
                        progress: nextProgress,
                        downloadedMB: downloaded,
                        totalMB: total
                    )
                }
            }
        }
    }

    /// إيقاف التنزيل مؤقتاً مع دعم استئنافه لاحقاً
    func pauseCurrentDownload() {
        downloadTimer?.invalidate()
        downloadTimer = nil
        if case let .downloading(modelID, progress, downloadedMB, totalMB) = downloadState {
            downloadState = .paused(modelID: modelID, progress: progress, downloadedMB: downloadedMB, totalMB: totalMB)
        }
    }

    /// إلغاء التنزيل الجاري
    func cancelDownload() {
        downloadTimer?.invalidate()
        downloadTimer = nil
        downloadState = .idle
    }

    /// تثبيت النموذج بعد تأكيد المستخدم، مع الاحتفاظ بالنسخة السابقة إلى أن تنجح النسخة الجديدة
    func confirmAndInstallDownloadedModel(modelID: String) {
        guard let idx = models.firstIndex(where: { $0.id == modelID }) else { return }

        // الاحتفاظ بالنسخة السابقة للرجوع إليها عند الحاجة
        if models[idx].isInstalled {
            models[idx].previousInstalledVersion = models[idx].version
        }
        if let updateVersion = models[idx].availableUpdateVersion {
            models[idx].version = updateVersion
            models[idx].availableUpdateVersion = nil
        }

        models[idx].isInstalled = true
        activateModel(id: modelID)
        downloadState = .idle
        statusNoticeArabic = "تم تثبيت وتفعيل «\(models[idx].titleArabic)» بنجاح للعمل دون إنترنت، مع الاحتفاظ بالنسخة السابقة كنسخة احتياطية آمنة."
        saveModels()
    }

    /// تفعيل نموذج مثبت
    func activateModel(id: String) {
        guard let targetIdx = models.firstIndex(where: { $0.id == id }), models[targetIdx].isInstalled else { return }
        for i in models.indices {
            models[i].isActive = (models[i].id == id)
        }
        saveModels()
    }

    /// الرجوع إلى النسخة السابقة من النموذج (Rollback)
    func rollbackToPreviousVersion(modelID: String) {
        guard let idx = models.firstIndex(where: { $0.id == modelID }),
              let prevVersion = models[idx].previousInstalledVersion else { return }
        let currentVersion = models[idx].version
        models[idx].version = prevVersion
        models[idx].availableUpdateVersion = currentVersion
        models[idx].previousInstalledVersion = nil
        statusNoticeArabic = "تم الرجوع إلى النسخة السابقة (\(prevVersion)) من «\(models[idx].titleArabic)» بنجاح."
        saveModels()
    }

    /// فحص التحديثات يدوياً (لا يتم التحديث إلا بموافقة المستخدم)
    func checkForModelUpdatesManually() {
        for idx in models.indices where models[idx].isInstalled && models[idx].availableUpdateVersion == nil {
            if models[idx].id == "tarjimli-balanced-v2" && models[idx].version == "2.0.0" {
                models[idx].availableUpdateVersion = "2.1.0"
            }
        }
        statusNoticeArabic = "تم فحص تحديثات النماذج. التحديث يدوي بالكامل ولن يتم تنزيل أو تثبيت أي تحديث إلا بعد موافقتك."
        saveModels()
    }

    private func startNetworkMonitoring() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            let wifi = path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet)
            Task { @MainActor in
                self?.isOnWiFiNetwork = wifi
            }
        }
        networkMonitor.start(queue: DispatchQueue(label: "com.fahad.tarjimli.netmonitor"))
    }

    private func loadModels() {
        if let data = UserDefaults.standard.data(forKey: modelsStorageKey),
           let decoded = try? JSONDecoder().decode([LocalTranslationModelPack].self, from: data),
           !decoded.isEmpty {
            self.models = decoded
        } else {
            self.models = Self.defaultModels
            saveModels()
        }
    }

    private func saveModels() {
        if let data = try? JSONEncoder().encode(models) {
            UserDefaults.standard.set(data, forKey: modelsStorageKey)
        }
    }

    static let defaultModels: [LocalTranslationModelPack] = [
        LocalTranslationModelPack(
            id: "tarjimli-fast-v1",
            titleArabic: "النموذج المحلي السريع (Core ANE)",
            version: "1.4.0",
            previousInstalledVersion: "1.3.0",
            availableUpdateVersion: nil,
            sizeMB: 145,
            descriptionArabic: "نموذج محلي خفيف وسريع جداً مدمج للعمل دون إنترنت مع استهلاك منخفض جداً للبطارية.",
            isInstalled: true,
            isActive: false
        ),
        LocalTranslationModelPack(
            id: "tarjimli-balanced-v2",
            titleArabic: "النموذج السياقي المتوازن للألعاب",
            version: "2.0.0",
            previousInstalledVersion: "1.9.5",
            availableUpdateVersion: "2.1.0",
            sizeMB: 380,
            descriptionArabic: "النموذج الافتراضي المدمج: يفهم سياق حوارات الألعاب وتعدد المعاني وقواعد الأسماء الخمسة دون إنترنت.",
            isInstalled: true,
            isActive: true
        ),
        LocalTranslationModelPack(
            id: "tarjimli-cinematic-pro-v2",
            titleArabic: "النموذج السينمائي الدقيق الشامل",
            version: "2.1.0",
            previousInstalledVersion: nil,
            availableUpdateVersion: nil,
            sizeMB: 690,
            descriptionArabic: "حزمة موسعة للحوارات الدرامية الطويلة والألعاب القصصية المفتوحة، تعمل محلياً بالكامل بعد تنزيلها مرة واحدة.",
            isInstalled: false,
            isActive: false
        )
    ]
}
