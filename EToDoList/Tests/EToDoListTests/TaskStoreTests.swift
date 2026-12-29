import XCTest
@testable import EToDoListCore

@MainActor
final class TaskStoreTests: XCTestCase {
    private let baseDate = isoDate("2026-12-29T10:00:00+08:00")

    private func makeContext() -> (store: TaskStore, clock: TestClock, directory: URL) {
        let directory = makeTemporaryDirectory()
        addTeardownBlock {
            removeTemporaryDirectory(directory)
        }
        let clock = TestClock(baseDate)
        let storage = DataStorage(baseDirectory: directory)
        let store = TaskStore(storage: storage, startClock: false, clock: { clock.now })
        return (store, clock, directory)
    }

    private func reloadStore(_ context: (store: TaskStore, clock: TestClock, directory: URL)) -> TaskStore {
        let storage = DataStorage(baseDirectory: context.directory)
        let clock = context.clock
        return TaskStore(storage: storage, startClock: false, clock: { clock.now })
    }

    // MARK: - 添加与自动保存

    func testAddTaskTrimsTitleAndPersistsImmediately() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock

        let task = try XCTUnwrap(store.addTask(title: "  写周报  "))

        XCTAssertEqual(task.title, "写周报")
        XCTAssertEqual(task.notes, "")
        XCTAssertNil(task.groupId)
        XCTAssertNil(task.dueAt)
        XCTAssertFalse(task.isCompleted)
        XCTAssertEqual(task.createdAt, clock.now)
        XCTAssertEqual(task.updatedAt, clock.now)
        XCTAssertNil(task.completedAt)
        XCTAssertNil(store.saveError)
        XCTAssertEqual(store.data.tasks.count, 1)
        XCTAssertEqual(store.count(for: .all), 1)
        XCTAssertEqual(store.incompleteCount, 1)
        XCTAssertEqual(store.incompleteCount(forGroup: nil), 1)

