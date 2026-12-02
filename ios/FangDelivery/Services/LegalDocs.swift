import Foundation
import SwiftUI

/// Legal documents (Terms of Service, Privacy Policy, personal-data consent under RK Law No. 94-V).
/// The site comes from `LEGAL_BASE_URL` (Config/Base.xcconfig); `version` goes to the backend on sign-up
/// so it can prove which edition the user accepted — bump it whenever the texts change.
enum LegalDocs {
    static let version = "2026-12-02"

    enum Doc: String, CaseIterable {
        case terms, privacy, consent
        var titleKey: String { "legal_" + rawValue }
        var icon: String { self == .privacy ? "lock.fill" : "doc.text.fill" }
    }

    static var baseURL: String {
        let v = (Bundle.main.object(forInfoDictionaryKey: "LegalBaseURL") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return (v.isEmpty || v.hasPrefix("$(")) ? "https://lowlight.kz" : v
    }

    static func url(_ doc: Doc) -> URL {
        URL(string: baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/" + doc.rawValue)!
    }

    /// "I accept the {terms:Terms} and …" → text with tappable links to the documents
    static func attributed(_ template: String, linkColor: Color) -> AttributedString {
        var out = AttributedString()
        let ns = template as NSString
        let regex = try! NSRegularExpression(pattern: #"\{(terms|privacy|consent):([^}]*)\}"#)
        var last = 0
        for m in regex.matches(in: template, range: NSRange(location: 0, length: ns.length)) {
            if m.range.location > last {
                out += AttributedString(ns.substring(with: NSRange(location: last, length: m.range.location - last)))
            }
            var link = AttributedString(ns.substring(with: m.range(at: 2)))
            if let doc = Doc(rawValue: ns.substring(with: m.range(at: 1))) { link.link = url(doc) }
            link.foregroundColor = linkColor
            link.font = .system(size: 13, weight: .semibold)
            out += link
            last = m.range.location + m.range.length
        }
        if last < ns.length { out += AttributedString(ns.substring(from: last)) }
        return out
    }
}
