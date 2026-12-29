import Foundation
@testable import EToDoListCore

final class TestClock {
    var now: Date

    init(_ now: Date) {
        self.now = now
    }

    func advance(_ seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
    }
}

func makeTemporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("EToDoListTests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

func removeTemporaryDirectory(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
}

func shanghaiCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    calendar.locale = Locale(identifier: "en_US_POSIX")
    return calendar
}

func isoDate(_ string: String) -> Date {
    guard let date = ISO8601DateCoding.date(from: string) else {
        fatalError("Invalid test date: \(string)")
    }
    return date
}

func makeTask(
    title: String = "测试待办",
    notes: String = "",
    groupId: UUID? = nil,
    dueAt: Date? = nil,
    isCompleted: Bool = false,
    createdAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
    updatedAt: Date? = nil,
    completedAt: Date? = nil
) -> TodoTask {
    TodoTask(
        title: title,
        notes: notes,
        groupId: groupId,
        dueAt: dueAt,
        isCompleted: isCompleted,
        createdAt: createdAt,
        updatedAt: updatedAt ?? createdAt,
        completedAt: completedAt
    )
}