        let reloaded = reloadStore(context)
        XCTAssertEqual(reloaded.data.tasks.map(\.title), ["写周报"])
        XCTAssertEqual(reloaded.data.tasks.map(\.id), [task.id])
    }

    func testAddTaskRejectsEmptyTitleAndUnknownGroupFallsBackToUngrouped() throws {
        let context = makeContext()
        let store = context.store

        XCTAssertNil(store.addTask(title: "   "))
        XCTAssertTrue(store.data.tasks.isEmpty)

        let task = try XCTUnwrap(store.addTask(title: "无分组任务", groupId: UUID()))
        XCTAssertNil(task.groupId)
        XCTAssertEqual(store.data.tasks.count, 1)
    }

    // MARK: - 完成状态

    func testToggleCompletionSetsAndClearsCompletedAt() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        let task = try XCTUnwrap(store.addTask(title: "写周报"))

        clock.advance(3600)
        XCTAssertTrue(store.toggleCompletion(id: task.id))

        var current = try XCTUnwrap(store.data.tasks.first)
        XCTAssertTrue(current.isCompleted)
        XCTAssertEqual(current.completedAt, clock.now)
        XCTAssertEqual(current.updatedAt, clock.now)
        XCTAssertEqual(current.createdAt, baseDate)
        XCTAssertEqual(store.completedCount, 1)
        XCTAssertEqual(store.incompleteCount, 0)

        clock.advance(7200)
        XCTAssertTrue(store.toggleCompletion(id: task.id))

        current = try XCTUnwrap(store.data.tasks.first)
        XCTAssertFalse(current.isCompleted)
        XCTAssertNil(current.completedAt)
        XCTAssertEqual(current.updatedAt, clock.now)
        XCTAssertEqual(store.completedCount, 0)
        XCTAssertEqual(store.incompleteCount, 1)

        let reloaded = reloadStore(context)
        XCTAssertNil(reloaded.data.tasks.first?.completedAt)
        XCTAssertFalse(reloaded.data.tasks.first?.isCompleted ?? true)
        XCTAssertFalse(store.toggleCompletion(id: UUID()))
    }

    // MARK: - 编辑与删除

    func testUpdateTaskChangesFieldsAndUpdatedAt() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        let group = try XCTUnwrap(store.addGroup(name: "工作"))
        let task = try XCTUnwrap(store.addTask(title: "旧标题", notes: "旧备注"))

        clock.advance(60)
        let due = isoDate("2026-12-30T18:00:00+08:00")
        XCTAssertTrue(store.updateTask(id: task.id, title: "  新标题  ", notes: "新备注", groupId: group.id, dueAt: due))

        let updated = try XCTUnwrap(store.data.tasks.first)
        XCTAssertEqual(updated.title, "新标题")
        XCTAssertEqual(updated.notes, "新备注")
        XCTAssertEqual(updated.groupId, group.id)
        XCTAssertEqual(updated.dueAt, due)
        XCTAssertEqual(updated.createdAt, baseDate)
        XCTAssertEqual(updated.updatedAt, clock.now)

        XCTAssertFalse(store.updateTask(id: task.id, title: "   ", notes: "x", groupId: nil, dueAt: nil))
        XCTAssertEqual(store.data.tasks.first?.title, "新标题")
        XCTAssertFalse(store.updateTask(id: UUID(), title: "x", notes: "", groupId: nil, dueAt: nil))

        let reloaded = reloadStore(context)
        XCTAssertEqual(reloaded.data.tasks.first?.title, "新标题")
        XCTAssertEqual(reloaded.data.tasks.first?.dueAt, due)
        XCTAssertEqual(reloaded.data.tasks.first?.groupId, group.id)
    }

    func testUpdateTaskFallsBackToUngroupedForUnknownGroup() throws {
        let context = makeContext()
        let store = context.store
        let task = try XCTUnwrap(store.addTask(title: "任务"))

        XCTAssertTrue(store.updateTask(id: task.id, title: "任务", notes: "", groupId: UUID(), dueAt: nil))
        XCTAssertNil(store.data.tasks.first?.groupId)
    }

    func testDeleteTask() throws {
        let context = makeContext()
        let store = context.store
        let task = try XCTUnwrap(store.addTask(title: "待删除"))

        XCTAssertTrue(store.deleteTask(id: task.id))
        XCTAssertTrue(store.data.tasks.isEmpty)
        XCTAssertFalse(store.deleteTask(id: task.id))
        XCTAssertTrue(reloadStore(context).data.tasks.isEmpty)
    }

    // MARK: - 分组

    func testGroupCreationValidationAndRename() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock

        let work = try XCTUnwrap(store.addGroup(name: " 工作 ", colorHex: "#FF3B30"))
        let life = try XCTUnwrap(store.addGroup(name: "生活"))
        let study = try XCTUnwrap(store.addGroup(name: "学习"))

        XCTAssertEqual(work.name, "工作")
        XCTAssertEqual(work.order, 0)
        XCTAssertEqual(life.order, 1)
        XCTAssertEqual(study.order, 2)
        XCTAssertEqual(life.color, "#8E8E93")

        XCTAssertNil(store.addGroup(name: "工作"))
        XCTAssertNil(store.addGroup(name: "  工作  "))
        XCTAssertNil(store.addGroup(name: "未分组"))
        XCTAssertNil(store.addGroup(name: "   "))
        let workLatin = try XCTUnwrap(store.addGroup(name: "Work"))
        XCTAssertNil(store.addGroup(name: "work"))
        XCTAssertTrue(store.deleteGroup(id: workLatin.id))

        clock.advance(60)
        XCTAssertTrue(store.updateGroup(id: life.id, name: " 健康 ", colorHex: "#34C759"))
        XCTAssertEqual(store.group(for: life.id)?.name, "健康")
        XCTAssertEqual(store.group(for: life.id)?.color, "#34C759")
        XCTAssertEqual(store.group(for: life.id)?.createdAt, baseDate)
        XCTAssertFalse(store.updateGroup(id: life.id, name: "工作", colorHex: "#000000"))
        XCTAssertTrue(store.updateGroup(id: life.id, name: "健康", colorHex: "#34C759"))
        XCTAssertFalse(store.updateGroup(id: UUID(), name: "不存在", colorHex: "#000000"))

        let reloaded = reloadStore(context)
        XCTAssertEqual(reloaded.groups.map(\.name), ["工作", "健康", "学习"])
    }

    func testGroupReordering() throws {
        let context = makeContext()
        let store = context.store
        let work = try XCTUnwrap(store.addGroup(name: "工作"))
        let life = try XCTUnwrap(store.addGroup(name: "生活"))
        _ = try XCTUnwrap(store.addGroup(name: "学习"))

        XCTAssertEqual(store.groups.map(\.name), ["工作", "生活", "学习"])

        store.moveGroup(id: life.id, offset: -1)
        XCTAssertEqual(store.groups.map(\.name), ["生活", "工作", "学习"])
        XCTAssertEqual(store.groups.map(\.order), [0, 1, 2])

        store.moveGroup(id: life.id, offset: -1)
        XCTAssertEqual(store.groups.map(\.name), ["生活", "工作", "学习"])

        store.moveGroup(id: work.id, offset: 1)
        XCTAssertEqual(store.groups.map(\.name), ["生活", "学习", "工作"])

        store.moveGroup(id: work.id, offset: 5)
        XCTAssertEqual(store.groups.map(\.name), ["生活", "学习", "工作"])

        store.moveGroups(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(store.groups.map(\.name), ["学习", "工作", "生活"])
        XCTAssertEqual(store.groups.map(\.order), [0, 1, 2])

        store.moveGroups(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(store.groups.map(\.name), ["生活", "学习", "工作"])

        let reloaded = reloadStore(context)
        XCTAssertEqual(reloaded.groups.map(\.name), ["生活", "学习", "工作"])
    }

    func testDeleteGroupMovesAllItsTasksToUngrouped() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        let work = try XCTUnwrap(store.addGroup(name: "工作"))
        let life = try XCTUnwrap(store.addGroup(name: "生活"))

        let open = try XCTUnwrap(store.addTask(title: "未完成", groupId: work.id))
        let done = try XCTUnwrap(store.addTask(title: "已完成", groupId: work.id))
        XCTAssertTrue(store.toggleCompletion(id: done.id))
        let other = try XCTUnwrap(store.addTask(title: "其他组", groupId: life.id))

        clock.advance(3600)
        XCTAssertTrue(store.deleteGroup(id: work.id))

        XCTAssertEqual(store.groups.map(\.id), [life.id])
        let byID = Dictionary(uniqueKeysWithValues: store.data.tasks.map { ($0.id, $0) })
        XCTAssertNil(byID[open.id]?.groupId)
        XCTAssertNil(byID[done.id]?.groupId)
        XCTAssertEqual(byID[open.id]?.updatedAt, clock.now)
        XCTAssertEqual(byID[done.id]?.updatedAt, clock.now)
        XCTAssertEqual(byID[done.id]?.completedAt, baseDate)
        XCTAssertEqual(byID[other.id]?.groupId, life.id)
        XCTAssertEqual(byID[other.id]?.updatedAt, baseDate)
        XCTAssertFalse(store.deleteGroup(id: work.id))

        let reloaded = reloadStore(context)
        XCTAssertEqual(reloaded.groups.map(\.id), [life.id])
        XCTAssertEqual(reloaded.incompleteCount(forGroup: nil), 1)
    }

    // MARK: - 筛选与排序

    func testFilteringAndCounts() throws {
        let context = makeContext()
        let store = context.store
        let groupA = try XCTUnwrap(store.addGroup(name: "A"))
        let groupB = try XCTUnwrap(store.addGroup(name: "B"))

        let overdue = try XCTUnwrap(store.addTask(
            title: "overdue",
            groupId: groupA.id,
            dueAt: isoDate("2026-12-27T13:00:00+08:00"),
            now: baseDate
        ))
        let today = try XCTUnwrap(store.addTask(
            title: "today",
            groupId: groupA.id,
            dueAt: isoDate("2026-12-29T18:00:00+08:00"),
            now: baseDate.addingTimeInterval(10)
        ))
        let future = try XCTUnwrap(store.addTask(
            title: "future",
            groupId: groupB.id,
            dueAt: isoDate("2026-12-30T18:00:00+08:00"),
            now: baseDate.addingTimeInterval(20)
        ))
        let noDue = try XCTUnwrap(store.addTask(
            title: "no-due",
            now: baseDate.addingTimeInterval(30)
        ))
        let completedOverdue = try XCTUnwrap(store.addTask(
            title: "completed-overdue",
            groupId: groupA.id,
            dueAt: isoDate("2026-12-26T13:00:00+08:00"),
            now: baseDate.addingTimeInterval(40)
        ))
        XCTAssertTrue(store.toggleCompletion(id: completedOverdue.id))
        let completedNoDue = try XCTUnwrap(store.addTask(
            title: "completed-no-due",
            now: baseDate.addingTimeInterval(50)
        ))
        XCTAssertTrue(store.toggleCompletion(id: completedNoDue.id))

        XCTAssertEqual(store.reminderCounts, ReminderCounts(overdue: 1, today: 1))
        XCTAssertEqual(store.count(for: .all), 6)
        XCTAssertEqual(store.count(for: .incomplete), 4)
        XCTAssertEqual(store.count(for: .today), 1)
        XCTAssertEqual(store.count(for: .overdue), 1)
        XCTAssertEqual(store.count(for: .completed), 2)
        XCTAssertEqual(store.count(for: .group(groupA.id)), 2)
        XCTAssertEqual(store.count(for: .group(groupB.id)), 1)
        XCTAssertEqual(store.count(for: .ungrouped), 1)
        XCTAssertEqual(store.incompleteCount(forGroup: nil), 1)

        XCTAssertEqual(store.tasks(for: .all).map(\.title), [
            "overdue", "today", "future", "no-due", "completed-overdue", "completed-no-due",
        ])
        XCTAssertEqual(store.tasks(for: .incomplete).map(\.title), [
            "overdue", "today", "future", "no-due",
        ])
        XCTAssertEqual(store.tasks(for: .today).map(\.title), ["today"])
        XCTAssertEqual(store.tasks(for: .overdue).map(\.title), ["overdue"])
        XCTAssertEqual(store.tasks(for: .completed).map(\.title), [
            "completed-overdue", "completed-no-due",
        ])
        XCTAssertEqual(store.tasks(for: .group(groupA.id)).map(\.title), [
            "overdue", "today", "completed-overdue",
        ])
        XCTAssertEqual(store.tasks(for: .group(groupB.id)).map(\.title), ["future"])
        XCTAssertEqual(store.tasks(for: .ungrouped).map(\.title), [
            "no-due", "completed-no-due",
        ])
        XCTAssertEqual(Set(store.tasks(for: .incomplete).map(\.id)), Set([overdue.id, today.id, future.id, noDue.id]))
    }

    func testReminderCountsRefreshWhenClockMovesPastDue() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        _ = try XCTUnwrap(store.addTask(
            title: "即将到期",
            dueAt: isoDate("2026-12-29T16:30:00+08:00")
        ))

        XCTAssertEqual(store.todayCount, 1)
        XCTAssertEqual(store.overdueCount, 0)
        XCTAssertEqual(store.tasks(for: .today).map(\.title), ["即将到期"])

        clock.advance(7 * 3600)
        store.refreshNow()

        XCTAssertEqual(store.todayCount, 0)
        XCTAssertEqual(store.overdueCount, 1)
        XCTAssertEqual(store.tasks(for: .overdue).map(\.title), ["即将到期"])
        XCTAssertTrue(store.tasks(for: .today).isEmpty)
    }

    // MARK: - 导出、导入与备份

    func testExportImportBacksUpCurrentDataAndReplacesStore() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        let oldGroup = try XCTUnwrap(store.addGroup(name: "工作"))
        _ = try XCTUnwrap(store.addTask(title: "旧任务", groupId: oldGroup.id))

        let exportURL = context.directory.appendingPathComponent("export.json")
        clock.advance(60)
        try store.exportJSON(to: exportURL, now: clock.now)

        let exported = try JSONCoding.decode(AppData.self, from: Data(contentsOf: exportURL))
        XCTAssertEqual(exported.exportedAt, clock.now)
        XCTAssertEqual(exported.groups.map(\.name), ["工作"])
        XCTAssertEqual(exported.tasks.map(\.title), ["旧任务"])

        let newGroup = TodoGroup(name: "新分组", color: "#007AFF", order: 0, createdAt: clock.now)
        let newTask = TodoTask(
            title: "新任务",
            notes: "导入备注",
            groupId: newGroup.id,
            dueAt: isoDate("2026-12-31T09:00:00+08:00"),
            isCompleted: false,
            createdAt: clock.now,
            updatedAt: clock.now,
            completedAt: nil
        )
        let candidate = AppData(
            exportedAt: isoDate("2026-01-01T00:00:00+08:00"),
            groups: [newGroup],
            tasks: [newTask]
        )
        let importURL = context.directory.appendingPathComponent("import.json")
        try JSONCoding.encode(candidate).write(to: importURL)
        let validated = try store.backupService.readAndValidate(from: importURL)

        clock.advance(60)
        let importTime = clock.now
        let backupURL = try store.importData(validated, now: importTime)

        XCTAssertTrue(FileManager.default.fileExists(atPath: backupURL.path))
        XCTAssertEqual(backupURL.deletingLastPathComponent().lastPathComponent, "backups")
        XCTAssertTrue(backupURL.lastPathComponent.hasPrefix("pre-import-"))
        XCTAssertTrue(backupURL.lastPathComponent.hasSuffix(".json"))

        let backup = try JSONCoding.decode(AppData.self, from: Data(contentsOf: backupURL))
        XCTAssertEqual(backup.exportedAt, importTime)
        XCTAssertEqual(backup.groups.map(\.name), ["工作"])
        XCTAssertEqual(backup.tasks.map(\.title), ["旧任务"])

        XCTAssertEqual(store.data.groups.map(\.name), ["新分组"])
        XCTAssertEqual(store.data.tasks.map(\.title), ["新任务"])
        XCTAssertEqual(store.data.exportedAt, importTime)
        XCTAssertNil(store.saveError)

        let reloaded = reloadStore(context)
        XCTAssertEqual(reloaded.data.groups.map(\.name), ["新分组"])
        XCTAssertEqual(reloaded.data.tasks.map(\.title), ["新任务"])
        XCTAssertEqual(reloaded.data.tasks.first?.notes, "导入备注")
    }

    func testInvalidImportLeavesOriginalDataUntouched() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        _ = try XCTUnwrap(store.addTask(title: "原任务"))
        let before = store.data

        let badFile = context.directory.appendingPathComponent("bad.json")
        try Data("{ not json".utf8).write(to: badFile)
        XCTAssertThrowsError(try store.backupService.readAndValidate(from: badFile))

        let invalidCandidate = AppData(tasks: [makeTask(title: "   ")])
        XCTAssertThrowsError(try store.importData(invalidCandidate, now: clock.now)) { error in
            XCTAssertEqual(error as? BackupError, .emptyTaskTitle(invalidCandidate.tasks[0].id.uuidString))
        }

        XCTAssertEqual(store.data, before)
        XCTAssertEqual(try DataStorage(baseDirectory: context.directory).loadIfExists(), before)
        let backups = (try? FileManager.default.contentsOfDirectory(atPath: store.storage.backupsDirectoryURL.path)) ?? []
        XCTAssertTrue(backups.isEmpty, "校验失败时不应覆盖或产生导入备份")
    }

    func testImportSaveFailureStillKeepsOriginalDataAndWritesBackup() throws {
        let context = makeContext()
        let store = context.store
        let clock = context.clock
        _ = try XCTUnwrap(store.addTask(title: "原任务"))
        let before = store.data

        let backupsDirectory = store.storage.backupsDirectoryURL
        try FileManager.default.createDirectory(at: backupsDirectory, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: context.directory.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: context.directory.path)
        }

        let candidate = AppData(tasks: [makeTask(title: "新任务")])
        XCTAssertThrowsError(try store.importData(candidate, now: clock.now))

        XCTAssertEqual(store.data, before)
        XCTAssertEqual(try DataStorage(baseDirectory: context.directory).loadIfExists(), before)

        let backups = try FileManager.default.contentsOfDirectory(atPath: backupsDirectory.path)
        XCTAssertEqual(backups.count, 1)
        XCTAssertTrue(backups[0].hasPrefix("pre-import-"))
    }

    // MARK: - 启动加载与损坏恢复

    func testCorruptDataFileIsBackedUpAndAppStartsEmpty() throws {
        let directory = makeTemporaryDirectory()
        addTeardownBlock {
            removeTemporaryDirectory(directory)
        }
        let storage = DataStorage(baseDirectory: directory)
        let corruptBytes = Data("{ broken json".utf8)
        try corruptBytes.write(to: storage.dataFileURL)
        let clock = TestClock(baseDate)

        let store = TaskStore(storage: storage, startClock: false, clock: { clock.now })

        XCTAssertTrue(store.data.tasks.isEmpty)
        XCTAssertTrue(store.data.groups.isEmpty)
        XCTAssertNotNil(store.loadError)
        XCTAssertTrue(store.loadError?.contains("备份") ?? false)

        let backups = try FileManager.default.contentsOfDirectory(atPath: storage.backupsDirectoryURL.path)
        XCTAssertEqual(backups.count, 1)
        XCTAssertTrue(backups[0].hasPrefix("corrupt-"))
        XCTAssertTrue(backups[0].hasSuffix(".json"))
        XCTAssertEqual(try Data(contentsOf: storage.backupsDirectoryURL.appendingPathComponent(backups[0])), corruptBytes)

        let reloaded = try XCTUnwrap(storage.loadIfExists())
        XCTAssertEqual(reloaded.schemaVersion, AppData.currentSchemaVersion)
        XCTAssertTrue(reloaded.tasks.isEmpty)
    }
}
