import SwiftUI
import UIKit

/// Claude's Markdown at reading size (CODE-READ-1, CODE-ASK-5; lane threads T2): headings, paragraphs, lists with
/// nesting and task boxes, quotes, rules, code blocks in SF Mono on a quiet ground, and tables drawn as tables (a wide
/// one scrolls sideways inside its own block; the page never does). Each block takes the direction of its own words, so
/// an Arabic paragraph reads right to left next to an English one, and code always reads left to right. Inline
/// styling (bold, emphasis, code, links) comes from Foundation's Markdown parser; blocks are parsed here.
struct CodeMarkdown: View {
    let text: String
    /// A first heading equal to the card's title is not drawn twice.
    var skipHeading: String?
    /// Body size; plans and replies read at the same size.
    var size: CGFloat = 16
    @Environment(\.palette) private var palette

    var body: some View {
        let blocks = MarkdownBlocks.parse(text, skipHeading: skipHeading)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, b in
                MarkdownBlockView(block: b, size: size, first: i == 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Blocks

enum MarkdownBlock: Hashable {
    case heading(level: Int, text: String)
    case para(String)
    /// One list item; nesting by depth (0 is the outer list), so nested lists need no tree.
    case item(depth: Int, marker: String, task: Bool?, text: String)
    case code(lang: String?, text: String)
    case quote([MarkdownBlock])
    case table(MarkdownTable)
    case rule
}

struct MarkdownTable: Hashable {
    enum Align: Hashable { case leading, center, trailing }
    var header: [String]
    var align: [Align]
    var rows: [[String]]
    var columns: Int { header.count }
}

enum MarkdownBlocks {
    @MainActor private static var cache: [String: [MarkdownBlock]] = [:]

    @MainActor static func parse(_ text: String, skipHeading: String? = nil) -> [MarkdownBlock] {
        let key = (skipHeading ?? "") + "\u{0}" + text
        if let hit = cache[key] { return hit }
        let out = blocks(text.components(separatedBy: "\n"), skipHeading: skipHeading)
        if cache.count > 300 { cache = [:] }
        cache[key] = out
        return out
    }

    private static func isFence(_ s: String) -> Bool { s.hasPrefix("```") || s.hasPrefix("~~~") }

    private static func listItem(_ raw: String) -> (indent: Int, marker: String, task: Bool?, text: String)? {
        let indent = raw.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        let line = raw.drop { $0 == " " || $0 == "\t" }
        var marker: String
        var rest: Substring
        if let f = line.first, "-*+".contains(f), line.dropFirst().first == " " {
            marker = "•"
            rest = line.dropFirst(2)
        } else {
            let digits = line.prefix { $0.isNumber }
            guard !digits.isEmpty, digits.count <= 4 else { return nil }
            let after = line.dropFirst(digits.count)
            guard let p = after.first, p == "." || p == ")", after.dropFirst().first == " " else { return nil }
            marker = digits + "."
            rest = after.dropFirst(2)
        }
        var task: Bool?
        if rest.hasPrefix("[ ] ") { task = false; rest = rest.dropFirst(4) }
        else if rest.hasPrefix("[x] ") || rest.hasPrefix("[X] ") { task = true; rest = rest.dropFirst(4) }
        if task != nil { marker = "" }
        return (indent, marker, task, String(rest).trimmingCharacters(in: .whitespaces))
    }

    /// `| a | b |` into its cells; a `|` inside backticks or escaped stays in the cell.
    static func cells(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|"), !s.hasSuffix("\\|") { s.removeLast() }
        var out: [String] = []
        var cur = ""
        var inCode = false
        var escaped = false
        for ch in s {
            if escaped { cur.append(ch); escaped = false; continue }
            if ch == "\\" { escaped = true; continue }
            if ch == "`" { inCode.toggle() }
            if ch == "|", !inCode { out.append(cur.trimmingCharacters(in: .whitespaces)); cur = ""; continue }
            cur.append(ch)
        }
        out.append(cur.trimmingCharacters(in: .whitespaces))
        return out
    }

    private static func delimiter(_ line: String) -> [MarkdownTable.Align]? {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.contains("-"), t.allSatisfy({ "|:- \t".contains($0) }) else { return nil }
        let parts = cells(t)
        guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && $0.contains("-") }) else { return nil }
        return parts.map { p in
            let l = p.hasPrefix(":"), r = p.hasSuffix(":")
            return l && r ? .center : r ? .trailing : .leading
        }
    }

    private static func blocks(_ lines: [String], skipHeading: String?) -> [MarkdownBlock] {
        var out: [MarkdownBlock] = []
        var para: [String] = []
        var i = 0
        /// The indent of each open list level, outermost first, so nesting follows the indents the text uses
        /// (Claude nests three spaces under "1." and two under "-"; review F18).
        var listLevels: [Int] = []
        var lastItem: Int?
        func flush() {
            if !para.isEmpty { out.append(.para(para.joined(separator: " "))); para = [] }
        }
        while i < lines.count {
            let raw = lines[i]
            let line = raw.trimmingCharacters(in: .whitespaces)
            // A fenced code block keeps its lines as written, less the fence's own indent.
            if isFence(line) {
                flush(); lastItem = nil
                // The fence's own character and length: only a bare fence of the same character, at least as long,
                // closes it, so a block that shows Markdown with its own fences stays whole (review F18).
                let mark = line.first ?? "`"
                let length = line.prefix { $0 == mark }.count
                let lang = line.dropFirst(length).trimmingCharacters(in: .whitespaces)
                let pad = raw.prefix { $0 == " " }.count
                var body: [String] = []
                i += 1
                func closes(_ l: String) -> Bool {
                    let t = l.trimmingCharacters(in: .whitespaces)
                    return t.count >= length && t.allSatisfy { $0 == mark }
                }
                while i < lines.count, !closes(lines[i]) {
                    var l = Substring(lines[i])
                    var n = 0
                    while n < pad, l.first == " " { l = l.dropFirst(); n += 1 }
                    body.append(String(l))
                    i += 1
                }
                i += 1
                out.append(.code(lang: lang.isEmpty ? nil : lang, text: body.joined(separator: "\n")))
                continue
            }
            if line.isEmpty {
                flush()
                // A blank line inside a list keeps the list going only if the next line is indented or an item.
                if lastItem != nil, i + 1 < lines.count {
                    let next = lines[i + 1]
                    if listItem(next) == nil, !next.hasPrefix("  ") { lastItem = nil; listLevels = [] }
                }
                i += 1
                continue
            }
            // A table: a row of cells, then the delimiter row.
            if line.contains("|"), i + 1 < lines.count, let align = delimiter(lines[i + 1]) {
                let header = cells(line)
                // As GitHub reads them: as many header cells as delimiter cells, and a one-column table only with
                // its pipes, so a sentence holding `a|b` above a rule is not a table (review F18).
                if header.count == align.count, align.count > 1 || lines[i + 1].contains("|") {
                    flush(); lastItem = nil
                    let n = max(header.count, align.count)
                    var rows: [[String]] = []
                    i += 2
                    while i < lines.count {
                        let l = lines[i].trimmingCharacters(in: .whitespaces)
                        guard !l.isEmpty, l.contains("|") else { break }
                        var c = cells(l)
                        if c.count < n { c += Array(repeating: "", count: n - c.count) }
                        rows.append(Array(c.prefix(n)))
                        i += 1
                    }
                    let h = header + Array(repeating: "", count: max(0, n - header.count))
                    let a = align + Array(repeating: MarkdownTable.Align.leading, count: max(0, n - align.count))
                    out.append(.table(MarkdownTable(header: h, align: a, rows: rows)))
                    continue
                }
            }
            if line.hasPrefix("#") {
                let hashes = line.prefix { $0 == "#" }.count
                if hashes <= 6, line.dropFirst(hashes).first == " " {
                    flush(); lastItem = nil
                    var h = line.dropFirst(hashes).trimmingCharacters(in: .whitespaces)
                    while h.hasSuffix("#") { h.removeLast() }
                    h = h.trimmingCharacters(in: .whitespaces)
                    if h != skipHeading { out.append(.heading(level: hashes, text: h)) }
                    i += 1
                    continue
                }
            }
            if line == "---" || line == "***" || line == "___" {
                flush(); lastItem = nil
                out.append(.rule)
                i += 1
                continue
            }
            if line.hasPrefix(">") {
                flush(); lastItem = nil
                var inner: [String] = []
                while i < lines.count {
                    let l = lines[i].trimmingCharacters(in: .whitespaces)
                    guard l.hasPrefix(">") else { break }
                    var rest = l.dropFirst()
                    if rest.first == " " { rest = rest.dropFirst() }
                    inner.append(String(rest))
                    i += 1
                }
                out.append(.quote(blocks(inner, skipHeading: nil)))
                continue
            }
            if let li = listItem(raw) {
                flush()
                // Shallower than a level closes it; deeper than the innermost opens one; within a space is the same.
                while let last = listLevels.last, li.indent < last - 1 { listLevels.removeLast() }
                if let last = listLevels.last {
                    if li.indent > last + 1 { listLevels.append(li.indent) }
                } else {
                    listLevels = [li.indent]
                }
                let depth = max(0, min(4, listLevels.count - 1))
                out.append(.item(depth: depth, marker: li.marker, task: li.task, text: li.text))
                lastItem = out.count - 1
                i += 1
                continue
            }
            // A line under a list item, indented: more of that item.
            if let k = lastItem, raw.hasPrefix(" "), case .item(let d, let m, let t, let txt) = out[k] {
                out[k] = .item(depth: d, marker: m, task: t, text: txt + " " + line)
                i += 1
                continue
            }
            lastItem = nil
            listLevels = []
            para.append(line)
            i += 1
        }
        flush()
        return out
    }

    /// The direction a block's own words read in: code spans and Markdown marks are not words.
    static func rightToLeft(_ s: String) -> Bool {
        var t = s.replacing(/`[^`]*`/, with: "")
        t = t.replacing(/\]\([^)]*\)/, with: "]")
        return CodeWords.isRightToLeft(t)
    }
}

// MARK: - Drawing

private struct MarkdownBlockView: View {
    let block: MarkdownBlock
    let size: CGFloat
    var first = false
    @Environment(\.palette) private var palette

    var body: some View {
        switch block {
        case .heading(let level, let text):
            Text(MarkdownInline.styled(text, size: headingSize(level), medium: true, palette: palette))
                .foregroundStyle(level <= 3 ? palette.head : palette.text)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, first ? 0 : level <= 2 ? 10 : 6)
                .accessibilityAddTraits(.isHeader)
                .ownDirection(text, rtl: MarkdownBlocks.rightToLeft(text))
        case .para(let text):
            Text(MarkdownInline.styled(text, size: size, palette: palette))
                .foregroundStyle(palette.text)
                .lineSpacing(size * 0.22)
                .fixedSize(horizontal: false, vertical: true)
                .ownDirection(text, rtl: MarkdownBlocks.rightToLeft(text))
        case .item(let depth, let marker, let task, let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Group {
                    if let task {
                        Image(systemName: task ? "checkmark.square" : "square")
                            .font(.system(size: size * 0.85)).foregroundStyle(task ? palette.head : palette.quiet)
                            .accessibilityLabel(task ? Text("Done") : Text("Not done"))
                    } else if marker == "•" {
                        // Drawn, not typed: Thmanyah's bullet is a dot too small to find at a glance.
                        Text(verbatim: "0").font(Tok.sans(size)).foregroundStyle(.clear)
                            .overlay {
                                Group {
                                    if depth > 0 { Circle().stroke(palette.quiet, lineWidth: 1.2) } else { Circle().fill(palette.quiet) }
                                }
                                .frame(width: size * 0.34, height: size * 0.34)
                                .offset(y: -size * 0.04)
                            }
                            .accessibilityHidden(true)
                    } else {
                        Text(verbatim: marker)
                            .font(Tok.sans(size * 0.9, medium: true))
                            .foregroundStyle(palette.quiet)
                            .monospacedDigit()
                    }
                }
                .frame(minWidth: marker.count > 2 ? 26 : 16, alignment: .trailing)
                Text(MarkdownInline.styled(text, size: size, palette: palette))
                    .foregroundStyle(palette.text)
                    .lineSpacing(size * 0.22)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, CGFloat(depth) * 18)
            .padding(.top, -4)
            .ownDirection(text, rtl: MarkdownBlocks.rightToLeft(text))
        case .code(let lang, let text):
            MarkdownCodeBlock(lang: lang, text: text)
        case .quote(let inner):
            HStack(alignment: .top, spacing: 12) {
                Rectangle().fill(Tok.tint3).frame(width: 2)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(inner.enumerated()), id: \.offset) { i, b in
                        MarkdownBlockView(block: b, size: size - 0.5, first: i == 0)
                    }
                }
                .foregroundStyle(palette.text)
            }
            .fixedSize(horizontal: false, vertical: true)
            .ownDirection(Self.plain(inner), rtl: MarkdownBlocks.rightToLeft(Self.plain(inner)))
        case .table(let t):
            MarkdownTableView(table: t, size: size)
        case .rule:
            Rectangle().fill(palette.line).frame(height: 1).padding(.vertical, 6)
        }
    }

    private func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: size + 3
        case 2: size + 1.5
        case 3: size + 0.5
        default: size - 1
        }
    }

    static func plain(_ blocks: [MarkdownBlock]) -> String {
        for b in blocks {
            switch b {
            case .para(let t), .heading(_, let t), .item(_, _, _, let t): return t
            default: continue
            }
        }
        return ""
    }
}

/// Inline Markdown: bold in the sans's Medium (Thmanyah has no bold cut), code in SF Mono on a quiet ground, links
/// underlined. Emphasis keeps the regular cut in the heading colour, since there is no italic.
enum MarkdownInline {
    @MainActor static func styled(_ s: String, size: CGFloat, medium: Bool = false, palette: Palette) -> AttributedString {
        var a = (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
        a.font = Tok.sans(size, medium: medium)
        for run in a.runs {
            guard let intent = run.inlinePresentationIntent else { continue }
            if intent.contains(.code) {
                a[run.range].font = .system(size: size * 0.86, design: .monospaced)
                a[run.range].backgroundColor = palette.isNight ? Tok.paper.opacity(0.1) : Tok.tint1
                a[run.range].foregroundColor = palette.head
            } else if intent.contains(.stronglyEmphasized) {
                a[run.range].font = Tok.sans(size, medium: true)
                a[run.range].foregroundColor = palette.head
            } else if intent.contains(.emphasized) {
                a[run.range].foregroundColor = palette.head
            }
            if intent.contains(.strikethrough) { a[run.range].strikethroughStyle = .single }
        }
        for run in a.runs where run.link != nil {
            a[run.range].underlineStyle = .single
            a[run.range].foregroundColor = palette.head
        }
        return a
    }
}

/// A fenced code block: SF Mono on the raised ground with a hairline, its language and Copy on top; long lines scroll
/// sideways inside the block so indentation still reads; past 24 lines it folds, with Show all.
private struct MarkdownCodeBlock: View {
    let lang: String?
    let text: String
    @Environment(\.palette) private var palette
    @State private var open = false
    @State private var copied = false
    static let fold = 24

    var body: some View {
        let lines = text.components(separatedBy: "\n")
        let folded = !open && lines.count > Self.fold + 4
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(verbatim: lang ?? "").font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(palette.quiet)
                Spacer(minLength: 0)
                Button {
                    UIPasteboard.general.string = text
                    copied = true
                } label: {
                    HStack(spacing: 4) {
                        Icon(name: copied ? "checkmark" : "doc.on.doc", size: 13)
                        Text(copied ? "Copied" : "Copy").font(Tok.sans(12, medium: true))
                    }
                    .foregroundStyle(palette.head)
                    .frame(minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(copied ? Text("Copied") : Text("Copy the code"))
            }
            .padding(.leading, 12).padding(.trailing, 10)
            ScrollView(.horizontal, showsIndicators: false) {
                Text(verbatim: folded ? lines.prefix(Self.fold).joined(separator: "\n") : text)
                    .font(.system(size: 12.5, design: .monospaced)).lineSpacing(3)
                    .foregroundStyle(palette.isNight ? Tok.paper : Tok.ink2)
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding(.horizontal, 12).padding(.bottom, folded ? 6 : 12)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            if folded {
                Button { withAnimation(Tok.feedback) { open = true } } label: {
                    HStack(spacing: 6) {
                        Icon(name: "chevron.down", size: 13)
                        Text("Show all \(lines.count) lines").font(Tok.sans(12.5, medium: true))
                    }
                    .foregroundStyle(palette.head)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
            }
        }
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.raised))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
        .environment(\.layoutDirection, .leftToRight)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }
}

/// A Markdown table drawn as a table. Columns size as a browser's auto layout does: their natural width when the table
/// fits; narrowed toward the widest first, down to a readable minimum, when that makes it fit; otherwise capped and the
/// table scrolls sideways inside its block. The header sits on the tint; rows are split by hairlines. An Arabic table
/// lays its columns right to left.
private struct MarkdownTableView: View {
    let table: MarkdownTable
    let size: CGFloat
    @Environment(\.palette) private var palette
    @State private var available: CGFloat = 0

    private var rtl: Bool { MarkdownBlocks.rightToLeft(table.header.joined(separator: " ") + " " + (table.rows.first?.joined(separator: " ") ?? "")) }

    var body: some View {
        // A table wider than its block shows the system's scroll bar for a moment when it appears, the cue that it
        // scrolls sideways (review F17).
        ScrollView(.horizontal, showsIndicators: true) {
            TableLayout(columns: table.columns, available: available, rows: table.rows.count + 1) {
                ForEach(0..<table.columns, id: \.self) { c in cell(table.header[c], column: c, header: true) }
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                    ForEach(0..<table.columns, id: \.self) { c in cell(row[c], column: c, header: false) }
                }
            }
            .background(alignment: .top) {
                // The header's ground and the hairlines between rows are drawn by the layout's own cells; this is
                // the frame.
                RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1)
            }
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .scrollIndicatorsFlash(onAppear: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        .accessibilityElement(children: .contain)
    }

    private func cell(_ s: String, column: Int, header: Bool) -> some View {
        let align = table.align[column]
        let cellSize = header ? size - 2 : size - 1.5
        return Text(MarkdownInline.styled(s, size: cellSize, medium: header, palette: palette))
            .foregroundStyle(header ? palette.head : palette.text)
            .lineSpacing(2)
            .multilineTextAlignment(align == .center ? .center : align == .trailing ? .trailing : .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity,
                   alignment: align == .center ? .top : align == .trailing ? .topTrailing : .topLeading)
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(header ? (palette.isNight ? palette.raised : Tok.tint1) : Color.clear)
            .overlay(alignment: .top) { if !header { Rectangle().fill(palette.line).frame(height: 1) } }
            .layoutValue(key: CellFloor.self, value: Self.codeFloor(s, size: cellSize))
    }

    /// The width the cell's longest code word needs whole (with the cell's padding), so a narrowed column never breaks
    /// `Date.FormatStyle` in two (review F17). Measured in the face inline code is drawn in (`MarkdownInline`).
    static func codeFloor(_ s: String, size: CGFloat) -> CGFloat {
        let spans = s.split(separator: "`", omittingEmptySubsequences: false)
        guard spans.count >= 3 else { return 0 }
        var longest = ""
        for (i, span) in spans.enumerated() where i % 2 == 1 && i < spans.count - 1 {
            for word in span.split(whereSeparator: { $0.isWhitespace }) where word.count > longest.count { longest = String(word) }
        }
        guard !longest.isEmpty else { return 0 }
        let font = UIFont.monospacedSystemFont(ofSize: size * 0.86, weight: .regular)
        return ceil((longest as NSString).size(withAttributes: [.font: font]).width) + 21
    }
}

/// A cell's least width (its longest code word, whole).
private struct CellFloor: LayoutValueKey {
    static let defaultValue: CGFloat = 0
}

/// The table's grid: every cell measured at its natural width, columns sized to fit `available` when they can, rows as
/// tall as their tallest cell. Subviews come row by row, header first.
private struct TableLayout: Layout {
    let columns: Int
    let available: CGFloat
    let rows: Int
    static let minColumn: CGFloat = 96
    static let maxColumn: CGFloat = 260

