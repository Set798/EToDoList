import XCTest
@testable import EToDoListCore

final class BackupServiceTests: XCTestCase {
    private var temporaryDirectory: URL!
    private var storage: DataStorage!
    private var service: BackupService!

    override func setUp() {
        super.setUp()
        temporaryDirectory = makeTemporaryDirectory()
        storage = DataStorage(baseDirectory: temporaryDirectory)
        service = BackupService(storage: storage)
    }

    override func tearDown() {
        removeTemporaryDirectory(temporaryDirectory)
        super.tearDown()
    }

    private func sampleData() -> AppData {
        let group = TodoGroup(
            name: "工作",
            color: "#FF3B30",
            order: 0,
            createdAt: isoDate("2026-12-29T10:00:00+08:00")
        )
        let task = TodoTask(
            title: "写周报",
            notes: "",
            groupId: group.id,
            dueAt: isoDate("2026-12-30T18:00:00+08:00"),
            isCompleted: false,
            createdAt: isoDate("2026-12-29T10:00:00+08:00"),
            updatedAt: isoDate("2026-12-29T10:00:00+08:00"),
            completedAt: nil
        )
        return AppData(
            exportedAt: isoDate("2026-12-29T10:00:00+08:00"),
            groups: [group],
            tasks: [task]
        )
    }

