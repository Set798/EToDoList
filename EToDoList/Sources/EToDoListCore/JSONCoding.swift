import Foundation

public enum ISO8601DateCoding {
    /// 输出带本地时区偏移的 ISO 8601 字符串，例如 2026-12-29T10:00:00+08:00。
    public static func string(from date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        return formatter.string(from: date)
    }

    /// 兼容 Z、+08:00 以及带小数秒的 ISO 8601 字符串。
    public static func date(from string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: string) {
            return date
        }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: string)
    }
}

public enum JSONCoding {
    public static func makeEncoder(pretty: Bool = true) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.prettyPrinted, .withoutEscapingSlashes, .sortedKeys] : [.withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(ISO8601DateCoding.string(from: date))
        }
        return encoder
    }

    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = ISO8601DateCoding.date(from: string) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "无效的 ISO 8601 日期：\(string)")
            }
            return date
        }
        return decoder
    }

    public static func encode<T: Encodable>(_ value: T, pretty: Bool = true) throws -> Data {
        try makeEncoder(pretty: pretty).encode(value)
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try makeDecoder().decode(type, from: data)
    }
}

public enum DateFormats {
    public static func absolute(_ date: Date, timeZone: TimeZone = .current) -> String {
        format(date, "yyyy-MM-dd HH:mm", timeZone: timeZone)
    }

    public static func short(_ date: Date, timeZone: TimeZone = .current) -> String {
        format(date, "MM-dd HH:mm", timeZone: timeZone)
    }

    public static func detail(_ date: Date, timeZone: TimeZone = .current) -> String {
        format(date, "yyyy-MM-dd HH:mm:ss", timeZone: timeZone)
    }

    public static func endOfDay(for date: Date, calendar: Calendar = .current) -> Date {
        if let end = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: date) {
            return end
        }
        let start = calendar.startOfDay(for: date)
        return start.addingTimeInterval(24 * 60 * 60 - 1)
    }

    public static func todayEnd(now: Date = Date(), calendar: Calendar = .current) -> Date {
        endOfDay(for: now, calendar: calendar)
    }

    private static func format(_ date: Date, _ pattern: String, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}
