import Foundation

struct StoredZIP {
    static func crc(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xffffffff
        for b in data { c ^= UInt32(b); for _ in 0..<8 { c = (c >> 1) ^ ((c & 1) == 1 ? 0xedb88320 : 0) } }
        return c ^ 0xffffffff
    }
    static func make(_ files: [(String, Data)]) -> Data {
        var result = Data(); var directory = Data()
        func u16(_ v: UInt16) -> Data { var v = v.littleEndian; return withUnsafeBytes(of: &v) { Data($0) } }
        func u32(_ v: UInt32) -> Data { var v = v.littleEndian; return withUnsafeBytes(of: &v) { Data($0) } }
        for (name, data) in files {
            let n = Data(name.utf8), checksum = crc(data), offset = UInt32(result.count), size = UInt32(data.count)
            result.append(u32(0x04034b50)); result.append(u16(20)); result.append(u16(0x800)); result.append(u16(0)); result.append(u16(0)); result.append(u16(0x21)); result.append(u32(checksum)); result.append(u32(size)); result.append(u32(size)); result.append(u16(UInt16(n.count))); result.append(u16(0)); result.append(n); result.append(data)
            directory.append(u32(0x02014b50)); directory.append(u16(20)); directory.append(u16(20)); directory.append(u16(0x800)); directory.append(u16(0)); directory.append(u16(0)); directory.append(u16(0x21)); directory.append(u32(checksum)); directory.append(u32(size)); directory.append(u32(size)); directory.append(u16(UInt16(n.count))); directory.append(u16(0)); directory.append(u16(0)); directory.append(u16(0)); directory.append(u16(0)); directory.append(u32(0)); directory.append(u32(offset)); directory.append(n)
        }
        let offset = UInt32(result.count); result.append(directory)
        result.append(u32(0x06054b50)); result.append(u16(0)); result.append(u16(0)); result.append(u16(UInt16(files.count))); result.append(u16(UInt16(files.count))); result.append(u32(UInt32(directory.count))); result.append(u32(offset)); result.append(u16(0))
        return result
    }
    static func read(_ data: Data) throws -> [String: Data] {
        var offset = 0; var files: [String: Data] = [:]
        func number(_ at: Int, _ length: Int) throws -> Int {
            guard at >= 0, at + length <= data.count else { throw AppError.message("Tệp sao lưu bị thiếu dữ liệu.") }
            return (0..<length).reduce(0) { $0 | Int(data[at + $1]) << ($1 * 8) }
        }
        while offset + 4 <= data.count {
            let signature = try number(offset, 4)
            if signature == 0x02014b50 { break }
            guard signature == 0x04034b50, try number(offset + 8, 2) == 0, try number(offset + 6, 2) & 8 == 0 else { throw AppError.message("Chỉ hỗ trợ bản sao lưu ZIP do ứng dụng này tạo.") }
            let crcValue = try number(offset + 14, 4), size = try number(offset + 18, 4), nameSize = try number(offset + 26, 2), extraSize = try number(offset + 28, 2)
            let start = offset + 30, content = start + nameSize + extraSize
            guard content + size <= data.count, let name = String(data: data.subdata(in: start..<(start + nameSize)), encoding: .utf8), !name.contains(".."), !name.hasPrefix("/"), files[name] == nil else { throw AppError.message("Tệp sao lưu không hợp lệ.") }
            let value = data.subdata(in: content..<(content + size))
            guard UInt32(crcValue) == crc(value) else { throw AppError.message("Tệp sao lưu bị hỏng (CRC).") }
            files[name] = value; offset = content + size
        }
        guard !files.isEmpty else { throw AppError.message("Bản sao lưu trống.") }; return files
    }
}
enum ExcelExport {
    static func xml(_ s: String) -> String {
        String(s.unicodeScalars.filter { $0.value >= 32 || [9,10,13].contains($0.value) }).replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    static func make(_ customers: [Customer]) -> Data {
        let sorted = customers.sorted { $0.status.rawValue == $1.status.rawValue ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : $0.status.rawValue < $1.status.rawValue }
        return workbook(sheets: [("Tổng hợp", sorted)] + CustomerStatus.allCases.map { status in (status.rawValue, sorted.filter { $0.status == status }) })
    }
    private static func workbook(sheets: [(String, [Customer])]) -> Data {
        var files: [(String, Data)] = []
        func add(_ name: String, _ text: String) { files.append((name, Data(("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>" + text).utf8))) }
        let ns = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
        var overrides = ""; var names = ""; var rels = ""
        for (index, sheet) in sheets.enumerated() {
            let n = index + 1
            overrides += "<Override PartName=\"/xl/worksheets/sheet\(n).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
            names += "<sheet name=\"\(xml(sheet.0))\" sheetId=\"\(n)\" r:id=\"rId\(n)\"/>"
            rels += "<Relationship Id=\"rId\(n)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\(n).xml\"/>"
            let rows = [["Mã KH", "Tên KH", "Tình trạng KH"]] + sheet.1.map { [$0.code, $0.name, $0.status.rawValue] }
            let body = rows.enumerated().map { row, values in
                "<row r=\"\(row + 1)\" ht=\"23\" customHeight=\"1\">" + values.enumerated().map { col, value in
                    "<c r=\"\(["A","B","C"][col])\(row + 1)\" t=\"inlineStr\" s=\"\(row == 0 ? 1 : 0)\"><is><t xml:space=\"preserve\">\(xml(value))</t></is></c>"
                }.joined() + "</row>"
            }.joined()
            add("xl/worksheets/sheet\(n).xml", "<worksheet xmlns=\"\(ns)\"><sheetViews><sheetView workbookViewId=\"0\"><pane ySplit=\"1\" topLeftCell=\"A2\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews><cols><col min=\"1\" max=\"1\" width=\"20\" customWidth=\"1\"/><col min=\"2\" max=\"2\" width=\"32\" customWidth=\"1\"/><col min=\"3\" max=\"3\" width=\"34\" customWidth=\"1\"/></cols><sheetData>\(body)</sheetData><autoFilter ref=\"A1:C\(rows.count)\"/></worksheet>")
        }
        add("[Content_Types].xml", "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/>\(overrides)</Types>")
        add("_rels/.rels", "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>")
        add("xl/workbook.xml", "<workbook xmlns=\"\(ns)\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets>\(names)</sheets></workbook>")
        add("xl/_rels/workbook.xml.rels", "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">\(rels)<Relationship Id=\"styles\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/></Relationships>")
        add("xl/styles.xml", "<styleSheet xmlns=\"\(ns)\"><fonts count=\"2\"><font><sz val=\"11\"/><name val=\"Calibri\"/></font><font><b/><sz val=\"11\"/><color rgb=\"FFFFFFFF\"/><name val=\"Calibri\"/></font></fonts><fills count=\"3\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill><fill><patternFill patternType=\"solid\"><fgColor rgb=\"FF155E75\"/><bgColor indexed=\"64\"/></patternFill></fill></fills><borders count=\"1\"><border/></borders><cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs><cellXfs count=\"2\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/><xf numFmtId=\"0\" fontId=\"1\" fillId=\"2\" borderId=\"0\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\"/></cellXfs></styleSheet>")
        return StoredZIP.make(files)
    }
}
@MainActor enum Backup {
    static func export(_ store: Store, drive: DriveSync) async throws -> Data {
        let refs = store.db.customers.flatMap(\.visits).flatMap(\.photos)
        guard refs.count < 15000 else { throw AppError.message("Tập ảnh quá lớn cho sao lưu một tệp. Hãy dùng đồng bộ Drive.") }
        var files: [(String, Data)] = [("database.json", try JSONEncoder().encode(store.db))]
        var totalBytes = files[0].1.count
        for p in store.db.customers.flatMap(\.visits).flatMap(\.photos) {
            for (name, remote) in [(p.filename, p.remoteID), (p.thumbname, p.thumbnailRemoteID)] {
                let url = store.photos.appendingPathComponent(name)
                let data: Data
                if FileManager.default.fileExists(atPath: url.path) { data = try Data(contentsOf: url) }
                else if let remote { data = try await drive.download(remote) }
                else { throw AppError.message("Thiếu ảnh \(name). Chưa thể xuất bản sao lưu đầy đủ.") }
                totalBytes += data.count
                guard totalBytes < 200 * 1024 * 1024 else { throw AppError.message("Ảnh vượt 200 MB cho một bản sao lưu trên máy. Hãy dùng đồng bộ Drive để tránh quá tải bộ nhớ.") }
                files.append(("Photos/" + name, data))
            }
        }
        return StoredZIP.make(files)
    }
    static func restore(_ data: Data, store: Store) throws {
        guard data.count < 220 * 1024 * 1024 else { throw AppError.message("Bản sao lưu quá lớn để mở an toàn trên máy.") }
        let files = try StoredZIP.read(data)
        guard let json = files["database.json"] else { throw AppError.message("Không có dữ liệu hồ sơ trong bản sao lưu.") }
        let db = try JSONDecoder().decode(Database.self, from: json)
        guard db.version == 1, Set(db.customers.map(\.id)).count == db.customers.count else { throw AppError.message("Phiên bản hoặc mã định danh dữ liệu không hợp lệ.") }
        for p in db.customers.flatMap(\.visits).flatMap(\.photos) { for name in [p.filename, p.thumbname] {
            guard let bytes = files["Photos/" + name] else { throw AppError.message("Bản sao lưu thiếu ảnh \(name).") }
            try bytes.write(to: store.photos.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } }
        guard store.mergeCloud(db.customers) else { throw AppError.message("Không lưu được dữ liệu khôi phục.") }
    }
}
