import Foundation
import SwiftUI
import WidgetKit

private enum WidgetSharedFile {
    static func url(bundle: Bundle = .main, fileManager: FileManager = .default) -> URL {
        let fallback = URL(fileURLWithPath: "/dev/null")
        guard let identifier = bundle.object(forInfoDictionaryKey: "NeedlbarAppGroupIdentifier") as? String,
              let directory = fileManager.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
            return fallback
        }
        return directory.appendingPathComponent("NeedlbarWidgetProjection.json", isDirectory: false)
    }
}

private func readProjectionBytes(at url: URL) throws -> Data {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let limit = WidgetProjection.maximumEncodedBytes + 1
    guard let bytes = try handle.read(upToCount: limit), bytes.count <= WidgetProjection.maximumEncodedBytes else {
        throw WidgetProjectionError.tooLarge
    }
    return bytes
}

struct OverviewEntry: TimelineEntry {
    let date: Date
    let projection: WidgetProjection?
    /// WidgetKit's redacted placeholder keeps the two-column shape; only a real missing
    /// projection shows the empty state.
    var isPlaceholder = false
}

struct OverviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> OverviewEntry {
        .init(date: .now, projection: nil, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (OverviewEntry) -> Void) {
        completion(load(now: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OverviewEntry>) -> Void) {
        let entry = load(now: .now)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let policy = entry.projection.map {
            TimelineReloadPolicy.after(WidgetPresentation.nextDeadline(after: entry.date, projection: $0, calendar: calendar))
        } ?? .after(entry.date.addingTimeInterval(15 * 60))
        completion(Timeline(entries: [entry], policy: policy))
    }

    private func load(now: Date) -> OverviewEntry {
        guard let bytes = try? readProjectionBytes(at: WidgetSharedFile.url()),
              let projection = try? WidgetProjection.decode(bytes, referenceDate: now) else {
            return .init(date: now, projection: nil)
        }
        return .init(date: now, projection: projection)
    }
}

struct OverviewWidgetView: View {
    let entry: OverviewEntry

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    private func column(_ provider: WidgetProvider) -> WidgetQuotaColumn {
        WidgetPresentation.quotaColumn(
            for: provider,
            in: entry.projection,
            now: entry.date,
            calendar: calendar,
            locale: .current
        )
    }

    var body: some View {
        Group {
            if !entry.isPlaceholder,
               let empty = WidgetPresentation.emptyState(entry.projection, now: entry.date) {
                emptyView(empty)
            } else {
                overview
            }
        }
        .widgetURL(URL(string: "needlbar://overview"))
    }

    private func emptyView(_ empty: WidgetEmptyState) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(empty.title)
                .font(.headline)
            Text(empty.message)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(empty.accessibilityLabel)
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 14) {
                QuotaColumnView(column: column(.claude))
                QuotaColumnView(column: column(.codex))
            }
            Spacer(minLength: 0)
            if let footer = WidgetPresentation.todayFooter(entry.projection, now: entry.date) {
                HStack {
                    Text(footer.tokens)
                    Spacer()
                    Text(footer.cost)
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Status text colours for the widget's full-colour mode, read from the palette shared with
/// the app (`WidgetStatusPalette`), so the two cannot drift.
private enum WidgetStatusTint {
    static func color(for level: WidgetRemainingLevel, scheme: ColorScheme) -> Color {
        guard let rgb = WidgetStatusPalette.rgb(for: level, dark: scheme == .dark) else { return .primary }
        return Color(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
    }

    static func symbol(for level: WidgetRemainingLevel) -> String {
        level == .critical ? "xmark.octagon.fill" : "exclamationmark.triangle.fill"
    }
}

private struct QuotaColumnView: View {
    let column: WidgetQuotaColumn

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    /// The tint for the low or critical mark and the bar. Only full colour tints; the word
    /// and symbol carry the meaning in every other rendering mode.
    private var levelTint: Color {
        guard renderingMode == .fullColor, column.levelText != nil, let level = column.level else {
            return .primary
        }
        return WidgetStatusTint.color(for: level, scheme: colorScheme)
    }

    private func isElevated(_ level: WidgetRemainingLevel?) -> Bool {
        level == .low || level == .critical
    }

    private var figure: some View {
        Text(column.figure)
            .font(.system(size: 36, weight: .bold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(.primary)
            .opacity(column.contentOpacity)
    }

    private func fableText(_ text: String, level: WidgetRemainingLevel?) -> some View {
        Text(text)
            .font(.caption)
            .monospacedDigit()
            .fontWeight(isElevated(level) ? .semibold : .regular)
            .foregroundStyle(isElevated(level) ? Color.primary : Color.secondary)
            .fixedSize()
            .opacity(column.contentOpacity)
    }

    // The Fable text sits beside the figure and never shrinks it: one line when it fits, two
    // lines (the value on the figure's baseline) when it does not, otherwise the figure alone.
    @ViewBuilder
    private var figureRow: some View {
        if let fable = column.fable {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    figure.fixedSize()
                    fableText(fable.text, level: fable.level)
                }
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    figure.fixedSize()
                    fableText(fable.text.replacingOccurrences(of: " ", with: "\n"), level: fable.level)
                }
                figure
            }
        } else {
            figure
        }
    }

    private func captionText(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    // The full caption at full size when it fits, otherwise the shorter one, which may
    // scale down like any other caption. The spoken label always keeps the full form.
    @ViewBuilder
    private var caption: some View {
        if let compact = column.compactDetail {
            ViewThatFits(in: .horizontal) {
                captionText(column.detail)
                captionText(compact)
                    .minimumScaleFactor(0.8)
            }
        } else {
            captionText(column.detail)
                .minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder
    private var levelMark: some View {
        if let word = column.levelText, let level = column.level {
            HStack(spacing: 2) {
                Image(systemName: WidgetStatusTint.symbol(for: level))
                Text(word)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(levelTint)
            .lineLimit(1)
            .fixedSize()
            .widgetAccentable()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(column.title)
                    .font(.headline)
                Spacer(minLength: 0)
                levelMark
            }
            figureRow
            QuotaBar(fraction: column.fraction, fill: levelTint, isAccentable: column.levelText != nil)
                .opacity(column.contentOpacity)
            caption
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(column.accessibilityLabel)
    }
}

private struct QuotaBar: View {
    let fraction: Double?
    let fill: Color
    let isAccentable: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary).frame(height: 2).frame(maxHeight: .infinity)
                if let fraction {
                    Capsule()
                        .fill(fill)
                        .frame(width: proxy.size.width * min(max(fraction, 0), 1))
                        .widgetAccentable(isAccentable)
                }
            }
        }
        .frame(height: 6)
    }
}

struct NeedlbarOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NeedlbarOverview", provider: OverviewProvider()) {
            OverviewWidgetView(entry: $0).containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Overview")
        .supportedFamilies([.systemMedium])
    }
}

@main
struct NeedlbarWidgetBundle: WidgetBundle {
    var body: some Widget {
        NeedlbarOverviewWidget()
    }
}
