import Foundation

enum VietnamTimeFormat {
    static let timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
    static let locale = Locale(identifier: "vi_VN")

    static var clock: Date.FormatStyle {
        var style = Date.FormatStyle()
            .hour(.twoDigitsNoAMPM)
            .minute(.twoDigits)
            .second(.twoDigits)
        style.locale = locale
        style.timeZone = timeZone
        return style
    }

    static var date: Date.FormatStyle {
        var style = Date.FormatStyle()
            .weekday(.wide)
            .day(.twoDigits)
            .month(.twoDigits)
            .year(.defaultDigits)
        style.locale = locale
        style.timeZone = timeZone
        return style
    }
}
