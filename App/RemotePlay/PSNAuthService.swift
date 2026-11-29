// SPDX-License-Identifier: AGPL-3.0-only
// PSNAuthService.swift
// ترجم لي (TARJIM LI) - تسجيل الدخول الرسمي بحساب PlayStation الثانوي واستخراج معرف الحساب بأمان

import Foundation
import WebKit
import SwiftUI

/// خدمة المصادقة الرسمية مع PlayStation Network لاستخراج معرف الحساب الثانوي (8-byte Base64 ID)
/// لا تطلب هذه الخدمة كلمة المرور داخل التطبيق ولا تخزنها مطلقاً، بل تتم المصادقة عبر بوابة Sony الرسمية
enum PSNAuthService {
    static let clientID = "ba495a24-818c-472b-b12d-ff231c1b5745"
    private static let clientSecret = "mvaiZkRsAsI1IBkY"
    static let redirectPrefix = "https://remoteplay.dl.playstation.net/remoteplay/redirect"
    private static let tokenURL = URL(string: "https://auth.api.sonyentertainmentnetwork.com/2.0/oauth/token")!
    private static let scope = "psn:clientapp referenceDataService:countryConfig.read pushNotification:webSocket.desktop.connect sessionManager:remotePlaySession.system.update"

    enum AuthError: LocalizedError {
        case missingRedirectCode
        case invalidBase64AccountID
        case serverRejected(String)

        var errorDescription: String? {
            switch self {
            case .missingRedirectCode:
                return "لم يتم العثور على رمز التفويض من صفحة تسجيل الدخول. يرجى المحاولة مرة أخرى."
            case .invalidBase64AccountID:
                return "معرف حساب PSN غير صالح. يجب أن يكون نص Base64 مكوناً من 8 بايت (12 حرفاً ينتهي بـ =)."
            case .serverRejected(let detail):
                return "تعذر إتمام المصادقة مع خادم PlayStation: \(detail)"
            }
        }
    }

