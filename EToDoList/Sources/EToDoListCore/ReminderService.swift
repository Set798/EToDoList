import Foundation

public enum DueUrgency: Equatable, Sendable {
    case none
    case overdue
    case today
    case upcoming
    case completed
}

public struct DueStatus: Equatable, Sendable {
    public let urgency: DueUrgency
    public let absoluteText: String?
    public let relativeText: String?
    public let badgeText: String?

    public init(urgency: DueUrgency, absoluteText: String?, relativeText: String?, badgeText: String?) {
        self.urgency = urgency
        self.absoluteText = absoluteText
        self.relativeText = relativeText
        self.badgeText = badgeText
    }
}

public struct ReminderCounts: Equatable, Sendable {
    public let overdue: Int
    public let today: Int

    public init(overdue: Int = 0, today: Int = 0) {
        self.overdue = overdue
        self.today = today
    }
}

public enum ReminderService {
    /// 计算单条待办的截止状态。已完成任务返回 .completed，不参与逾期/今日标红。
    public static func status(for task: TodoTask, now: Date, calendar: Calendar = .current) -> DueStatus {
        guard let dueAt = task.dueAt else {
            return DueStatus(urgency: .none, absoluteText: nil, relativeText: nil, badgeText: nil)
        }

        let absolute = DateFormats.absolute(dueAt, timeZone: calendar.timeZone)

        if task.isCompleted {
            return DueStatus(urgency: .completed, absoluteText: absolute, relativeText: nil, badgeText: nil)
        }

        if now > dueAt {
            let duration = durationText(now.timeIntervalSince(dueAt))
            return DueStatus(
                urgency: .overdue,
                absoluteText: absolute,
                relativeText: "已逾期 \(duration)",
                badgeText: "已逾期"
            )
        }

        if calendar.isDate(dueAt, inSameDayAs: now) {
            let time = DateFormats.absolute(dueAt, timeZone: calendar.timeZone).suffix(5)
            return DueStatus(
                urgency: .today,
                absoluteText: absolute,
                relativeText: "今天 \(time)",
                badgeText: "今天到期"
            )
        }

        let dayDifference = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: dueAt)
        ).day ?? 0

        let relative: String
        if dayDifference == 1 {
            relative = "明天，剩余 \(durationText(dueAt.timeIntervalSince(now)))"
        } else {
            relative = "\(max(dayDifference, 1)) 天后"
        }

        return DueStatus(urgency: .upcoming, absoluteText: absolute, relativeText: relative, badgeText: nil)
    }

    public static func counts(for tasks: [TodoTask], now: Date, calendar: Calendar = .current) -> ReminderCounts {
        var overdue = 0
        var today = 0
        for task in tasks {
            switch status(for: task, now: now, calendar: calendar).urgency {
            case .overdue:
                overdue += 1
            case .today:
                today += 1
            default:
                break
            }
        }
        return ReminderCounts(overdue: overdue, today: today)
    }

    private static func durationText(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(max(0, seconds) / 60)
        let days = totalMinutes / 1440
        let hours = (totalMinutes % 1440) / 60
        let minutes = totalMinutes % 60

        if days > 0 {
            return hours > 0 ? "\(days) 天 \(hours) 小时" : "\(days) 天"
        }
        if hours > 0 {
            return minutes > 0 ? "\(hours) 小时 \(minutes) 分钟" : "\(hours) 小时"
        }
        if minutes > 0 {
            return "\(minutes) 分钟"
        }
        return "不到 1 分钟"
    }
}

public enum TaskSorting {
    /// 未完成优先；有截止时间按升序；无截止时间置后；同条件按创建时间倒序。
    public static func sorted(_ tasks: [TodoTask]) -> [TodoTask] {
        tasks.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }
            switch (lhs.dueAt, rhs.dueAt) {
            case let (left?, right?):
                if left != right {
                    return left < right
                }
            case (nil, .some(_)):
                return false
            case (.some(_), nil):
                return true
            case (nil, nil):
                break
            }
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt > rhs.createdAt
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
