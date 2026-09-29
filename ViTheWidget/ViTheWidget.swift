import WidgetKit
import SwiftUI

struct ViTheWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ViTheWidgetSnapshot
    let pageIndex: Int
}

struct ViTheStackProvider: TimelineProvider {
    let pageIndex: Int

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
            pageIndex: pageIndex
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ViTheWidgetEntry) -> Void) {
        completion(.init(date: Date(), snapshot: ViTheWidgetShared.read(), pageIndex: pageIndex))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ViTheWidgetEntry>) -> Void) {
        let entry = ViTheWidgetEntry(date: Date(), snapshot: ViTheWidgetShared.read(), pageIndex: pageIndex)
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

struct ViTheStackPageView: View {
    let entry: ViTheWidgetEntry

    private var pageSize: Int { ViTheWidgetShared.mediumPageSize }

    private var pageCount: Int {
        max(1, Int(ceil(Double(entry.snapshot.upcoming.count) / Double(pageSize))))
    }

    private var normalizedPage: Int {
        min(max(0, entry.pageIndex), pageCount - 1)
    }

    private var pageCards: [ViTheWidgetCard] {
        let start = normalizedPage * pageSize
        return Array(entry.snapshot.upcoming.dropFirst(start).prefix(pageSize))
    }

    var body: some View {
        HStack(spacing: 14) {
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
            .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(Color.white.opacity(0.11))
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("CẦN THANH TOÁN")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.0)
                        .foregroundColor(Color.white.opacity(0.58))
                    Spacer()
                    if entry.snapshot.pendingCount > 0 {
                        Text("\(normalizedPage + 1)/\(pageCount)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(Color.white.opacity(0.44))
                    }
                    Text(entry.snapshot.pendingCount == 0 ? "✓" : "\(entry.snapshot.pendingCount)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(red: 0.55, green: 1.00, blue: 0.91))
                }

                if entry.snapshot.upcoming.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Không có khoản cần thanh toán")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Widget sẽ tự cập nhật khi bạn chỉnh dữ liệu trong app.")
                            .font(.system(size: 9, weight: .regular))
                            .foregroundColor(Color.white.opacity(0.54))
                            .lineLimit(2)
                    }
                    Spacer()
                } else if pageCards.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Không còn thẻ ở trang này")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Vuốt lên / xuống trong ngăn xếp để quay lại.")
                            .font(.system(size: 9))
                            .foregroundColor(Color.white.opacity(0.50))
                            .lineLimit(2)
                    }
                    Spacer()
                } else {
                    ForEach(pageCards, id: \.self) { card in
                        cardRow(card)
                    }
                    Spacer(minLength: 0)
                }

                Text("Cập nhật \(entry.snapshot.updatedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.38))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .vitheWidgetBackground()
    }

    @ViewBuilder
    private func cardRow(_ card: ViTheWidgetCard) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Text(card.bank)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text("•••• \(card.last4)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.45))
                    .lineLimit(1)
            }
            HStack {
                Text(card.dueText)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.63))
                    .lineLimit(1)
                Spacer()
                Text(money(card.amount))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 0.57, green: 1.00, blue: 0.91))
                    .minimumScaleFactor(0.70)
                    .lineLimit(1)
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

struct ViThePaymentPageWidget: Widget {
    let kind: String
    let pageIndex: Int
    let displayName: String

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ViTheStackProvider(pageIndex: pageIndex)) { entry in
            ViTheStackPageView(entry: entry)
        }
        .configurationDisplayName(displayName)
        .description("Trang \(pageIndex + 1) của danh sách thẻ cần thanh toán. Có thể xếp chồng nhiều trang để vuốt lên xuống.")
        .supportedFamilies([.systemMedium])
    }
}

@main
struct ViTheWidgetBundle: WidgetBundle {
    var body: some Widget {
        ViThePaymentPageWidget(kind: "ViThePaymentStackPage1", pageIndex: 0, displayName: "Quản Lý Thẻ · Trang 1")
        ViThePaymentPageWidget(kind: "ViThePaymentStackPage2", pageIndex: 1, displayName: "Quản Lý Thẻ · Trang 2")
        ViThePaymentPageWidget(kind: "ViThePaymentStackPage3", pageIndex: 2, displayName: "Quản Lý Thẻ · Trang 3")
        ViThePaymentPageWidget(kind: "ViThePaymentStackPage4", pageIndex: 3, displayName: "Quản Lý Thẻ · Trang 4")
        ViThePaymentPageWidget(kind: "ViThePaymentStackPage5", pageIndex: 4, displayName: "Quản Lý Thẻ · Trang 5")
        ViThePaymentPageWidget(kind: "ViThePaymentStackPage6", pageIndex: 5, displayName: "Quản Lý Thẻ · Trang 6")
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
