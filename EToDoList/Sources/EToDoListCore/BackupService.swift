import Foundation

public enum BackupError: LocalizedError, Equatable {
    case invalidJSON(String)
    case unsupportedSchema(Int)
    case duplicateID(String)
    case emptyTaskTitle(String)
    case emptyGroupName
    case reservedGroupName
    case invalidCompletionState(String)
    case missingGroup(taskID: String, groupID: String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let detail):
            return "JSON 格式无效：\(detail)"
        case .unsupportedSchema(let version):
            return "不支持的数据版本：\(version)，当前仅支持版本 \(AppData.currentSchemaVersion)"
        case .duplicateID(let id):
            return "发现重复的 id：\(id)"
        case .emptyTaskTitle(let id):
            return "待办标题不能为空（id：\(id)）"
        case .emptyGroupName:
            return "分组名称不能为空"
        case .reservedGroupName:
            return "分组名称不能使用保留名称“未分组”"
        case .invalidCompletionState(let id):
            return "待办的完成状态与完成时间不一致（id：\(id)）"
        case .missingGroup(let taskID, let groupID):
            return "待办引用了不存在的分组（任务 id：\(taskID)，分组 id：\(groupID)）"
        }
    }
}

public enum ImportValidator {
    /// 校验导入数据并做无损规范化（去除标题/分组名首尾空白）。
    public static func validate(_ data: AppData) throws -> AppData {
        guard data.schemaVersion == AppData.currentSchemaVersion else {
            throw BackupError.unsupportedSchema(data.schemaVersion)
        }

        var seenIDs = Set<UUID>()
        var normalizedGroups: [TodoGroup] = []
        var groupIDs = Set<UUID>()

        for group in data.groups {
            guard seenIDs.insert(group.id).inserted else {
                throw BackupError.duplicateID(group.id.uuidString)
            }
            let name = group.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                throw BackupError.emptyGroupName
            }
            guard name != "未分组" else {
                throw BackupError.reservedGroupName
            }
            let color = group.color.trimmingCharacters(in: .whitespacesAndNewlines)
            var normalized = group
            normalized.name = name
            normalized.color = color.isEmpty ? "#8E8E93" : color
            normalizedGroups.append(normalized)
            groupIDs.insert(group.id)
        }

        var normalizedTasks: [TodoTask] = []
        for task in data.tasks {
            guard seenIDs.insert(task.id).inserted else {
                throw BackupError.duplicateID(task.id.uuidString)
            }
            let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else {
                throw BackupError.emptyTaskTitle(task.id.uuidString)
            }
            if task.isCompleted && task.completedAt == nil {
                throw BackupError.invalidCompletionState(task.id.uuidString)
            }
            if !task.isCompleted && task.completedAt != nil {
                throw BackupError.invalidCompletionState(task.id.uuidString)
            }
            if let groupID = task.groupId, !groupIDs.contains(groupID) {
                throw BackupError.missingGroup(taskID: task.id.uuidString, groupID: groupID.uuidString)
            }
            var normalized = task
            normalized.title = title
            normalizedTasks.append(normalized)
        }

        return AppData(
            schemaVersion: AppData.currentSchemaVersion,
            exportedAt: data.exportedAt,
            groups: normalizedGroups,
            tasks: normalizedTasks
        )
    }
}

public struct BackupService: Sendable {
    public let storage: DataStorage

    public init(storage: DataStorage = DataStorage()) {
        self.storage = storage
    }

    /// 导出为 UTF-8、带缩进、可直接阅读的 JSON。
    public func export(_ data: AppData, to url: URL, now: Date = Date()) throws {
        var exported = data
        exported.schemaVersion = AppData.currentSchemaVersion
        exported.exportedAt = now
        let bytes = try JSONCoding.encode(exported, pretty: true)
        try storage.atomicWrite(bytes, to: url)
    }

    public func readAndValidate(from url: URL) throws -> AppData {
        let bytes = try Data(contentsOf: url)
        return try decodeAndValidate(bytes)
    }

    public func decodeAndValidate(_ data: Data) throws -> AppData {
        let decoded: AppData
        do {
            decoded = try JSONCoding.decode(AppData.self, from: data)
        } catch {
            throw BackupError.invalidJSON(Self.describe(error))
        }
        return try ImportValidator.validate(decoded)
    }

    /// 覆盖当前数据前，把现有数据写入 backups/pre-import-<时间>.json。
    public func backupBeforeImport(_ data: AppData, now: Date = Date()) throws -> URL {
        var snapshot = data
        snapshot.schemaVersion = AppData.currentSchemaVersion
        snapshot.exportedAt = now
        let bytes = try JSONCoding.encode(snapshot, pretty: true)
        let url = storage.backupsDirectoryURL.appendingPathComponent("pre-import-\(Self.fileTimestamp(for: now)).json")
        try storage.atomicWrite(bytes, to: url)
        return url
    }

    public static func fileTimestamp(for date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter.string(from: date)
    }

    private static func describe(_ error: Error) -> String {
        guard let decodingError = error as? DecodingError else {
            return error.localizedDescription
        }
        switch decodingError {
        case .keyNotFound(let key, let context):
            let path = (context.codingPath + [key]).map(\.stringValue).joined(separator: ".")
            return "缺少字段 \(path)"
        case .typeMismatch(_, let context):
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            return "字段类型不正确 \(path)：\(context.debugDescription)"
        case .valueNotFound(_, let context):
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            return "字段值缺失 \(path)：\(context.debugDescription)"
        case .dataCorrupted(let context):
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            return path.isEmpty ? context.debugDescription : "\(path)：\(context.debugDescription)"
        @unknown default:
            return error.localizedDescription
        }
    }
}
