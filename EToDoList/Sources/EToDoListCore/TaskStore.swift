import Foundation
import Observation

@MainActor
@Observable
public final class TaskStore {
    public private(set) var data: AppData

    /// 用于逾期/今日状态展示的“当前时间”，启动时计算并每分钟刷新。
    public var now: Date
    public var saveError: String?
    public var loadError: String?

    public let storage: DataStorage
    public let backupService: BackupService

    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private var timer: Timer?

    public init(
        storage: DataStorage = DataStorage(),
        backupService: BackupService? = nil,
        startClock: Bool = true,
        clock: @escaping () -> Date = Date.init
    ) {
        self.storage = storage
        self.backupService = backupService ?? BackupService(storage: storage)
        self.clock = clock
        let initialNow = clock()
        self.now = initialNow
        self.data = AppData.empty(at: initialNow)
        loadInitialData()
        if startClock {
            startTimer()
        }
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: - 读取与派生状态

    public var groups: [TodoGroup] {
        data.groups.sorted { lhs, rhs in
            if lhs.order != rhs.order {
                return lhs.order < rhs.order
            }
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt < rhs.createdAt
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    public func group(for id: UUID?) -> TodoGroup? {
        guard let id else { return nil }
        return data.groups.first { $0.id == id }
    }

    public var incompleteCount: Int {
        data.tasks.reduce(0) { $0 + ($1.isCompleted ? 0 : 1) }
    }

    public var completedCount: Int {
        data.tasks.reduce(0) { $0 + ($1.isCompleted ? 1 : 0) }
    }

    public var reminderCounts: ReminderCounts {
        ReminderService.counts(for: data.tasks, now: now)
    }

    public var overdueCount: Int {
        reminderCounts.overdue
    }

    public var todayCount: Int {
        reminderCounts.today
    }

    public func incompleteCount(forGroup groupID: UUID?) -> Int {
        data.tasks.reduce(0) { partial, task in
            partial + ((!task.isCompleted && task.groupId == groupID) ? 1 : 0)
        }
    }

    public func count(for filter: TaskFilter) -> Int {
        switch filter {
        case .all:
            return data.tasks.count
        case .incomplete:
            return incompleteCount
        case .today:
            return todayCount
        case .overdue:
            return overdueCount
        case .completed:
            return completedCount
        case .group(let id):
            return incompleteCount(forGroup: id)
        case .ungrouped:
            return incompleteCount(forGroup: nil)
        }
    }

    public func tasks(for filter: TaskFilter) -> [TodoTask] {
        let matching: [TodoTask]
        switch filter {
        case .all:
            matching = data.tasks
        case .incomplete:
            matching = data.tasks.filter { !$0.isCompleted }
        case .completed:
            matching = data.tasks.filter { $0.isCompleted }
        case .today:
            matching = data.tasks.filter { task in
                !task.isCompleted && ReminderService.status(for: task, now: now).urgency == .today
            }
        case .overdue:
            matching = data.tasks.filter { task in
                !task.isCompleted && ReminderService.status(for: task, now: now).urgency == .overdue
            }
        case .group(let id):
            matching = data.tasks.filter { $0.groupId == id }
        case .ungrouped:
            matching = data.tasks.filter { $0.groupId == nil }
        }
        return TaskSorting.sorted(matching)
    }

    // MARK: - 待办增删改

    @discardableResult
    public func addTask(
        title: String,
        notes: String = "",
        groupId: UUID? = nil,
        dueAt: Date? = nil,
        now: Date? = nil
    ) -> TodoTask? {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return nil }

        let timestamp = now ?? clock()
        let validGroupID = groupId.flatMap { id in data.groups.contains { $0.id == id } ? id : nil }
        let task = TodoTask(
            title: trimmedTitle,
            notes: notes,
            groupId: validGroupID,
            dueAt: dueAt,
            isCompleted: false,
            createdAt: timestamp,
            updatedAt: timestamp,
            completedAt: nil
        )
        data.tasks.append(task)
        save()
        return task
    }

    @discardableResult
    public func updateTask(
        id: UUID,
        title: String,
        notes: String,
        groupId: UUID?,
        dueAt: Date?,
        now: Date? = nil
    ) -> Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty, let index = data.tasks.firstIndex(where: { $0.id == id }) else {
            return false
        }
        let validGroupID = groupId.flatMap { candidate in data.groups.contains { $0.id == candidate } ? candidate : nil }
        let timestamp = now ?? clock()
        data.tasks[index].title = trimmedTitle
        data.tasks[index].notes = notes
        data.tasks[index].groupId = validGroupID
        data.tasks[index].dueAt = dueAt
        data.tasks[index].updatedAt = timestamp
        save()
        return true
    }

    @discardableResult
    public func toggleCompletion(id: UUID, now: Date? = nil) -> Bool {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return false }
        let timestamp = now ?? clock()
        if data.tasks[index].isCompleted {
            data.tasks[index].isCompleted = false
            data.tasks[index].completedAt = nil
        } else {
            data.tasks[index].isCompleted = true
            data.tasks[index].completedAt = timestamp
        }
        data.tasks[index].updatedAt = timestamp
        save()
        return true
    }