    private func assertValidationError(_ data: AppData, _ expected: BackupError, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try ImportValidator.validate(data), file: file, line: line) { error in
            XCTAssertEqual(error as? BackupError, expected, file: file, line: line)
        }
    }

    // MARK: - 校验

    func testValidateTrimsNamesAndNormalizesEmptyColor() throws {
        let group = TodoGroup(
            name: "  工作  ",
            color: "   ",
            order: 0,
            createdAt: isoDate("2026-12-29T10:00:00+08:00")
        )
        let task = TodoTask(
            title: "  写周报  ",
            notes: "  保留原样  ",
            groupId: group.id,
            dueAt: nil,
            isCompleted: false,
            createdAt: isoDate("2026-12-29T10:00:00+08:00"),
            updatedAt: isoDate("2026-12-29T10:00:00+08:00"),
            completedAt: nil
        )
        let original = AppData(
            exportedAt: isoDate("2026-12-29T10:00:00+08:00"),
            groups: [group],
            tasks: [task]
        )

        let validated = try ImportValidator.validate(original)
        XCTAssertEqual(validated.groups[0].name, "工作")
        XCTAssertEqual(validated.groups[0].color, "#8E8E93")
        XCTAssertEqual(validated.tasks[0].title, "写周报")
        XCTAssertEqual(validated.tasks[0].notes, "  保留原样  ")
        XCTAssertEqual(validated.exportedAt, original.exportedAt)
    }

    func testValidateRejectsUnsupportedSchema() {
        var data = sampleData()
        data.schemaVersion = 2
        assertValidationError(data, .unsupportedSchema(2))
    }

    func testValidateRejectsDuplicateIDs() {
        var data = sampleData()
        data.tasks.append(data.tasks[0])
        assertValidationError(data, .duplicateID(data.tasks[0].id.uuidString))

        var groupDuplicate = sampleData()
        groupDuplicate.groups.append(groupDuplicate.groups[0])
        assertValidationError(groupDuplicate, .duplicateID(groupDuplicate.groups[0].id.uuidString))

        let sharedID = UUID()
        let group = TodoGroup(id: sharedID, name: "工作", createdAt: isoDate("2026-12-29T10:00:00+08:00"))
        let task = TodoTask(id: sharedID, title: "写周报", createdAt: isoDate("2026-12-29T10:00:00+08:00"), updatedAt: isoDate("2026-12-29T10:00:00+08:00"))
        assertValidationError(AppData(groups: [group], tasks: [task]), .duplicateID(sharedID.uuidString))
    }

    func testValidateRejectsEmptyTaskTitle() {
        let task = makeTask(title: "   ")
        assertValidationError(AppData(tasks: [task]), .emptyTaskTitle(task.id.uuidString))
    }

    func testValidateRejectsEmptyAndReservedGroupNames() {
        assertValidationError(AppData(groups: [TodoGroup(name: "  ")]), .emptyGroupName)
        assertValidationError(AppData(groups: [TodoGroup(name: "未分组")]), .reservedGroupName)
    }

    func testValidateRejectsInconsistentCompletionState() {
        let completedWithoutDate = makeTask(title: "完成但没有时间", isCompleted: true, completedAt: nil)
        assertValidationError(AppData(tasks: [completedWithoutDate]), .invalidCompletionState(completedWithoutDate.id.uuidString))

        let openWithDate = makeTask(
            title: "未完成但有完成时间",
            isCompleted: false,
            completedAt: isoDate("2026-12-29T10:00:00+08:00")
        )
        assertValidationError(AppData(tasks: [openWithDate]), .invalidCompletionState(openWithDate.id.uuidString))
    }

    func testValidateRejectsTaskReferencingMissingGroup() {
        let missingGroupID = UUID()
        let task = makeTask(groupId: missingGroupID)
        assertValidationError(
            AppData(tasks: [task]),
            .missingGroup(taskID: task.id.uuidString, groupID: missingGroupID.uuidString)
        )
    }

    func testDecodeAndValidateRejectsInvalidJSON() {
        XCTAssertThrowsError(try service.decodeAndValidate(Data("not json".utf8))) { error in
            guard case .invalidJSON = error as? BackupError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
        }
    }

    func testDecodeAndValidateRejectsUnsupportedSchemaInJSON() {
        let json = """
        { "schemaVersion": 99, "exportedAt": "2026-12-29T10:00:00+08:00", "groups": [], "tasks": [] }
        """
        XCTAssertThrowsError(try service.decodeAndValidate(Data(json.utf8))) { error in
            XCTAssertEqual(error as? BackupError, .unsupportedSchema(99))
        }
    }

    func testDecodeAndValidateRejectsMissingFields() {
        let json = """
        { "schemaVersion": 1, "exportedAt": "2026-12-29T10:00:00+08:00", "groups": [] }
        """
        XCTAssertThrowsError(try service.decodeAndValidate(Data(json.utf8))) { error in
            guard case .invalidJSON(let detail) = error as? BackupError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
            XCTAssertTrue(detail.contains("tasks"))
        }
    }

    // MARK: - 导出

    func testExportWritesReadableUTF8JSON() throws {
        let data = sampleData()
        let now = isoDate("2026-12-29T17:30:00+08:00")
        let url = temporaryDirectory.appendingPathComponent("export.json")

        try service.export(data, to: url, now: now)

        let raw = try Data(contentsOf: url)
        let string = try XCTUnwrap(String(data: raw, encoding: .utf8))
        XCTAssertTrue(string.contains("\n"))
        XCTAssertTrue(string.contains("\"schemaVersion\" : 1"))
        XCTAssertTrue(string.contains("\"groups\""))
        XCTAssertTrue(string.contains("\"tasks\""))
        XCTAssertTrue(string.contains("写周报"))
        XCTAssertFalse(string.contains("\\u"))

        let decoded = try JSONCoding.decode(AppData.self, from: raw)
        XCTAssertEqual(decoded.exportedAt, now)
        XCTAssertEqual(decoded.groups, data.groups)
        XCTAssertEqual(decoded.tasks, data.tasks)
    }

    // MARK: - 导入前备份

    func testBackupBeforeImportUsesTimestampedPathAndPreservesData() throws {
        let data = sampleData()
        let now = isoDate("2026-12-29T18:00:00+08:00")

        let backupURL = try service.backupBeforeImport(data, now: now)

        let expectedName = "pre-import-\(BackupService.fileTimestamp(for: now)).json"
        XCTAssertEqual(backupURL.lastPathComponent, expectedName)
        XCTAssertEqual(backupURL.deletingLastPathComponent().lastPathComponent, "backups")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupURL.path))

        let decoded = try JSONCoding.decode(AppData.self, from: Data(contentsOf: backupURL))
        XCTAssertEqual(decoded.exportedAt, now)
        XCTAssertEqual(decoded.groups, data.groups)
        XCTAssertEqual(decoded.tasks, data.tasks)
    }

    func testBackupBeforeImportDoesNotOverwriteDifferentTimestamp() throws {
        let data = sampleData()
        let first = try service.backupBeforeImport(data, now: isoDate("2026-12-29T18:00:00+08:00"))
        let second = try service.backupBeforeImport(data, now: isoDate("2026-12-29T18:00:01+08:00"))
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: second.path))
    }

    func testReadAndValidateRoundTripAndInvalidFile() throws {
        let data = sampleData()
        let url = temporaryDirectory.appendingPathComponent("export.json")
        try service.export(data, to: url, now: isoDate("2026-12-29T17:30:00+08:00"))

        let validated = try service.readAndValidate(from: url)
        XCTAssertEqual(validated.groups, data.groups)
        XCTAssertEqual(validated.tasks, data.tasks)

        let badURL = temporaryDirectory.appendingPathComponent("bad.json")
        try Data("{ broken".utf8).write(to: badURL)
        XCTAssertThrowsError(try service.readAndValidate(from: badURL)) { error in
            guard case .invalidJSON = error as? BackupError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
        }
    }

    func testBackupErrorsHaveChineseDescriptions() {
        let errors: [BackupError] = [
            .invalidJSON("缺少字段 tasks"),
            .unsupportedSchema(9),
            .duplicateID("abc"),
            .emptyTaskTitle("abc"),
            .emptyGroupName,
            .reservedGroupName,
            .invalidCompletionState("abc"),
            .missingGroup(taskID: "task", groupID: "group"),
        ]
        for error in errors {
            XCTAssertFalse(error.errorDescription?.isEmpty ?? true)
        }
    }
}
