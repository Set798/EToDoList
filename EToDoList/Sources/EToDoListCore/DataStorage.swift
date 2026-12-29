import Foundation

/// 负责 data.json 的读取与“临时文件 + 原子替换”写入。
public struct DataStorage: Sendable {
    public let baseDirectory: URL

    public init(baseDirectory: URL? = nil) {
        self.baseDirectory = baseDirectory ?? Self.defaultBaseDirectory()
    }

    /// 默认位置：~/Library/Application Support/EToDoList
    public static func defaultBaseDirectory() -> URL {
        let fileManager = FileManager.default
        let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return applicationSupport.appendingPathComponent("EToDoList", isDirectory: true)
    }

    public var dataFileURL: URL {
        baseDirectory.appendingPathComponent("data.json", isDirectory: false)
    }

    public var backupsDirectoryURL: URL {
        baseDirectory.appendingPathComponent("backups", isDirectory: true)
    }

    /// 文件不存在时返回 nil；存在但无法解析时抛出错误。
    public func loadIfExists() throws -> AppData? {
        guard FileManager.default.fileExists(atPath: dataFileURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: dataFileURL)
        return try JSONCoding.decode(AppData.self, from: data)
    }

    public func save(_ data: AppData) throws {
        let bytes = try JSONCoding.encode(data, pretty: true)
        try atomicWrite(bytes, to: dataFileURL)
    }

    /// 先写同目录临时文件，再原子替换目标文件；失败时清理临时文件。
    public func atomicWrite(_ bytes: Data, to destination: URL) throws {
        let fileManager = FileManager.default
        let directory = destination.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let temporaryURL = directory.appendingPathComponent(".\(destination.lastPathComponent).tmp-\(UUID().uuidString)")
        do {
            try bytes.write(to: temporaryURL, options: [])
            if fileManager.fileExists(atPath: destination.path) {
                _ = try fileManager.replaceItemAt(destination, withItemAt: temporaryURL)
            } else {
                try fileManager.moveItem(at: temporaryURL, to: destination)
            }
        } catch {
            try? fileManager.removeItem(at: temporaryURL)
            throw error
        }
    }

    /// 启动时遇到损坏的数据文件，先把原始字节备份到 backups/corrupt-<时间>.json。
    public func backupCorruptDataFile(at date: Date = Date()) -> URL? {
        guard let bytes = try? Data(contentsOf: dataFileURL) else {
            return nil
        }
        let backupURL = backupsDirectoryURL.appendingPathComponent("corrupt-\(BackupService.fileTimestamp(for: date)).json")
        do {
            try atomicWrite(bytes, to: backupURL)
            return backupURL
        } catch {
            return nil
        }
    }
}
