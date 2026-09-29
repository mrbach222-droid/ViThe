import Foundation

final class StateStore {
    static let shared = StateStore()
    private let fm = FileManager.default
    private let fileName = "customers.json"

    private init() {}

    private var directory: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("QuanLyKhachNo", isDirectory: true)
    }

    private var url: URL { directory.appendingPathComponent(fileName) }

    private func ensureDirectory() throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func loadObject() throws -> [String: Any] {
        guard fm.fileExists(atPath: url.path) else {
            return [
                "version": 1,
                "customers": [],
                "settings": [
                    "remindersEnabled": true,
                    "dayBeforeHour": 18,
                    "sameDayHour": 8,
                    "photoQuality": 0.48
                ]
            ]
        }
        let data = try Data(contentsOf: url)
        let obj = try JSONSerialization.jsonObject(with: data)
        guard let dict = obj as? [String: Any] else {
            throw NSError(domain: "QuanLyKhachNo", code: 10,
                          userInfo: [NSLocalizedDescriptionKey: "Dữ liệu khách hàng không hợp lệ."])
        }
        return dict
    }

    func saveObject(_ object: [String: Any]) throws {
        try ensureDirectory()
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
    }

    func exportJSON(_ object: [String: Any]) throws -> URL {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HHmm"
        let out = fm.temporaryDirectory.appendingPathComponent("QuanLyKhachNo_\(f.string(from: Date())).json")
        try data.write(to: out, options: .atomic)
        return out
    }

    func exportCSV(_ object: [String: Any]) throws -> URL {
        let customers = object["customers"] as? [[String: Any]] ?? []
        var rows = ["Mã KH,Tên KH,Tình trạng,Số điện thoại,Ưu tiên,Loại hẹn,Ngày hẹn,Nội dung gần nhất,Vĩ độ,Kinh độ"]
        for c in customers {
            let events = c["events"] as? [[String: Any]] ?? []
            let latest = events.sorted {
                (($0["timestamp"] as? String) ?? "") > (($1["timestamp"] as? String) ?? "")
            }.first ?? [:]
            let values: [String] = [
                c["code"] as? String ?? "",
                c["name"] as? String ?? "",
                c["status"] as? String ?? "",
                c["phone"] as? String ?? "",
                (c["priority"] as? Bool) == true ? "Ưu tiên" : "",
                c["nextActionType"] as? String ?? "",
                c["nextActionAt"] as? String ?? "",
                latest["content"] as? String ?? "",
                String(describing: latest["lat"] ?? ""),
                String(describing: latest["lon"] ?? "")
            ]
            rows.append(values.map(Self.csvEscape).joined(separator: ","))
        }
        let text = "\u{FEFF}" + rows.joined(separator: "\r\n")
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HHmm"
        let out = fm.temporaryDirectory.appendingPathComponent("QuanLyKhachNo_\(f.string(from: Date())).csv")
        try text.data(using: .utf8)!.write(to: out, options: .atomic)
        return out
    }

    private static func csvEscape(_ value: String) -> String {
        let quote = String(UnicodeScalar(34)!)
        let escaped = value.replacingOccurrences(of: quote, with: quote + quote)
        return quote + escaped + quote
    }
}
