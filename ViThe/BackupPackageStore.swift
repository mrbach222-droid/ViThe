import Foundation

final class BackupPackageStore {
    static let shared = BackupPackageStore()

    private let fm = FileManager.default

    private init() {}

    func createBackup(progress: (Int, String) -> Void) throws -> URL {
        progress(5, "Đang đọc dữ liệu khách hàng…")
        let state = try StateStore.shared.loadObject()

        let customers = state["customers"] as? [[String: Any]] ?? []
        var mediaTasks: [(customerId: String, eventId: String, ref: String, storage: String, name: String)] = []

        for customer in customers {
            let customerId = customer["id"] as? String ?? UUID().uuidString
            let events = customer["events"] as? [[String: Any]] ?? []
            for event in events {
                guard let eventId = event["id"] as? String,
                      let ref = event["imageRef"] as? String,
                      !ref.isEmpty else { continue }

                let storage = event["imageStorage"] as? String ?? "local"
                let name = URL(fileURLWithPath: ref).lastPathComponent
                mediaTasks.append((customerId, eventId, ref, storage, name))
            }
        }

        var media: [[String: Any]] = []
        let total = max(mediaTasks.count, 1)

        for (index, task) in mediaTasks.enumerated() {
            if let bytes = try? BackupFolderStore.shared.loadMedia(ref: task.ref, storage: task.storage) {
                media.append([
                    "customerId": task.customerId,
                    "eventId": task.eventId,
                    "name": task.name,
                    "data": bytes.base64EncodedString()
                ])
            }

            let percent = 12 + Int((Double(index + 1) / Double(total)) * 46.0)
            progress(percent, "Đang đóng gói ảnh \(index + 1)/\(mediaTasks.count)…")
        }

        progress(62, "Đang tạo file sao lưu…")

        let formatter = ISO8601DateFormatter()
        let package: [String: Any] = [
            "format": "QLKN_BACKUP",
            "backupVersion": 2,
            "createdAt": formatter.string(from: Date()),
            "state": state,
            "media": media
        ]

        let data = try JSONSerialization.data(
            withJSONObject: package,
            options: [.prettyPrinted, .sortedKeys]
        )

        let fileFormatter = DateFormatter()
        fileFormatter.locale = Locale(identifier: "en_US_POSIX")
        fileFormatter.dateFormat = "yyyy-MM-dd_HHmmss"

        let url = fm.temporaryDirectory
            .appendingPathComponent("QuanLyKhachNo_Backup_\(fileFormatter.string(from: Date())).json")

        try data.write(to: url, options: .atomic)
        progress(70, "Đã chuẩn bị xong bản sao lưu.")
        return url
    }

    func restoreBackup(from url: URL, progress: (Int, String) -> Void) throws -> ([String: Any], Int) {
        progress(8, "Đang đọc file sao lưu…")

        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data)

        guard let root = object as? [String: Any] else {
            throw NSError(
                domain: "QuanLyKhachNo",
                code: 61,
                userInfo: [NSLocalizedDescriptionKey: "File sao lưu không hợp lệ."]
            )
        }

        var state: [String: Any]
        let mediaItems: [[String: Any]]

        if (root["format"] as? String) == "QLKN_BACKUP",
           let savedState = root["state"] as? [String: Any] {
            state = savedState
            mediaItems = root["media"] as? [[String: Any]] ?? []
        } else if root["customers"] != nil {
            state = root
            mediaItems = []
        } else {
            throw NSError(
                domain: "QuanLyKhachNo",
                code: 62,
                userInfo: [NSLocalizedDescriptionKey: "Đây không phải file backup của Quản Lý Khách Nợ."]
            )
        }

        progress(22, "Đang kiểm tra dữ liệu khách hàng…")

        var restoredMedia: [String: [String: Any]] = [:]
        let total = max(mediaItems.count, 1)

        for (index, item) in mediaItems.enumerated() {
            guard let eventId = item["eventId"] as? String,
                  let customerId = item["customerId"] as? String,
                  let base64 = item["data"] as? String,
                  let bytes = Data(base64Encoded: base64) else { continue }

            let name = item["name"] as? String
            if let saved = try? BackupFolderStore.shared.saveMediaLocal(
                bytes,
                customerId: customerId,
                preferredName: name
            ) {
                restoredMedia[eventId] = saved
            }

            let percent = 25 + Int((Double(index + 1) / Double(total)) * 55.0)
            progress(percent, "Đang khôi phục ảnh \(index + 1)/\(mediaItems.count)…")
        }

        var customers = state["customers"] as? [[String: Any]] ?? []

        if !restoredMedia.isEmpty {
            for customerIndex in customers.indices {
                var customer = customers[customerIndex]
                var events = customer["events"] as? [[String: Any]] ?? []

                for eventIndex in events.indices {
                    guard let eventId = events[eventIndex]["id"] as? String,
                          let saved = restoredMedia[eventId] else { continue }

                    events[eventIndex]["imageRef"] = saved["ref"]
                    events[eventIndex]["imageStorage"] = "local"
                }

                customer["events"] = events
                customers[customerIndex] = customer
            }
            state["customers"] = customers
        }

        progress(88, "Đang ghi dữ liệu vào ứng dụng…")
        try StateStore.shared.saveObject(state)
        progress(96, "Đang đồng bộ lịch nhắc…")

        return (state, restoredMedia.count)
    }
}