    struct Plan { var widths: [CGFloat]; var heights: [CGFloat] }

    private func plan(_ subviews: Subviews) -> Plan {
        guard columns > 0 else { return Plan(widths: [], heights: []) }
        var natural = Array(repeating: CGFloat(0), count: columns)
        var floor = Array(repeating: CGFloat(0), count: columns)
        for (i, v) in subviews.enumerated() {
            natural[i % columns] = max(natural[i % columns], ceil(v.sizeThatFits(.unspecified).width))
            floor[i % columns] = max(floor[i % columns], v[CellFloor.self])
        }
        // A column narrows to 96 pt at most, or to its longest code word when that is wider (up to the 260 pt cap).
        let least = (0..<columns).map { c in min(natural[c], max(Self.minColumn, min(floor[c], Self.maxColumn))) }
        var widths = natural
        let room = max(available, 0)
        if room > 0, natural.reduce(0, +) > room {
            if least.reduce(0, +) <= room {
                // Narrow the widest columns first: find the cap where the columns just fit.
                var lo: CGFloat = 0, hi = natural.max() ?? 0
                for _ in 0..<24 {
                    let mid = (lo + hi) / 2
                    let total = zip(natural, least).reduce(CGFloat(0)) { $0 + max($1.1, min($1.0, mid)) }
                    if total > room { hi = mid } else { lo = mid }
                }
                widths = zip(natural, least).map { max($0.1, min($0.0, lo)) }
            } else {
                widths = natural.map { max(min($0, Self.maxColumn), min($0, Self.minColumn)) }
            }
        } else if room > 0 {
            // It fits: the spare width goes to the columns in proportion, so the table spans the reading column.
            let total = natural.reduce(0, +)
            if total > room * 0.55, total > 0 {
                widths = natural.map { $0 + ($0 / total) * (room - total) }
            }
        }
        widths = widths.map { $0.rounded(.down) }
        let rowCount = (subviews.count + columns - 1) / columns
        var heights = Array(repeating: CGFloat(0), count: rowCount)
        for (i, v) in subviews.enumerated() {
            let h = v.sizeThatFits(ProposedViewSize(width: widths[i % columns], height: nil)).height
            heights[i / columns] = max(heights[i / columns], ceil(h))
        }
        return Plan(widths: widths, heights: heights)
    }

    // The plan measures every cell twice; it is kept between the size and the placing of one pass, and made again
    // whenever the cells or the width change (review F25).
    func makeCache(subviews: Subviews) -> Plan? { nil }
    func updateCache(_ cache: inout Plan?, subviews: Subviews) { cache = nil }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Plan?) -> CGSize {
        let p = cache ?? plan(subviews)
        cache = p
        return CGSize(width: p.widths.reduce(0, +), height: p.heights.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Plan?) {
        let p = cache ?? plan(subviews)
        cache = p
        var y = bounds.minY
        for r in 0..<p.heights.count {
            var x = bounds.minX
            for c in 0..<columns {
                let i = r * columns + c
                guard i < subviews.count else { break }
                subviews[i].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                  proposal: ProposedViewSize(width: p.widths[c], height: p.heights[r]))
                x += p.widths[c]
            }
            y += p.heights[r]
        }
    }
}
