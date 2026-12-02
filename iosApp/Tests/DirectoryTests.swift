import XCTest
import UPCPocketKit
@testable import UPCPocket

final class DirectoryTests: XCTestCase {
    func testBundledDirectoryLoadsAndFilters() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "DirectoryData", withExtension: "json"))
        let raw = try String(contentsOf: url, encoding: .utf8)
        let directory = try XCTUnwrap(CampusDirectory.companion.parse(raw: raw))
        XCTAssertFalse(directory.search(campus: "tdw", keyword: "").isEmpty)
        XCTAssertFalse(directory.search(campus: "gzk", keyword: "").isEmpty)
        XCTAssertTrue(directory.search(campus: "tdw", keyword: "不可能匹配的关键词").isEmpty)
    }
}
