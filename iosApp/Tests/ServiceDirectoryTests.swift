import XCTest
@testable import UPCPocket

@MainActor
final class ServiceDirectoryTests: XCTestCase {
    func testSearchAndCategories() {
        let suite = "ServiceDirectoryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = ServiceDirectory(defaults: defaults)
        XCTAssertEqual(directory.filtered(category: .all, query: "  智慧树  ").map(\.id), ["zhidao", "weizhen"])
        XCTAssertTrue(directory.filtered(category: .life, query: "教室").isEmpty)
        XCTAssertFalse(directory.filtered(category: .official, query: "").contains { $0.id == "classrooms" })
        XCTAssertTrue(directory.filtered(category: .all, query: "不存在的服务").isEmpty)
    }

    func testPinPersistenceAndExplicitEmpty() {
        let suite = "ServiceDirectoryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = ServiceDirectory(defaults: defaults)
        for item in directory.pinned { directory.togglePin(item) }
        XCTAssertTrue(ServiceDirectory(defaults: defaults).pinned.isEmpty)
        let item = directory.services.first { $0.id == "academic" }!
        directory.togglePin(item)
        XCTAssertEqual(ServiceDirectory(defaults: defaults).pinned.map(\.id), ["academic"])
        directory.togglePin(item)
        XCTAssertTrue(ServiceDirectory(defaults: defaults).pinned.isEmpty)
    }
    func testDirectoryAndOfficialPowerRoutes() {
        let suite = "ServiceDirectoryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = ServiceDirectory(defaults: defaults)
        XCTAssertEqual(directory.pinned.map(\.id), ["classrooms", "directory", "calendar", "library"])
        guard let contact = directory.services.first(where: { $0.id == "directory" }),
              case .directory = contact.route else { return XCTFail("通讯录应使用原生路由") }
        for (id, expected) in [
            ("power", "http://dfcz.upc.edu.cn/ShiYou/Default.aspx"),
            ("gzkpower", "https://gzkdf.upc.edu.cn/acmswx/index.aspx"),
            ("campuscard", "https://mb-xyk.upc.edu.cn/berserker-auth/cas/redirect/wislearn?targetUrl=https%3A%2F%2Fmb-xyk.upc.edu.cn%2Fplat%2F%3Fname%3DloginTransit")
        ] {
            guard let service = directory.services.first(where: { $0.id == id }),
                  case .web(let url) = service.route else { XCTFail("缺少网页入口 \(id)"); continue }
            XCTAssertEqual(url.absoluteString, expected)
        }
    }

}