    @discardableResult
    public func deleteTask(id: UUID) -> Bool {
        guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return false }
        data.tasks.remove(at: index)
        save()
        return true
    }

    // MARK: - 分组管理

    public func normalizedGroupName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "未分组" else { return nil }
        return trimmed
    }

    public func isGroupNameTaken(_ name: String, excluding excludedID: UUID? = nil) -> Bool {
        let target = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return data.groups.contains { group in
            group.id != excludedID && group.name.compare(target, options: [.caseInsensitive, .widthInsensitive]) == .orderedSame
        }
    }

    @discardableResult
    public func addGroup(name: String, colorHex: String = "#8E8E93", now: Date? = nil) -> TodoGroup? {
        guard let normalized = normalizedGroupName(name), !isGroupNameTaken(normalized) else {
            return nil
        }
        let timestamp = now ?? clock()
        let nextOrder = (data.groups.map(\.order).max() ?? -1) + 1
        let trimmedColor = colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = TodoGroup(
            name: normalized,
            color: trimmedColor.isEmpty ? "#8E8E93" : trimmedColor,
            order: nextOrder,
            createdAt: timestamp
        )
        data.groups.append(group)
        save()
        return group
    }

    @discardableResult
    public func updateGroup(id: UUID, name: String, colorHex: String, now: Date? = nil) -> Bool {
        guard let index = data.groups.firstIndex(where: { $0.id == id }),
              let normalized = normalizedGroupName(name),
              !isGroupNameTaken(normalized, excluding: id) else {
            return false
        }
        let trimmedColor = colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        data.groups[index].name = normalized
        data.groups[index].color = trimmedColor.isEmpty ? "#8E8E93" : trimmedColor
        save()
        return true
    }

    /// 删除分组，并把组内任务（含已完成）移到“未分组”。
    @discardableResult
    public func deleteGroup(id: UUID, now: Date? = nil) -> Bool {
        guard let index = data.groups.firstIndex(where: { $0.id == id }) else { return false }
        let timestamp = now ?? clock()
        data.groups.remove(at: index)
        for taskIndex in data.tasks.indices where data.tasks[taskIndex].groupId == id {
            data.tasks[taskIndex].groupId = nil
            data.tasks[taskIndex].updatedAt = timestamp
        }
        save()
        return true
    }

    public func moveGroup(id: UUID, offset: Int) {
        var ordered = groups
        guard let index = ordered.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard ordered.indices.contains(target), target != index else { return }
        ordered.swapAt(index, target)
        applyGroupOrder(ordered)
        save()
    }

    public func moveGroups(fromOffsets source: IndexSet, toOffset destination: Int) {
        let ordered = groups
        let moving = source.sorted().compactMap { ordered.indices.contains($0) ? ordered[$0] : nil }
        guard !moving.isEmpty else { return }
        var remaining = ordered.enumerated().compactMap { source.contains($0.offset) ? nil : $0.element }
        let removedBeforeDestination = source.filter { $0 < destination }.count
        let insertionIndex = max(0, min(destination - removedBeforeDestination, remaining.count))
        remaining.insert(contentsOf: moving, at: insertionIndex)
        applyGroupOrder(remaining)
        save()
    }

    private func applyGroupOrder(_ ordered: [TodoGroup]) {
        for (index, group) in ordered.enumerated() {
            if let dataIndex = data.groups.firstIndex(where: { $0.id == group.id }) {
                data.groups[dataIndex].order = index
            }
        }
    }

    // MARK: - 持久化、导出与导入

    public func refreshNow() {
        now = clock()
    }

    public func retrySave() {
        save()
    }

    /// 所有变更后立即调用：更新时间戳并原子写入 data.json，失败时记录错误供界面提示。
    public func save() {
        data.exportedAt = clock()
        do {
            try storage.save(data)
            saveError = nil
        } catch {
            saveError = "保存失败：\(error.localizedDescription)"
        }
    }

    public func exportJSON(to url: URL, now: Date? = nil) throws {
        try backupService.export(data, to: url, now: now ?? clock())
    }

    /// 导入已校验的数据：先备份当前数据，再原子替换；任一步失败都不改变内存与磁盘中的原数据。
    @discardableResult
    public func importData(_ candidate: AppData, now: Date? = nil) throws -> URL {
        let timestamp = now ?? clock()
        let validated = try ImportValidator.validate(candidate)
        let backupURL = try backupService.backupBeforeImport(data, now: timestamp)

        var newData = validated
        newData.exportedAt = timestamp
        try storage.save(newData)

        data = newData
        self.now = clock()
        saveError = nil
        return backupURL
    }

    // MARK: - 启动加载与分钟刷新

    private func loadInitialData() {
        do {
            if let loaded = try storage.loadIfExists() {
                data = try ImportValidator.validate(loaded)
            } else {
                let empty = AppData.empty(at: clock())
                data = empty
                do {
                    try storage.save(empty)
                } catch {
                    saveError = "无法创建数据文件：\(error.localizedDescription)"
                }
            }
        } catch {
            let corruptBackup = storage.backupCorruptDataFile(at: clock())
            data = AppData.empty(at: clock())
            if let corruptBackup {
                do {
                    try storage.save(data)
                } catch {
                    saveError = "无法写入新数据文件：\(error.localizedDescription)"
                }
                loadError = "数据文件无法解析，已将原文件备份为 \(corruptBackup.lastPathComponent)，并以空数据启动。\n\(error.localizedDescription)"
            } else {
                loadError = "数据文件无法解析，且自动备份失败。请先手动备份原文件。\n\(error.localizedDescription)"
            }
        }
    }

    private func startTimer() {
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNow()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
