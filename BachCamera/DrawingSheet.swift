import SwiftUI
import UIKit

private struct InkStroke {
    let hex: String
    let width: Double
    var points: [CGPoint]

    func path(in size: CGSize) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
        for point in points.dropFirst() {
            path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
        }
        if points.count == 1 {
            path.addLine(to: CGPoint(x: first.x * size.width + 0.1, y: first.y * size.height))
        }
        return path
    }
}

struct DrawingSheet: View {
    let onConfirm: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var finished: [InkStroke] = []
    @State private var current: InkStroke?
    @State private var ink = "F16FB7"
    @State private var lineWidth = 0.035

    var body: some View {
        NavigationStack {
            VStack(spacing: 15) {
                GeometryReader { proxy in
                    Canvas { context, size in
                        for stroke in finished + (current.map { [$0] } ?? []) {
                            context.stroke(stroke.path(in: size),
                                           with: .color(Color(uiColor: UIColor(effectHex: stroke.hex))),
                                           style: StrokeStyle(lineWidth: CGFloat(stroke.width) * size.width,
                                                              lineCap: .round, lineJoin: .round))
                        }
                    }
                    .background(drawingGrid)
                    .clipShape(.rect(cornerRadius: 16))
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let point = CGPoint(
                                x: Double(value.location.x / max(proxy.size.width, 1)).clamped(0...1),
                                y: Double(value.location.y / max(proxy.size.height, 1)).clamped(0...1)
                            )
                            if current == nil { current = InkStroke(hex: ink, width: lineWidth, points: []) }
                            current?.points.append(point)
                        }
                        .onEnded { _ in
                            if let current { finished.append(current) }
                            current = nil
                        }
                    )
                }
                .aspectRatio(1, contentMode: .fit)
                .accessibilityLabel("Khung vẽ")
                InkPalette(ink: $ink)
                ValueSlider(title: "Độ dày nét", value: $lineWidth, range: 0.007...0.09, percent: true)
                HStack {
                    Button("Hoàn tác", systemImage: "arrow.uturn.backward") { _ = finished.popLast() }
                    Spacer()
                    Button("Xóa nét vẽ", systemImage: "trash", role: .destructive) { finished.removeAll() }
                }
                .font(.footnote)
                .disabled(finished.isEmpty)
                Spacer(minLength: 0)
            }
            .padding(18)
            .background(Palette.background.ignoresSafeArea())
            .navigationTitle("Vẽ lớp mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Thêm lớp") {
                        if let data = image() { onConfirm(data); dismiss() }
                    }
                    .fontWeight(.semibold)
                    .disabled(finished.isEmpty)
                }
            }
        }
    }

    private var drawingGrid: some View {
        Canvas { context, size in
            let cells = 12
            let tile = size.width / CGFloat(cells)
            for row in 0..<cells {
                for column in 0..<cells where (row + column).isMultiple(of: 2) {
                    let box = CGRect(x: CGFloat(column) * tile, y: CGFloat(row) * tile, width: tile, height: tile)
                    context.fill(Path(box), with: .color(.white.opacity(0.046)))
                }
            }
        }
        .background(Palette.panel)
    }

    private func image() -> Data? {
        let size = CGSize(width: 640, height: 640)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let drawing = UIGraphicsImageRenderer(size: size, format: format).image { result in
            let context = result.cgContext
            context.setLineCap(.round)
            context.setLineJoin(.round)
            for stroke in finished {
                context.setStrokeColor(UIColor(effectHex: stroke.hex).cgColor)
                context.setLineWidth(CGFloat(stroke.width) * size.width)
                context.addPath(stroke.path(in: size).cgPath)
                context.strokePath()
            }
        }
        let visible = finished.reduce(CGRect.null) { bounds, stroke in
            let padding = CGFloat(stroke.width) * size.width / 2 + 5
            return bounds.union(stroke.path(in: size).boundingRect.insetBy(dx: -padding, dy: -padding))
        }.integral.intersection(CGRect(origin: .zero, size: size))
        if let pixels = drawing.cgImage?.cropping(to: visible) {
            return UIImage(cgImage: pixels).pngData()
        }
        return drawing.pngData()
    }
}
