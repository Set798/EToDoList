import XCTest
@testable import EToDoListCore

final class DataStorageTests: XCTestCase {
    private var temporaryDirectory: URL!
    private var storage: DataStorage!

    override func setUp() {
        super.setUp()
        temporaryDirectory = makeTemporaryDirectory()
        storage = DataStorage(baseDirectory: temporaryDirectory)
    }

    override func tearDown() {
        removeTemporaryDirectory(temporaryDirectory)
        super.tearDown()
    }

    private func sampleData() -> AppData {
        AppData(
            exportedAt: isoDate("2026-12-29T10:00:00+08:00"),
            groups: [TodoGroup(name: "工作", color: "#FF3B30", order: 0, createdAt: isoDate("2026-12-29T10:00:00+08:00"))],
            tasks: [makeTask(title: "写周报", dueAt: isoDate("2026-12-30T18:00:00+08:00"))]
        )
    }

    func testDefaultPaths() {
        let defaultStorage = DataStorage()
        XCTAssertTrue(defaultStorage.dataFileURL.path.hasSuffix("Application Support/EToDoList/data.json"))
        XCTAssertTrue(defaultStorage.backupsDirectoryURL.path.hasSuffix("Application Support/EToDoList/backups"))
        XCTAssertEqual(storage.dataFileURL, temporaryDirectory.appendingPathComponent("data.json"))
        XCTAssertEqual(storage.backupsDirectoryURL, temporaryDirectory.appendingPathComponent("backups", isDirectory: true))
    }

    func testLoadIfExistsReturnsNilWhenMissing() throws {
        XCTAssertNil(try storage.loadIfExists())
    }

    func testSaveCreatesDirectoriesAndLoadsBack() throws {
        let nested = temporaryDirectory.appendingPathComponent("nested/deeper", isDirectory: true)
        let nestedStorage = DataStorage(baseDirectory: nested)
        let data = sampleData()

        try nestedStorage.save(data)

        XCTAssertTrue(FileManager.default.fileExists(atPath: nestedStorage.dataFileURL.path))
        XCTAssertEqual(try nestedStorage.loadIfExists(), data)

        let string = try XCTUnwrap(String(data: Data(contentsOf: nestedStorage.dataFileURL), encoding: .utf8))
        XCTAssertTrue(string.contains("\n"))
        XCTAssertTrue(string.contains("写周报"))
        XCTAssertTrue(string.contains("\"schemaVersion\" : 1"))
    }

    func testSaveOverwritesAtomicallyWithoutLeavingTemporaryFiles() throws {
        try storage.save(sampleData())

        var second = sampleData()
        second.tasks.append(makeTask(title: "第二项"))
        second.exportedAt = isoDate("2026-12-29T11:00:00+08:00")
        try storage.save(second)

        XCTAssertEqual(try storage.loadIfExists(), second)

        let files = try FileManager.default.contentsOfDirectory(atPath: temporaryDirectory.path)
        XCTAssertEqual(files, ["data.json"])
    }

    func testAtomicWriteCreatesIntermediateDirectories() throws {
        let destination = temporaryDirectory.appendingPathComponent("exports/2026/out.json")
        let bytes = Data("hello".utf8)
        try storage.atomicWrite(bytes, to: destination)
        XCTAssertEqual(try Data(contentsOf: destination), bytes)
        XCTAssertFalse(FileManager.default.fileExists(atPath: storage.dataFileURL.path), "data.json 不应被创建")
    }

    func testBackupCorruptDataFileKeepsRawBytes() throws {
        let corruptBytes = Data("{ this is not valid json".utf8)
        try corruptBytes.write(to: storage.dataFileURL)
        let date = isoDate("2026-12-29T12:34:56+08:00")

        let backupURL = try XCTUnwrap(storage.backupCorruptDataFile(at: date))

        let expectedName = "corrupt-\(BackupService.fileTimestamp(for: date)).json"
        XCTAssertEqual(backupURL.lastPathComponent, expectedName)
        XCTAssertEqual(backupURL.deletingLastPathComponent().lastPathComponent, "backups")
        XCTAssertEqual(try Data(contentsOf: backupURL), corruptBytes)
        XCTAssertEqual(try Data(contentsOf: storage.dataFileURL), corruptBytes)
    }

    func testLoadIfExistsThrowsForCorruptFile() throws {
        try Data("not json".utf8).write(to: storage.dataFileURL)
        XCTAssertThrowsError(try storage.loadIfExists())
    }
}
