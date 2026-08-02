import SwiftUI

/// The legal documents the App Store requires, shipped inside the app so they are
/// readable offline and cannot silently change under the user.
enum LegalDoc: String, CaseIterable, Identifiable, Hashable {
    case privacy = "privacy-policy"
    case terms = "terms-of-use"
    case acknowledgements = "acknowledgements"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .privacy:          return "Privacy Policy"
        case .terms:            return "Terms of Use"
        case .acknowledgements: return "Acknowledgements"
        }
    }

    var symbol: String {
        switch self {
        case .privacy:          return "hand.raised.fill"
        case .terms:            return "doc.text.fill"
        case .acknowledgements: return "heart.text.square.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .privacy:          return "What Etiqo stores, and what it doesn't"
        case .terms:            return "The deal, in plain English"
        case .acknowledgements: return "Open source and data we build on"
        }
    }
}

struct LegalDocumentView: View {
    let doc: LegalDoc
    @State private var blocks: [MDBlock] = []
    @State private var missing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                if missing {
                    EmptyStateView(
                        symbol: "doc.questionmark",
                        title: "Not available",
                        message: "This document couldn't be loaded. Please contact us and we'll put it right."
                    )
                } else {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        block.view
                    }
                }
                Color.clear.frame(height: 24)
            }
            .cuGutter()
            .padding(.top, CU.S.sm)
        }
        .background(CU.C.surface0)
        .navigationTitle(doc.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { load() }
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: doc.rawValue, withExtension: "md"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            missing = true
            return
        }
        blocks = MDBlock.parse(text)
    }
}

// MARK: - A small Markdown renderer
//
// SwiftUI's built-in markdown handles inline styling but not headings or lists, and these
// documents are mostly headings and lists. This covers exactly what the documents use.

struct MDBlock {
    enum Kind { case h1, h2, h3, paragraph, bullet, numbered(Int), rule, quote }
    let kind: Kind
    let text: String

    @ViewBuilder
    var view: some View {
        switch kind {
        case .h1:
            Text(inline)
                .font(.system(size: 27, weight: .heavy, design: .rounded))
                .foregroundStyle(CU.C.text)
                .padding(.top, CU.S.md)
                .padding(.bottom, 2)
        case .h2:
            Text(inline)
                .font(.cuHeading)
                .foregroundStyle(CU.C.text)
                .padding(.top, CU.S.md)
                .padding(.bottom, 2)
        case .h3:
            Text(inline)
                .font(.cuSubhead)
                .foregroundStyle(CU.C.text)
                .padding(.top, CU.S.xs)
        case .paragraph:
            Text(inline)
                .font(.cuBody)
                .foregroundStyle(CU.C.textSoft)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        case .bullet:
            HStack(alignment: .top, spacing: CU.S.xs) {
                Text("•").font(.cuBody).foregroundStyle(CU.C.brand)
                Text(inline)
                    .font(.cuBody).foregroundStyle(CU.C.textSoft)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 2)
        case .numbered(let n):
            HStack(alignment: .top, spacing: CU.S.xs) {
                Text("\(n).").font(.cuBodyMedium).foregroundStyle(CU.C.brand)
                Text(inline)
                    .font(.cuBody).foregroundStyle(CU.C.textSoft)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 2)
        case .quote:
            HStack(alignment: .top, spacing: CU.S.sm) {
                Capsule().fill(CU.C.brand).frame(width: 3)
                Text(inline)
                    .font(.cuCallout).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
        case .rule:
            Divider().padding(.vertical, CU.S.xs)
        }
    }

    /// Bold and italic still work through AttributedString.
    private var inline: AttributedString {
        (try? AttributedString(markdown: text,
                               options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    static func parse(_ raw: String) -> [MDBlock] {
        var out: [MDBlock] = []
        var paragraph: [String] = []
        var counter = 0

        func flush() {
            let joined = paragraph.joined(separator: " ").trimmingCharacters(in: .whitespaces)
            if !joined.isEmpty { out.append(MDBlock(kind: .paragraph, text: joined)) }
            paragraph.removeAll()
        }

        for line in raw.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: .whitespaces)

            if t.isEmpty { flush(); counter = 0; continue }
            if t.hasPrefix("# ") { flush(); counter = 0; out.append(.init(kind: .h1, text: String(t.dropFirst(2)))); continue }
            if t.hasPrefix("## ") { flush(); counter = 0; out.append(.init(kind: .h2, text: String(t.dropFirst(3)))); continue }
            if t.hasPrefix("### ") { flush(); counter = 0; out.append(.init(kind: .h3, text: String(t.dropFirst(4)))); continue }
            if t == "---" || t == "***" { flush(); counter = 0; out.append(.init(kind: .rule, text: "")); continue }
            if t.hasPrefix("> ") { flush(); out.append(.init(kind: .quote, text: String(t.dropFirst(2)))); continue }
            if t.hasPrefix("- ") || t.hasPrefix("* ") { flush(); out.append(.init(kind: .bullet, text: String(t.dropFirst(2)))); continue }
            if let m = t.range(of: #"^\d+\.\s"#, options: .regularExpression) {
                flush(); counter += 1
                out.append(.init(kind: .numbered(counter), text: String(t[m.upperBound...])))
                continue
            }
            paragraph.append(t)
        }
        flush()
        return out
    }
}
