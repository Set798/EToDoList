import XCTest
@testable import EToDoListCore

final class JSONCodingTests: XCTestCase {
    func testISO8601StringUsesLocalOffset() {
        let date = isoDate("2026-12-29T10:00:00+08:00")
        let string = ISO8601DateCoding.string(from: date, timeZone: TimeZone(identifier: "Asia/Shanghai")!)
        XCTAssertEqual(string, "2026-12-29T10:00:00+08:00")
    }

    func testISO8601ParserSupportsOffsetsZAndFractionalSeconds() {
        XCTAssertEqual(isoDate("2026-12-29T10:00:00+08:00"), isoDate("2026-12-29T02:00:00Z"))
        XCTAssertEqual(isoDate("2026-12-29T10:00:00.250+08:00"), isoDate("2026-12-29T02:00:00.250Z"))
        XCTAssertNil(ISO8601DateCoding.date(from: "2026-12-29 10:00:00"))
        XCTAssertNil(ISO8601DateCoding.date(from: "not-a-date"))
    }

    func testDecodeSampleJSONWithAllFields() throws {
        let groupID = UUID()
        let taskID = UUID()
        let json = """
        {
          "schemaVersion": 1,
          "exportedAt": "2026-12-29T10:00:00+08:00",
          "groups": [
            {
              "id": "\(groupID.uuidString)",
              "name": "工作",
              "color": "#FF3B30",
              "order": 0,
              "createdAt": "2026-12-29T10:00:00+08:00"
            }
          ],
          "tasks": [
            {
              "id": "\(taskID.uuidString)",
              "title": "写周报",
              "notes": "备注",
              "groupId": "\(groupID.uuidString)",
              "dueAt": "2026-12-30T18:00:00+08:00",
              "isCompleted": false,
              "createdAt": "2026-12-29T10:00:00+08:00",
              "updatedAt": "2026-12-29T10:00:00+08:00",
              "completedAt": null
            }
          ]
        }
        """

        let decoded = try JSONCoding.decode(AppData.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertEqual(decoded.exportedAt, isoDate("2026-12-29T10:00:00+08:00"))
        XCTAssertEqual(decoded.groups.count, 1)
        XCTAssertEqual(decoded.groups[0].id, groupID)
        XCTAssertEqual(decoded.groups[0].name, "工作")
        XCTAssertEqual(decoded.groups[0].color, "#FF3B30")
        XCTAssertEqual(decoded.tasks.count, 1)
        XCTAssertEqual(decoded.tasks[0].id, taskID)
        XCTAssertEqual(decoded.tasks[0].title, "写周报")
        XCTAssertEqual(decoded.tasks[0].groupId, groupID)
        XCTAssertEqual(decoded.tasks[0].dueAt, isoDate("2026-12-30T18:00:00+08:00"))
        XCTAssertFalse(decoded.tasks[0].isCompleted)
        XCTAssertNil(decoded.tasks[0].completedAt)
    }

    func testEncodeDecodeRoundTrip() throws {
        let group = TodoGroup(
            name: "生活",
            color: "#34C759",
            order: 2,
            createdAt: isoDate("2026-12-29T10:00:00+08:00")
        )
        let completedTask = TodoTask(
            title: "买咖啡豆",
            notes: "浅烘",
            groupId: group.id,
            dueAt: isoDate("2026-12-28T15:45:00+08:00"),
            isCompleted: true,
            createdAt: isoDate("2026-12-27T09:00:00+08:00"),
            updatedAt: isoDate("2026-12-29T16:45:00+08:00"),
            completedAt: isoDate("2026-12-29T16:45:00+08:00")
        )
        let openTask = TodoTask(
            title: "整理书桌",
            createdAt: isoDate("2026-12-29T11:00:00+08:00"),
            updatedAt: isoDate("2026-12-29T11:00:00+08:00")
        )
        let original = AppData(
            exportedAt: isoDate("2026-12-29T17:00:00+08:00"),
            groups: [group],
            tasks: [completedTask, openTask]
        )

        let encoded = try JSONCoding.encode(original, pretty: true)
        let json = try XCTUnwrap(String(data: encoded, encoding: .utf8))
        XCTAssertTrue(json.contains("\n"))
        XCTAssertTrue(json.contains("\"schemaVersion\" : 1"))
        XCTAssertTrue(json.contains("\"exportedAt\""))
        XCTAssertTrue(json.contains("\"groups\""))
        XCTAssertTrue(json.contains("\"tasks\""))
        XCTAssertTrue(json.contains("买咖啡豆"))
        XCTAssertFalse(json.contains("\\u"))

        let decoded = try JSONCoding.decode(AppData.self, from: encoded)
        XCTAssertEqual(decoded, original)
    }

    func testDateOnlyDefaultsToEndOfDayLocalTime() {
        let calendar = shanghaiCalendar()
        let end = DateFormats.endOfDay(for: isoDate("2026-12-29T10:00:00+08:00"), calendar: calendar)
        XCTAssertEqual(end, isoDate("2026-12-29T23:59:59+08:00"))
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: end)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 29)
        XCTAssertEqual(components.hour, 23)
        XCTAssertEqual(components.minute, 59)
        XCTAssertEqual(components.second, 59)
    }

    func testMissingRequiredFieldThrows() {
        let json = """
        { "schemaVersion": 1, "exportedAt": "2026-12-29T10:00:00+08:00", "groups": [] }
        """
        XCTAssertThrowsError(try JSONCoding.decode(AppData.self, from: Data(json.utf8)))
    }
}
