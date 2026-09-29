import Foundation
import AuthenticationServices
import CryptoKit
import Security
import UIKit

private enum SecureToken {
    static let service = "vn.lengocbach.quanlykhachno.google"
    static func read() -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "refresh", kSecReturnData as String: true]
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func write(_ value: String?) throws {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "refresh"]
        if let value {
            let data = Data(value.utf8)
            let status = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data] as CFDictionary)
            if status == errSecItemNotFound {
                var insert = q; insert[kSecValueData as String] = data; insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                guard SecItemAdd(insert as CFDictionary, nil) == errSecSuccess else { throw AppError.message("Không lưu được đăng nhập an toàn.") }
            } else if status != errSecSuccess { throw AppError.message("Không cập nhật được đăng nhập.") }
        } else { SecItemDelete(q as CFDictionary) }
    }
}
struct DriveFile: Decodable { var id: String; var name: String; var md5Checksum: String?; var size: String? }
private struct DriveList: Decodable { var files: [DriveFile]; var nextPageToken: String? }
private struct OAuthToken: Decodable { var access_token: String; var refresh_token: String?; var expires_in: Double }
@MainActor final class DriveSync: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    @Published var connected = SecureToken.read() != nil
    @Published var busy = false
    @Published var status = "Chưa đồng bộ"
    @Published var lastSync: Date? = UserDefaults.standard.object(forKey: "lastSync") as? Date
    @Published var error: String?
    private var session: ASWebAuthenticationSession?
    private var accessToken: String?; private var expiry = Date.distantPast
    var clientID: String { Bundle.main.object(forInfoDictionaryKey: "GoogleClientID") as? String ?? "" }
    var configured: Bool { clientID.hasSuffix(".apps.googleusercontent.com") }
    var scheme: String { Bundle.main.object(forInfoDictionaryKey: "GoogleRedirectScheme") as? String ?? "" }
    var deviceID: String {
        if let id = UserDefaults.standard.string(forKey: "driveDevice") { return id }
        let id = UUID().uuidString; UserDefaults.standard.set(id, forKey: "driveDevice"); return id
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { $0.isKeyWindow } ?? UIWindow()
    }
    private func base64url(_ data: Data) -> String { data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    func connect() async {
        guard !busy else { return }
        guard configured else { error = "Bản build chưa có Google OAuth Client ID cho iOS. Cần cấu hình mã này và build lại để bật đăng nhập Drive. Các chức năng lưu trên máy vẫn sử dụng được."; return }
        busy = true; defer { busy = false }
        do {
            var bytes = [UInt8](repeating: 0, count: 32)
            guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { throw AppError.message("Không tạo được phiên đăng nhập.") }
            let verifier = base64url(Data(bytes)); let challenge = base64url(Data(SHA256.hash(data: Data(verifier.utf8))))
            let state = UUID().uuidString; let redirect = scheme + ":/oauth2redirect"
            var url = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
            url.queryItems = ["client_id": clientID, "redirect_uri": redirect, "response_type": "code", "scope": "https://www.googleapis.com/auth/drive.file", "code_challenge": challenge, "code_challenge_method": "S256", "state": state, "access_type": "offline", "prompt": "consent"].map { URLQueryItem(name: $0.key, value: $0.value) }
            let callback: URL = try await withCheckedThrowingContinuation { continuation in
                session = ASWebAuthenticationSession(url: url.url!, callbackURLScheme: scheme) { url, error in
                    if let url { continuation.resume(returning: url) } else { continuation.resume(throwing: error ?? AppError.message("Đăng nhập đã hủy.")) }
                }
                session?.presentationContextProvider = self
                if session?.start() != true { continuation.resume(throwing: AppError.message("Không mở được đăng nhập Google.")) }
            }
            let params = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard params.first(where: { $0.name == "state" })?.value == state, let code = params.first(where: { $0.name == "code" })?.value else { throw AppError.message("Google chưa cấp quyền hoặc phiên đăng nhập không hợp lệ.") }
            let token = try await exchange(["client_id": clientID, "code": code, "code_verifier": verifier, "redirect_uri": redirect, "grant_type": "authorization_code"])
            guard let refresh = token.refresh_token else { throw AppError.message("Google chưa cấp quyền đồng bộ lâu dài. Hãy kết nối lại.") }
            accessToken = token.access_token; expiry = Date().addingTimeInterval(token.expires_in - 60)
            let identityData = try await request(URL(string: "https://www.googleapis.com/drive/v3/about?fields=user(permissionId,emailAddress)")!)
            let identity = try JSONSerialization.jsonObject(with: identityData) as? [String: Any]
            guard let user = identity?["user"] as? [String: Any], let account = user["permissionId"] as? String else { throw AppError.message("Không xác định được tài khoản Drive.") }
            if let previous = UserDefaults.standard.string(forKey: "driveAccount"), previous != account {
                accessToken = nil; expiry = .distantPast
                throw AppError.message("Hồ sơ trên máy đang gắn với tài khoản Google khác. Hãy đăng nhập lại đúng tài khoản cũ để bảo đảm ảnh đã đồng bộ vẫn truy cập được.")
            }
            try SecureToken.write(refresh)
            UserDefaults.standard.set(account, forKey: "driveAccount")
            UserDefaults.standard.set(user["emailAddress"] as? String, forKey: "driveEmail")
            connected = true; status = "Đã kết nối Google Drive"
        } catch { self.error = error.localizedDescription }
        session = nil
    }
    private func exchange(_ fields: [String: String]) async throws -> OAuthToken {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!); request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        request.httpBody = Data(fields.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed)!)" }.joined(separator: "&").utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw AppError.message("Phiên Google hết hạn hoặc cấu hình đăng nhập chưa hợp lệ. Hãy kết nối lại.") }
        return try JSONDecoder().decode(OAuthToken.self, from: data)
    }
    private func token() async throws -> String {
        if let accessToken, expiry > Date() { return accessToken }
        guard let refresh = SecureToken.read() else { throw AppError.message("Cần đăng nhập Google Drive.") }
        let t = try await exchange(["client_id": clientID, "refresh_token": refresh, "grant_type": "refresh_token"])
        accessToken = t.access_token; expiry = Date().addingTimeInterval(t.expires_in - 60); return t.access_token
    }
    private func request(_ url: URL, method: String = "GET", data: Data? = nil, type: String? = nil) async throws -> Data {
        var r = URLRequest(url: url); r.httpMethod = method; r.httpBody = data; r.timeoutInterval = 90
        r.setValue("Bearer \(try await token())", forHTTPHeaderField: "Authorization")
        if let type { r.setValue(type, forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await URLSession.shared.data(for: r)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw AppError.message("Google Drive trả lỗi \(code). Dữ liệu chưa tải lên vẫn được giữ trên máy; thử đồng bộ lại khi có mạng và còn dung lượng Drive.") }
        return data
    }
    private func list(_ q: String) async throws -> [DriveFile] {
        var files: [DriveFile] = []; var page: String?
        repeat {
            var c = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
            c.queryItems = [URLQueryItem(name: "q", value: "trashed = false and (\(q))"), URLQueryItem(name: "pageSize", value: "1000"), URLQueryItem(name: "fields", value: "nextPageToken,files(id,name,md5Checksum,size)")]
            if let page { c.queryItems?.append(URLQueryItem(name: "pageToken", value: page)) }
            let result = try JSONDecoder().decode(DriveList.self, from: await request(c.url!)); files += result.files; page = result.nextPageToken
        } while page != nil
        return files
    }
    private func upload(name: String, data: Data, mime: String, folder: String?, id: String? = nil) async throws -> DriveFile {
        let boundary = "khachno-" + UUID().uuidString
        var metadata: [String: Any] = ["name": name]
        if id == nil, let folder { metadata["parents"] = [folder] }
        if mime == "application/vnd.google-apps.folder" { metadata["mimeType"] = mime }
        var body = Data("--\(boundary)\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n".utf8)
        body.append(try JSONSerialization.data(withJSONObject: metadata)); body.append(Data("\r\n--\(boundary)\r\nContent-Type: \(mime)\r\n\r\n".utf8)); body.append(data); body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        let path = id.map { "/" + $0 } ?? ""
        let url = URL(string: "https://www.googleapis.com/upload/drive/v3/files\(path)?uploadType=multipart&fields=id,name,md5Checksum,size")!
        let uploaded = try JSONDecoder().decode(DriveFile.self, from: await request(url, method: id == nil ? "POST" : "PATCH", data: body, type: "multipart/related; boundary=\(boundary)"))
        if mime != "application/vnd.google-apps.folder" {
            let hash = Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard uploaded.md5Checksum == hash else { throw AppError.message("Chưa xác minh được bản tải lên Drive. Giữ nguyên bản trên máy.") }
        }
        return uploaded
    }
    private func folder() async throws -> String {
        let folders = try await list("name = 'Quan Ly Khach No' and mimeType = 'application/vnd.google-apps.folder'")
        if let f = folders.first { return f.id }
        let data = try JSONSerialization.data(withJSONObject: ["name": "Quan Ly Khach No", "mimeType": "application/vnd.google-apps.folder"])
        let response = try await request(URL(string: "https://www.googleapis.com/drive/v3/files?fields=id,name")!, method: "POST", data: data, type: "application/json")
        return try JSONDecoder().decode(DriveFile.self, from: response).id
    }
    func download(_ id: String) async throws -> Data { try await request(URL(string: "https://www.googleapis.com/drive/v3/files/\(id)?alt=media")!) }
    func sync(_ store: Store) async {
        guard !busy, connected, store.ready else { return }
        busy = true; status = "Đang đồng bộ…"; defer { busy = false }
        do {
            let folderID = try await folder()
            let files = try await list("'\(folderID)' in parents")
            var combined = store.db.customers
            for file in files where file.name.hasPrefix("database-") && file.name.hasSuffix(".json") {
                let remote = try JSONDecoder().decode(Database.self, from: await download(file.id))
                guard remote.version == 1 else { throw AppError.message("Dữ liệu Drive thuộc phiên bản mới hơn. Cần cập nhật app.") }
                combined = Logic.merge(combined, remote.customers)
            }
            guard store.mergeCloud(combined) else { throw AppError.message("Không lưu được dữ liệu đồng bộ trên máy.") }
            // UI mutations are disabled during synchronization, keeping this snapshot consistent.
            var db = store.db
            for ci in db.customers.indices { for vi in db.customers[ci].visits.indices { for pi in db.customers[ci].visits[vi].photos.indices {
                var p = db.customers[ci].visits[vi].photos[pi]
                if let remote = p.remoteID, !files.contains(where: { $0.id == remote }) { p.remoteID = nil }
                if let remote = p.thumbnailRemoteID, !files.contains(where: { $0.id == remote }) { p.thumbnailRemoteID = nil }
                if p.remoteID == nil {
                    let url = store.photos.appendingPathComponent(p.filename)
                    guard FileManager.default.fileExists(atPath: url.path) else { throw AppError.message("Thiếu ảnh chưa sao lưu: \(p.filename).") }
                    p.remoteID = try await upload(name: p.filename, data: Data(contentsOf: url), mime: "image/jpeg", folder: folderID).id
                }
                if p.thumbnailRemoteID == nil {
                    p.thumbnailRemoteID = try await upload(name: p.thumbname, data: Data(contentsOf: store.photos.appendingPathComponent(p.thumbname)), mime: "image/jpeg", folder: folderID).id
                }
                let thumbURL = store.photos.appendingPathComponent(p.thumbname)
                if !FileManager.default.fileExists(atPath: thumbURL.path), let id = p.thumbnailRemoteID { try await download(id).write(to: thumbURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
                db.customers[ci].visits[vi].photos[pi] = p
            } } }
            let name = "database-\(deviceID).json"
            _ = try await upload(name: name, data: JSONEncoder().encode(db), mime: "application/json", folder: folderID, id: files.first { $0.name == name }?.id)
            guard store.transact({ $0 = db }) else { throw AppError.message("Đã tải lên nhưng chưa lưu trạng thái trên máy.") }
            lastSync = Date(); UserDefaults.standard.set(lastSync, forKey: "lastSync"); status = "Đã đồng bộ ✓"
            store.trimCache()
        } catch { self.error = error.localizedDescription; status = "Chưa đồng bộ xong — giữ dữ liệu trên máy" }
    }
    func loadPhoto(_ p: PhotoRef, store: Store) async -> UIImage? {
        if let image = store.image(p, full: true) { return image }
        guard connected, let id = p.remoteID else { error = "Ảnh chưa có trên máy. Kết nối Drive để tải lại."; return store.image(p) }
        do {
            let data = try await download(id)
            guard let image = UIImage(data: data) else { throw AppError.message("Tệp ảnh không hợp lệ.") }
            try data.write(to: store.photos.appendingPathComponent(p.filename), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return image
        } catch { self.error = error.localizedDescription; return store.image(p) }
    }
    func disconnect() { try? SecureToken.write(nil); accessToken = nil; expiry = .distantPast; connected = false; status = "Đã ngắt kết nối" }
}
