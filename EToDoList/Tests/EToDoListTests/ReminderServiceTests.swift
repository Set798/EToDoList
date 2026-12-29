import XCTest
@testable import EToDoListCore

final class ReminderServiceTests: XCTestCase {
    private let calendar = shanghaiCalendar()
    private lazy var now = isoDate("2026-12-29T16:00:00+08:00")

    func testNoDueDate() {
        let status = ReminderService.status(for: makeTask(), now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .none)
        XCTAssertNil(status.absoluteText)
        XCTAssertNil(status.relativeText)
        XCTAssertNil(status.badgeText)
    }

    func testOverdueStatus() {
        let task = makeTask(dueAt: isoDate("2026-12-27T13:00:00+08:00"))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .overdue)
        XCTAssertEqual(status.absoluteText, "2026-12-27 13:00")
        XCTAssertEqual(status.relativeText, "已逾期 2 天 3 小时")
        XCTAssertEqual(status.badgeText, "已逾期")
    }

    func testOverdueUnderOneMinute() {
        let task = makeTask(dueAt: now.addingTimeInterval(-30))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .overdue)
        XCTAssertEqual(status.relativeText, "已逾期 不到 1 分钟")
    }

    func testOverdueHoursAndMinutes() {
        let task = makeTask(dueAt: now.addingTimeInterval(-(2 * 3600 + 15 * 60)))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.relativeText, "已逾期 2 小时 15 分钟")
    }

    func testTodayStatus() {
        let task = makeTask(dueAt: isoDate("2026-12-29T18:00:00+08:00"))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .today)
        XCTAssertEqual(status.absoluteText, "2026-12-29 18:00")
        XCTAssertEqual(status.relativeText, "今天 18:00")
        XCTAssertEqual(status.badgeText, "今天到期")
    }

    func testDueExactlyNowIsTodayNotOverdue() {
        let task = makeTask(dueAt: now)
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .today)
    }

    func testTodayButAlreadyPassedIsOverdue() {
        let task = makeTask(dueAt: isoDate("2026-12-29T15:00:00+08:00"))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .overdue)
        XCTAssertEqual(status.badgeText, "已逾期")
        XCTAssertEqual(status.relativeText, "已逾期 1 小时")
    }

    func testTomorrowStatus() {
        let task = makeTask(dueAt: isoDate("2026-12-30T18:00:00+08:00"))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .upcoming)
        XCTAssertEqual(status.absoluteText, "2026-12-30 18:00")
        XCTAssertEqual(status.relativeText, "明天，剩余 1 天 2 小时")
        XCTAssertNil(status.badgeText)
    }

    func testFutureDaysStatus() {
        let task = makeTask(dueAt: isoDate("2027-01-01T16:00:00+08:00"))
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .upcoming)
        XCTAssertEqual(status.relativeText, "3 天后")
        XCTAssertNil(status.badgeText)
    }

    func testCompletedTaskIsNeverRed() {
        let task = makeTask(
            dueAt: isoDate("2026-12-27T13:00:00+08:00"),
            isCompleted: true,
            completedAt: isoDate("2026-12-28T09:00:00+08:00")
        )
        let status = ReminderService.status(for: task, now: now, calendar: calendar)
        XCTAssertEqual(status.urgency, .completed)
        XCTAssertEqual(status.absoluteText, "2026-12-27 13:00")
        XCTAssertNil(status.relativeText)
        XCTAssertNil(status.badgeText)
    }

    func testCountsExcludeCompletedAndSeparateOverdueFromToday() {
        let tasks = [
            makeTask(title: "overdue", dueAt: isoDate("2026-12-28T10:00:00+08:00")),
            makeTask(title: "today", dueAt: isoDate("2026-12-29T18:00:00+08:00")),
            makeTask(title: "today-passed", dueAt: isoDate("2026-12-29T09:00:00+08:00")),
            makeTask(title: "upcoming", dueAt: isoDate("2026-12-30T10:00:00+08:00")),
            makeTask(title: "no-due"),
            makeTask(
                title: "completed-overdue",
                dueAt: isoDate("2026-12-27T10:00:00+08:00"),
                isCompleted: true,
                completedAt: isoDate("2026-12-28T10:00:00+08:00")
            ),
        ]
        let counts = ReminderService.counts(for: tasks, now: now, calendar: calendar)
        XCTAssertEqual(counts, ReminderCounts(overdue: 2, today: 1))
    }

    func testSortingRules() {
        let base = isoDate("2026-12-29T10:00:00+08:00")
        func task(_ title: String, due: String?, createdOffset: TimeInterval, completed: Bool = false) -> TodoTask {
            makeTask(
                title: title,
                dueAt: due.map { isoDate($0) },
                isCompleted: completed,
                createdAt: base.addingTimeInterval(createdOffset),
                completedAt: completed ? base.addingTimeInterval(createdOffset) : nil
            )
        }

        let tasks = [
            task("A-due-later", due: "2026-12-30T10:00:00+08:00", createdOffset: 100),
            task("B-due-sooner", due: "2026-12-29T12:00:00+08:00", createdOffset: 200),
            task("C-no-due-old", due: nil, createdOffset: 300),
            task("D-no-due-new", due: nil, createdOffset: 400),
            task("E-done-due-later", due: "2026-12-28T10:00:00+08:00", createdOffset: 500, completed: true),
            task("F-done-due-sooner", due: "2026-12-27T10:00:00+08:00", createdOffset: 600, completed: true),
            task("G-same-due-newer", due: "2026-12-30T10:00:00+08:00", createdOffset: 700),
        ]

        let sorted = TaskSorting.sorted(tasks).map(\.title)
        XCTAssertEqual(sorted, [
            "B-due-sooner",
            "G-same-due-newer",
            "A-due-later",
            "D-no-due-new",
            "C-no-due-old",
            "F-done-due-sooner",
            "E-done-due-later",
        ])
    }
}
