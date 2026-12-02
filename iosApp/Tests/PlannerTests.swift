import XCTest
@testable import UPCPocket

@MainActor
final class PlannerTests: XCTestCase {
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "PlannerTests.\(UUID())")! }

    func testEditingCompletionDeletionAndPersistence() {
        let store = defaults()
        let model = LocalPlanner(defaults: store)
        let date = ISO8601DateFormatter().date(from: "2025-08-31T16:30:00Z")!
        model.saveItem(title: "  开会  ", scheduledAt: date)
        model.saveItem(title: "未排期", scheduledAt: nil)
        model.saveItem(title: "  ", scheduledAt: nil)
        XCTAssertEqual(model.items(on: "2025-09-01").map(\.title), ["开会"])
        XCTAssertEqual(model.unscheduledItems.count, 1)
        let id = model.items(on: "2025-09-01")[0].id
        model.toggleItem(id)
        model.saveItem(id: id, title: "修改", scheduledAt: nil)
        let restored = LocalPlanner(defaults: store)
        XCTAssertTrue(restored.items(on: "2025-09-01").isEmpty)
        XCTAssertEqual(restored.unscheduledItems.first { $0.id == id }?.title, "修改")
        XCTAssertEqual(restored.unscheduledItems.first { $0.id == id }?.isCompleted, true)
        restored.deleteItem(id)
        XCTAssertEqual(LocalPlanner(defaults: store).unscheduledItems.count, 1)
    }

    func testCorruptStorageIsNotOverwritten() {
        let store = defaults()
        let bad = Data("invalid".utf8)
        store.set(bad, forKey: "localPlanner.v1")
        let model = LocalPlanner(defaults: store)
        XCTAssertNotNil(model.storageIssue)
        model.saveItem(title: "test", scheduledAt: nil)
        XCTAssertEqual(store.data(forKey: "localPlanner.v1"), bad)
    }

    func testPendingItemsRemainVisibleAfterScheduledDay() {
        let model = LocalPlanner(defaults: defaults())
        let earlier = CampusClock.date("2025-09-01")!
        let today = CampusClock.date("2025-09-02")!
        model.saveItem(title: "应保留", scheduledAt: earlier)
        model.saveItem(title: "已完成", scheduledAt: earlier)
        model.saveItem(title: "今天", scheduledAt: today)
        model.toggleItem(model.allItems[1].id)
        XCTAssertEqual(model.overdueItems(before: "2025-09-02").map(\.title), ["应保留"])
    }
}
