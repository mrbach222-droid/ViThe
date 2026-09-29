// V1.73.6 · all-pending widget build
import WidgetKit
import SwiftUI

struct ViTheWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ViTheWidgetSnapshot
    let mediumPage: Int
}

struct ViTheWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ViTheWidgetEntry {
        ViTheWidgetEntry(
            date: Date(),
            snapshot: ViTheWidgetSnapshot(
                updatedAt: Date(),
                totalDebt: 1465868965,
                totalRemaining: 120446755,
                pendingCount: 3,
                totalCards: 12,
                hideAmounts: false,
                upcoming: [
                    .init(bank: "ShinhanBank", last4: "9773", amount: 15000000, dueText: "Còn 6 ngày · hạn 05/10", dueIn: 6),
                    .init(bank: "CAKE Signature", last4: "6601", amount: 24957555, dueText: "Còn 16 ngày · hạn 15/10", dueIn: 16),
                    .init(bank: "ACB Signature", last4: "8658", amount: 80489200, dueText: "Còn 20 ngày · hạn 19/10", dueIn: 20)
                ]
            ),
            mediumPage: 0
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ViTheWidgetEntry) -> Void) {
        completion(.init(
            date: Date(),
            snapshot: ViTheWidgetShared.read(),
            mediumPage: ViTheWidgetShared.readMediumPage()
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ViTheWidgetEntry>) -> Void) {
        let entry = ViTheWidgetEntry(
            date: Date(),
            snapshot: ViTheWidgetShared.read(),
            mediumPage: ViTheWidgetShared.readMediumPage()
        )
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct ViTheWidgetBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.035, green: 0.19, blue: 0.22),
                    Color(red: 0.055, green: 0.31, blue: 0.32),
                    Color(red: 0.025, green: 0.14, blue: 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color.white.opacity(0.09))
                .frame(width: 170, height: 170)
                .offset(x: 95, y: -85)

            Circle()
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
                .frame(width: 145, height: 145)
                .offset(x: 105, y: -75)

            LinearGradient(
                colors: [Color.white.opacity(0.15), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

struct ViTheWidgetRootView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ViTheWidgetEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                small
            case .systemLarge:
                large
            default:
                medium
            }
        }
        .vitheWidgetBackground()
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("QUẢN LÝ THẺ")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundColor(Color.white.opacity(0.70))
                Spacer()
                Text("\(entry.snapshot.totalCards) thẻ")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.82))
            }

            Text("Tổng dư nợ")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Color.white.opacity(0.68))

            Text(money(entry.snapshot.totalDebt))
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.64)
                .lineLimit(1)
                .foregroundColor(.white)
                .shadow(color: Color(red: 0.39, green: 0.97, blue: 0.86).opacity(0.32), radius: 7)

            Spacer(minLength: 3)

            HStack(spacing: 5) {
                Circle()
                    .fill(Color(red: 0.30, green: 0.92, blue: 0.80))
                    .frame(width: 6, height: 6)
                Text(entry.snapshot.pendingCount == 0 ? "Không có thẻ cần đáo" : "\(entry.snapshot.pendingCount) thẻ cần thanh toán")
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(Color.white.opacity(0.88))
            }

            if entry.snapshot.pendingCount > 0 {
                Text("Còn phải đáo \(money(entry.snapshot.totalRemaining))")
                    .font(.system(size: 10, weight: .medium))
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                    .foregroundColor(Color.white.opacity(0.67))
            }
        }
        .padding(14)
    }

    private var medium: some View {
        HStack(spacing: 8) {
            // Left summary stays visually fixed while only the right payment panel changes page.
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color(red: 0.31, green: 0.89, blue: 0.78).opacity(0.20))
                        .frame(width: 26, height: 26)
                        .overlay(
                            Image(systemName: "creditcard")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color(red: 0.52, green: 1.00, blue: 0.91))
                        )

                    Text("QUẢN LÝ THẺ")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundColor(Color.white.opacity(0.72))
                }

                Text("Tổng dư nợ")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.60))

                Text(money(entry.snapshot.totalDebt))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.62)
                    .lineLimit(1)
                    .foregroundColor(.white)
                    .shadow(color: Color(red: 0.35, green: 0.96, blue: 0.85).opacity(0.30), radius: 7)

                Spacer(minLength: 1)

                Text(entry.snapshot.pendingCount == 0 ? "Đã ổn kỳ hiện tại" : "Còn phải đáo")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.58))

                Text(entry.snapshot.pendingCount == 0 ? "—" : money(entry.snapshot.totalRemaining))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.70)
                    .lineLimit(1)
                    .foregroundColor(Color(red: 0.53, green: 1.00, blue: 0.91))
            }
            .frame(width: 128, alignment: .leading)

            Rectangle()
                .fill(Color.white.opacity(0.11))
                .frame(width: 1)

            HStack(alignment: .center, spacing: 4) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("CẦN THANH TOÁN")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.45)
                            .foregroundColor(Color.white.opacity(0.58))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .layoutPriority(2)
                        Spacer(minLength: 3)
                        Text(entry.snapshot.pendingCount == 0 ? "✓" : "\(entry.snapshot.pendingCount)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Color(red: 0.55, green: 1.00, blue: 0.91))
                    }

                    if entry.snapshot.upcoming.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Không có khoản cần thanh toán")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Widget sẽ tự cập nhật khi bạn chỉnh dữ liệu trong app.")
                                .font(.system(size: 8.5, weight: .regular))
                                .foregroundColor(Color.white.opacity(0.54))
                                .lineLimit(2)
                        }
                        Spacer()
                    } else {
                        VStack(spacing: 6) {
                            ForEach(mediumCards, id: \.self) { card in
                                cardRow(card)
                            }
                        }
                        .id(normalizedMediumPage)

                        Spacer(minLength: 0)
                    }

                    HStack {
                        Text("Cập nhật \(entry.snapshot.updatedAt.formatted(date: .omitted, time: .shortened))")
                            .font(.system(size: 8, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.36))
                        Spacer()
                        if mediumPageCount > 1 {
                            Text("\(normalizedMediumPage + 1)/\(mediumPageCount)")
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundColor(Color.white.opacity(0.44))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if entry.snapshot.upcoming.count > ViTheWidgetShared.mediumPageSize {
                    verticalPager
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 14)
        .padding(.leading, 14)
        .padding(.trailing, 10)
    }

    private var mediumPageCount: Int {
        max(1, Int(ceil(Double(entry.snapshot.upcoming.count) / Double(ViTheWidgetShared.mediumPageSize))))
    }

    private var normalizedMediumPage: Int {
        min(max(0, entry.mediumPage), mediumPageCount - 1)
    }

    private var mediumCards: [ViTheWidgetCard] {
        let start = normalizedMediumPage * ViTheWidgetShared.mediumPageSize
        return Array(entry.snapshot.upcoming.dropFirst(start).prefix(ViTheWidgetShared.mediumPageSize))
    }

    @ViewBuilder
    private var verticalPager: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            VStack(spacing: 5) {
                Button(intent: ViTheWidgetPreviousPageIntent()) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 22, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.white.opacity(normalizedMediumPage > 0 ? 0.09 : 0.035))
                        )
                }
                .buttonStyle(.plain)
                .disabled(normalizedMediumPage <= 0)
                .opacity(normalizedMediumPage > 0 ? 1 : 0.35)

                Capsule()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: 2, height: 16)

                Button(intent: ViTheWidgetNextPageIntent()) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 22, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.white.opacity(normalizedMediumPage < mediumPageCount - 1 ? 0.09 : 0.035))
                        )
                }
                .buttonStyle(.plain)
                .disabled(normalizedMediumPage >= mediumPageCount - 1)
                .opacity(normalizedMediumPage < mediumPageCount - 1 ? 1 : 0.35)
            }
            .foregroundColor(Color(red: 0.55, green: 1.00, blue: 0.91))
            .frame(width: 22)
        } else {
            VStack(spacing: 4) {
                Image(systemName: "chevron.up")
                Text("\(normalizedMediumPage + 1)/\(mediumPageCount)")
                    .font(.system(size: 7.5, weight: .bold))
                Image(systemName: "chevron.down")
            }
            .font(.system(size: 8, weight: .bold))
            .foregroundColor(Color.white.opacity(0.35))
            .frame(width: 24)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("QUẢN LÝ THẺ")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1.1)
                        .foregroundColor(Color.white.opacity(0.72))
                    Text("Tổng dư nợ")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.58))
                    Text(money(entry.snapshot.totalDebt))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.70)
                        .lineLimit(1)
                        .foregroundColor(.white)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 5) {
                    Text("CÒN PHẢI ĐÁO")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.0)
                        .foregroundColor(Color.white.opacity(0.56))
                    Text(entry.snapshot.pendingCount == 0 ? "—" : money(entry.snapshot.totalRemaining))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.72)
                        .lineLimit(1)
                        .foregroundColor(Color(red: 0.53, green: 1.00, blue: 0.91))
                    Text("\(entry.snapshot.pendingCount) thẻ")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.56))
                }
            }

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 1)

            HStack {
                Text("CẦN THANH TOÁN")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundColor(Color.white.opacity(0.62))
                Spacer()
                Text("Theo hạn gần nhất")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.38))
            }

            if entry.snapshot.upcoming.isEmpty {
                Spacer()
                Text("Không có khoản cần thanh toán")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(entry.snapshot.upcoming.prefix(8)), id: \.self) { card in
                        largeCardRow(card)
                    }
                }
                if entry.snapshot.upcoming.count > 8 {
                    Text("+ \(entry.snapshot.upcoming.count - 8) thẻ khác · mở app để xem")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.48))
                }
            }

            Spacer(minLength: 0)

            Text("Cập nhật \(entry.snapshot.updatedAt.formatted(date: .omitted, time: .shortened))")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(Color.white.opacity(0.36))
        }
        .padding(16)
    }

    @ViewBuilder
    private func compactCardRow(_ card: ViTheWidgetCard) -> some View {
        HStack(spacing: 7) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(card.bank)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text("•••• \(card.last4)")
                        .font(.system(size: 7.5, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.43))
                        .lineLimit(1)
                }
                Text(card.dueText)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.60))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(money(card.amount))
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.57, green: 1.00, blue: 0.91))
                .minimumScaleFactor(0.68)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.white.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(Color.white.opacity(0.09), lineWidth: 0.6)
                )
        )
    }

    @ViewBuilder
    private func largeCardRow(_ card: ViTheWidgetCard) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(card.bank)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text("•••• \(card.last4) · \(card.dueText)")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.56))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(money(card.amount))
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.57, green: 1.00, blue: 0.91))
                .minimumScaleFactor(0.72)
                .lineLimit(1)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.white.opacity(0.065))
        )
    }

    @ViewBuilder
    private func cardRow(_ card: ViTheWidgetCard) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Text(card.bank)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                    .layoutPriority(2)
                Text("•••• \(card.last4)")
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.45))
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            HStack {
                Text(card.dueText)
                    .font(.system(size: 8.2, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.63))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 5)
                Text(money(card.amount))
                    .font(.system(size: 8.7, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 0.57, green: 1.00, blue: 0.91))
                    .minimumScaleFactor(0.74)
                    .lineLimit(1)
                    .layoutPriority(3)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.075))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 0.7)
                )
        )
    }

    private func money(_ value: Int) -> String {
        if entry.snapshot.hideAmounts { return "••••••" }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return (formatter.string(from: NSNumber(value: value)) ?? "0") + " ₫"
    }
}

struct ViTheSummaryWidget: Widget {
    let kind = "ViTheSummaryWidgetV7"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ViTheWidgetProvider()) { entry in
            ViTheWidgetRootView(entry: entry)
        }
        .configurationDisplayName("Quản Lý Thẻ")
        .description("Xem tổng dư nợ, số tiền còn phải đáo và các thẻ sắp đến hạn.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct ViTheWidgetBundle: WidgetBundle {
    var body: some Widget {
        ViTheSummaryWidget()
    }
}


private extension View {
    @ViewBuilder
    func vitheWidgetBackground() -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) {
                ViTheWidgetBackground()
            }
        } else {
            self.background(ViTheWidgetBackground())
        }
    }
}