    /// رابط تسجيل الدخول الرسمي لبوابة Sony OAuth2
    static var officialLoginURL: URL {
        var components = URLComponents(string: "https://auth.api.sonyentertainmentnetwork.com/2.0/oauth/authorize")!
        components.queryItems = [
            .init(name: "service_entity", value: "urn:service-entity:psn"),
            .init(name: "response_type", value: "code"),
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: redirectPrefix),
            .init(name: "scope", value: scope),
            .init(name: "request_locale", value: "ar_AE"),
            .init(name: "ui", value: "pr"),
            .init(name: "service_logo", value: "ps"),
            .init(name: "layout_type", value: "popup"),
            .init(name: "smcid", value: "remoteplay"),
            .init(name: "prompt", value: "always"),
            .init(name: "PlatformPrivacyWs1", value: "minimal"),
            .init(name: "duid", value: generateDeviceUID())
        ]
        return components.url!
    }

    private static func generateDeviceUID() -> String {
        let bytes = (0..<16).map { _ in UInt8.random(in: .min ... .max) }
        return "0000000700410080" + bytes.map { String(format: "%02x", $0) }.joined()
    }

    /// استخراج رمز التفويض (Authorization Code) من رابط إعادة التوجيه الرسمي
    static func extractCode(fromRedirect url: URL) -> String? {
        guard url.absoluteString.hasPrefix(redirectPrefix) else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "code" })?
            .value
    }

    /// استخراج الرمز من رابط ملصق من متصفح Safari عند استخدام مفتاح المرور (Passkey)
    static func extractCode(fromPastedText text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let url = URL(string: trimmed), let code = extractCode(fromRedirect: url), !code.isEmpty {
            return code
        }
        if let range = trimmed.range(of: "code=") {
            let sub = trimmed[range.upperBound...].prefix { $0 != "&" && $0 != "#" && !$0.isWhitespace }
            return sub.isEmpty ? nil : (String(sub).removingPercentEncoding ?? String(sub))
        }
        return nil
    }

    /// تبديل رمز التفويض المؤقت بمعرف الحساب الرقمي (8 بايت Base64) وحفظه فوراً في Keychain
    static func exchangeCodeForSecondaryAccount(code: String, customLabel: String = "حساب PSN الثانوي") async throws -> SecondaryPSNAccount {
        var form = URLComponents()
        form.queryItems = [
            .init(name: "grant_type", value: "authorization_code"),
            .init(name: "code", value: code),
            .init(name: "scope", value: scope),
            .init(name: "redirect_uri", value: redirectPrefix)
        ]

        var tokenRequest = URLRequest(url: tokenURL)
        tokenRequest.httpMethod = "POST"
        tokenRequest.setValue(basicAuthHeader, forHTTPHeaderField: "Authorization")
        tokenRequest.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        tokenRequest.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)

        let tokenResponse = try await performJSONRequest(tokenRequest)
        guard let accessToken = tokenResponse["access_token"] as? String else {
            throw AuthError.serverRejected("لم يتم استلام رمز الجلسة المؤقت")
        }

        var infoRequest = URLRequest(url: tokenURL.appendingPathComponent(accessToken))
        infoRequest.setValue(basicAuthHeader, forHTTPHeaderField: "Authorization")
        infoRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let infoResponse = try await performJSONRequest(infoRequest)
        let numericUserID: UInt64?
        if let strID = infoResponse["user_id"] as? String {
            numericUserID = UInt64(strID)
        } else {
            numericUserID = (infoResponse["user_id"] as? NSNumber)?.uint64Value
        }

        guard let numericUserID else {
            throw AuthError.serverRejected("لم يتم العثور على معرف المستخدم الرقمي")
        }

        let base64ID = encodeNumericUserID(numericUserID)
        let onlineID = (infoResponse["online_id"] as? String) ?? customLabel
        let account = SecondaryPSNAccount(
            accountIDBase64: base64ID,
            displayName: onlineID,
            linkedAt: Date()
        )
        KeychainService.shared.savePSNAccount(account)
        return account
    }

    /// تحويل المعرف الرقمي (64-bit Little Endian) إلى Base64 (8 بايت) المتوافق مع بروتوكول Remote Play
    static func encodeNumericUserID(_ userID: UInt64) -> String {
        withUnsafeBytes(of: userID.littleEndian) { Data($0) }.base64EncodedString()
    }

    /// التحقق من صحة معرف Base64 مدخل يدوياً وحفظه في Keychain
    static func saveManualAccountID(base64ID: String, displayName: String) throws -> SecondaryPSNAccount {
        let cleaned = base64ID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw = Data(base64Encoded: cleaned), raw.count == 8 else {
            throw AuthError.invalidBase64AccountID
        }
        let account = SecondaryPSNAccount(
            accountIDBase64: cleaned,
            displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "حساب PSN الثانوي" : displayName,
            linkedAt: Date()
        )
        KeychainService.shared.savePSNAccount(account)
        return account
    }

    private static var basicAuthHeader: String {
        "Basic " + Data("\(clientID):\(clientSecret)".utf8).base64EncodedString()
    }

    private static func performJSONRequest(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let detail = (json["error_description"] as? String) ?? (json["error"] as? String) ?? "HTTP \(http.statusCode)"
            throw AuthError.serverRejected(detail)
        }
        return json
    }
}

/// نافذة WebView الرسمية لتسجيل الدخول في PlayStation Network دون اطلاع التطبيق على كلمة المرور
struct PSNOAuthWebView: UIViewRepresentable {
    let url: URL
    let onCodeReceived: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCodeReceived: onCodeReceived)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onCodeReceived: (String) -> Void
        private var didDeliver = false

        init(onCodeReceived: @escaping (String) -> Void) {
            self.onCodeReceived = onCodeReceived
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url,
               let code = PSNAuthService.extractCode(fromRedirect: url),
               !didDeliver {
                didDeliver = true
                decisionHandler(.cancel)
                onCodeReceived(code)
                return
            }
            decisionHandler(.allow)
        }
    }
}
