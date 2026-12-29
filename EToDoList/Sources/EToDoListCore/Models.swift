import Foundation

public struct TodoGroup: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var color: String
    public var order: Int
    public var createdAt: Date

    public init(id: UUID = UUID(), name: String, color: String = "#8E8E93", order: Int = 0, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.color = color
        self.order = order
        self.createdAt = createdAt
    }
}

public struct TodoTask: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var groupId: UUID?
    public var dueAt: Date?
    public var isCompleted: Bool
    public var createdAt: Date
    public var updatedAt: Date
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        groupId: UUID? = nil,
        dueAt: Date? = nil,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.groupId = groupId
        self.dueAt = dueAt
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
    }
}

public struct AppData: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var exportedAt: Date
    public var groups: [TodoGroup]
    public var tasks: [TodoTask]

    public init(schemaVersion: Int = AppData.currentSchemaVersion, exportedAt: Date = Date(), groups: [TodoGroup] = [], tasks: [TodoTask] = []) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.groups = groups
        self.tasks = tasks
    }

    public static func empty(at date: Date = Date()) -> AppData {
        AppData(schemaVersion: currentSchemaVersion, exportedAt: date, groups: [], tasks: [])
    }
}

/// 侧边栏筛选条件，同时也是任务列表的过滤规则。
public enum TaskFilter: Hashable, Sendable {
    case all
    case incomplete
    case today
    case overdue
    case completed
    case group(UUID)
    case ungrouped
}
