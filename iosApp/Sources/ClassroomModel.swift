import Foundation
import Observation

@MainActor
@Observable
final class ClassroomModel {
    private(set) var preferredCampus: CampusChoice
    private(set) var filters: ClassroomFilters
    private(set) var buildings = [ClassroomFilters.allBuildings]
    private(set) var availability: LoadPhase<ClassroomAvailability> = .idle

    @ObservationIgnored private let service: any ClassroomService
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var queryID = UUID()

    private static let campusKey = "preferredCampus"

    init(service: any ClassroomService, defaults: UserDefaults = .standard, now: Date = .now) {
        let preferred = defaults.string(forKey: Self.campusKey).flatMap(CampusChoice.init(rawValue:)) ?? .tangdaowan
        self.service = service
        self.defaults = defaults
        self.preferredCampus = preferred
        self.filters = ClassroomFilters(campus: preferred, day: CampusClock.day(now))
    }

    func setPreferredCampus(_ campus: CampusChoice) {
        preferredCampus = campus
        defaults.set(campus.rawValue, forKey: Self.campusKey)
        selectCampus(campus)
    }

    func selectCampus(_ campus: CampusChoice) {
        guard campus != filters.campus else { return }
        filters.campus = campus
        filters.building = ClassroomFilters.allBuildings
        buildings = [ClassroomFilters.allBuildings]
        resetResult()
    }

    func selectDate(_ date: Date) {
        let day = CampusClock.day(date)
        guard day != filters.day else { return }
        filters.day = day
        resetResult()
    }

    func selectBuilding(_ building: String) {
        guard building != filters.building, buildings.contains(building) else { return }
        filters.building = building
        resetResult()
    }

    func togglePeriod(_ period: Int) {
        guard (1...13).contains(period) else { return }
        if filters.periods.remove(period) == nil { filters.periods.insert(period) }
        resetResult()
    }

    func query() async {
        guard !filters.periods.isEmpty, !availability.isLoading else { return }
        let request = filters
        let id = UUID()
        queryID = id
        availability = .loading
        let result = await service.query(request)
        guard id == queryID else { return }
        if case .success(let result) = result {
            buildings = result.buildings
            if !buildings.contains(request.building) { buildings.append(request.building) }
        }
        availability = LoadPhase(result)
    }

    private func resetResult() {
        queryID = UUID()
        availability = .idle
    }
}
