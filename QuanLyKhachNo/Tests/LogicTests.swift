import XCTest
@testable import QuanLyKhachNo
final class LogicTests: XCTestCase {
    var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!; return c }
    func date(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }
    func testExactIntervalDoesNotPassEnd() {
        var db = Database(); var c = Customer(); c.name = "Bách"; var a = Appointment(); a.date = date("2026-10-01T15:00:00+07:00"); c.appointments = [a]; db.customers = [c]
        db.reminders.startMinute = 8 * 60 + 10; db.reminders.endMinute = 22 * 60 + 8; db.reminders.intervalHours = 1
        let events = Logic.reminderEvents(db, now: date("2026-09-29T00:00:00+07:00"), calendar: calendar)
        let repeated = events.filter { $0.id.contains("minute-") }
        XCTAssertEqual(repeated.count, 14)
        XCTAssertEqual(calendar.component(.hour, from: repeated.last!.date), 21)
        XCTAssertEqual(calendar.component(.minute, from: repeated.last!.date), 10)
        XCTAssertTrue(events.contains { $0.title.hasPrefix("Ngày mai") && calendar.component(.day, from: $0.date) == 30 })
    }
    func testDoneAppointmentCancelsAllEvents() {
        var db = Database(); var c = Customer(); var a = Appointment(); a.date = Date().addingTimeInterval(100000); a.done = true; c.appointments = [a]; db.customers = [c]
        XCTAssertTrue(Logic.reminderEvents(db).isEmpty)
    }
    func testPriorityAndOverdueSorting() {
        let now = date("2026-10-01T12:00:00+07:00")
        var p = Customer(); p.priority = true; p.name = "Ưu tiên"
        var late = Customer(); late.name = "Quá hẹn"; var a = Appointment(); a.date = date("2026-09-30T10:00:00+07:00"); late.appointments = [a]
        var normal = Customer(); normal.name = "Không hẹn"
        XCTAssertEqual(Logic.sorted([normal, late, p], now: now, calendar: calendar).map(\.id), [p.id, late.id, normal.id])
    }
    func testMergePreservesHistoryAndCompletion() {
        var a = Customer(); a.code = "001"; a.visits = [Visit(outcome: "A", note: "A", location: nil)]; var ap = Appointment(); a.appointments = [ap]
        var b = a; b.visits.append(Visit(outcome: "B", note: "B", location: nil)); ap.done = true; ap.updatedAt = Date().addingTimeInterval(10); b.appointments = [ap]
        let merged = Logic.merge([a], [b]); XCTAssertEqual(merged.count, 1); XCTAssertEqual(merged[0].visits.count, 2); XCTAssertTrue(merged[0].appointments[0].done)
    }
    func testExcelIsRealZIPWithFiveSheetsAndLiteralCells() throws {
        var c = Customer(); c.code = "001"; c.name = "=1+1 & Bách"; c.status = .promise
        let data = ExcelExport.make([c]); let files = try StoredZIP.read(data)
        XCTAssertEqual(files.keys.filter { $0.hasPrefix("xl/worksheets/sheet") }.count, 5)
        let sheet = String(data: files["xl/worksheets/sheet1.xml"]!, encoding: .utf8)!
        XCTAssertTrue(sheet.contains("=1+1 &amp; Bách")); XCTAssertTrue(sheet.contains("inlineStr")); XCTAssertFalse(sheet.contains("<f>"))
        XCTAssertEqual(StoredZIP.crc(Data("123456789".utf8)), 0xcbf43926)
    }
    func testCorruptBackupRejected() throws {
        var data = StoredZIP.make([("a.txt", Data("hello".utf8))]); data[35] ^= 1
        XCTAssertThrowsError(try StoredZIP.read(data))
    }
    func testSearchVietnamese() { XCTAssertEqual(Logic.normalized("Đặng Ngọc Bách"), "dang ngoc bach") }
}
