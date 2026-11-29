// SPDX-License-Identifier: AGPL-3.0-only
// BiometricAuthService.swift
// ترجم لي (TARJIM LI) - حماية وقفل القوالب المخصصة باستخدام بصمة الوجه (Face ID)

import Foundation
import LocalAuthentication

/// خدمة التحقق الحيوي عبر Face ID / رمز القفل لحماية قوالب مظهر الترجمة من التعديل أو الحذف
final class BiometricAuthService {
    static let shared = BiometricAuthService()

    private init() {}

    /// هل يدعم الجهاز التحقق عبر Face ID أو البصمة؟
    var isBiometricsAvailable: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    /// نوع التحقق الحيوي المدعوم على الجهاز
    var biometricTypeArabicName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "Touch ID"
        default:
            return "رمز قفل الجهاز"
        }
    }

    /// طلب التحقق عبر Face ID (أو رمز الجهاز كبديل آمن) لفتح أو تعديل قالب محمي
    @MainActor
    func authenticate(reason: String = "يرجى التحقق عبر Face ID لفتح القالب المحمي أو تعديله") async -> (success: Bool, errorMessage: String?) {
        let context = LAContext()
        context.localizedCancelTitle = "إلغاء"
        context.localizedFallbackTitle = "استخدام رمز الدخول"

        var authError: NSError?
        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &authError) else {
            return (false, "التحقق عبر Face ID غير مفعل على هذا الآيفون. يرجى تفعيله من إعدادات النظام.")
        }

        do {
            let granted = try await context.evaluatePolicy(policy, localizedReason: reason)
            return (granted, granted ? nil : "لم يكتمل التحقق من الهوية.")
        } catch {
            return (false, "فشل التحقق عبر Face ID: \(error.localizedDescription)")
        }
    }
}
