// SPDX-License-Identifier: AGPL-3.0-only
// KeychainService.swift
// ترجم لي (TARJIM LI) - إدارة التخزين المشفر والآمن لبيانات حساب PSN الثانوي ومفاتيح جهاز PS5

import Foundation
import Security

/// نموذج بيانات حساب PlayStation الثانوي المحفوظ بأمان داخل Keychain
struct SecondaryPSNAccount: Codable, Equatable {
    /// المعرف الرقمي المشفر بصيغة Base64 (8 بايت) المستخدم في بروتوكول Remote Play
    var accountIDBase64: String
    /// الاسم الظاهر أو معرف الحساب الثانوي (مثل Secondary_Reader_PSN)
    var displayName: String
    /// تاريخ تسجيل الدخول
    var linkedAt: Date
    /// هل تم التحقق من صلاحية المعرف؟
    var isVerified: Bool {
        guard let data = Data(base64Encoded: accountIDBase64.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return false
        }
        return data.count == 8
    }
}

/// نموذج جهاز PS5 الوحيد المحفوظ في التطبيق بعد أول عملية ربط
struct SavedPS5Console: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    /// اسم جهاز PS5 كما يظهر في الشبكة (مثل PS5-Fahad)
    var nickname: String
    /// عنوان IP المحلي لجهاز PS5
    var hostIP: String
    /// عنوان MAC الخاص بالجهاز لتتبعه عند تغير الـ IP تلقائياً
    var macAddressHex: String
    /// مفتاح التسجيل (16 بايت) الخاص ببروتوكول Remote Play والإيقاظ من Rest Mode
    var registKey: Data
    /// مفتاح التشفير الصباحي (16 بايت - rp_key / morning) لبروتوكول Takion
    var rpKey: Data
    /// معرف الحساب الثانوي المرتبط بهذا الجهاز
    var linkedAccountIDBase64: String
    /// تاريخ أول عملية ربط ناجحة
    var pairedAt: Date
    /// هل يدعم الجهاز التشغيل من وضع السكون؟
    var supportsRestModeWake: Bool = true
}

/// خدمة Keychain لحفظ واسترجاع وحذف بيانات PSN ومفاتيح جهاز PS5 دون تخزين أي كلمات مرور نصية
final class KeychainService {
    static let shared = KeychainService()

    private let serviceIdentifier = "com.fahad.tarjimli.keychain"
    private let psnAccountKey = "psn_secondary_account_v1"
    private let ps5ConsoleKey = "ps5_single_linked_console_v1"

    private init() {}

    // MARK: - إدارة حساب PSN الثانوي

    /// حفظ حساب PSN الثانوي بأمان في Keychain (لا يتم تخزين كلمة المرور إطلاقاً)
    @discardableResult
    func savePSNAccount(_ account: SecondaryPSNAccount) -> Bool {
        guard let encoded = try? JSONEncoder().encode(account) else { return false }
        return writeData(encoded, forKey: psnAccountKey)
    }

    /// قراءة حساب PSN الثانوي المحفوظ
    func loadPSNAccount() -> SecondaryPSNAccount? {
        guard let data = readData(forKey: psnAccountKey) else { return nil }
        return try? JSONDecoder().decode(SecondaryPSNAccount.self, from: data)
    }

    /// تسجيل الخروج وحذف بيانات حساب PSN الثانوي من Keychain
    @discardableResult
    func deletePSNAccount() -> Bool {
        deleteData(forKey: psnAccountKey)
    }

    // MARK: - إدارة جهاز PS5 الوحيد المرتبط

    /// حفظ جهاز PS5 الوحيد بعد أول عملية ربط ناجحة (يستبدل أي جهاز سابق لضمان ربط جهاز واحد فقط)
    @discardableResult
    func saveLinkedPS5(_ console: SavedPS5Console) -> Bool {
        guard let encoded = try? JSONEncoder().encode(console) else { return false }
        return writeData(encoded, forKey: ps5ConsoleKey)
    }

    /// استرجاع جهاز PS5 المحفوظ
    func loadLinkedPS5() -> SavedPS5Console? {
        guard let data = readData(forKey: ps5ConsoleKey) else { return nil }
        return try? JSONDecoder().decode(SavedPS5Console.self, from: data)
    }

    /// تحديث عنوان IP لجهاز PS5 المحفوظ عند تغيره في الشبكة المحلية دون إعادة الربط
    @discardableResult
    func updateLinkedPS5HostIP(_ newIP: String) -> Bool {
        guard var console = loadLinkedPS5() else { return false }
        console.hostIP = newIP
        return saveLinkedPS5(console)
    }

    /// إلغاء ربط جهاز PS5 وحذف مفاتيحه المشفرة من Keychain
    @discardableResult
    func deleteLinkedPS5() -> Bool {
        deleteData(forKey: ps5ConsoleKey)
    }

    /// مسح جميع بيانات Keychain عند إعادة ضبط التطبيق بالكامل
    func wipeAllSecureCredentials() {
        _ = deletePSNAccount()
        _ = deleteLinkedPS5()
    }

    // MARK: - عمليات Security Framework الأساسية

    private func writeData(_ data: Data, forKey accountKey: String) -> Bool {
        deleteData(forKey: accountKey)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: accountKey,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    private func readData(forKey accountKey: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: accountKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    @discardableResult
    private func deleteData(forKey accountKey: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: accountKey
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
