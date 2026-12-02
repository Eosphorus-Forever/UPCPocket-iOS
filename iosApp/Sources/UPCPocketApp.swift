import SwiftUI

@main
@MainActor
struct UPCPocketApp: App {
    @State private var timetable = TimetableModel(service: SchoolKitService())
    @State private var classrooms = ClassroomModel(service: SchoolKitService())

    var body: some Scene {
        WindowGroup {
            CampusRootView(timetable: timetable, classrooms: classrooms)
        }
    }
}

enum CampusDestination: String, CaseIterable, Identifiable {
    case home, timetable, classrooms, settings

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "首页"
        case .timetable: "课表"
        case .classrooms: "空闲教室"
        case .settings: "设置"
        }
    }

    var icon: String {
        switch self {
        case .home: "house"
        case .timetable: "calendar"
        case .classrooms: "door.left.hand.open"
        case .settings: "gearshape"
        }
    }
}

struct CampusRootView: View {
    let timetable: TimetableModel
    let classrooms: ClassroomModel

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @State private var destination: CampusDestination = .home

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                NavigationSplitView {
                    List(CampusDestination.allCases, selection: sidebarSelection) { item in
                        Label(item.title, systemImage: item.icon)
                            .tag(item)
                    }
                    .navigationTitle("UPCPocket")
                } detail: {
                    screen(destination)
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                TabView(selection: $destination) {
                    ForEach(CampusDestination.allCases) { item in
                        NavigationStack { screen(item) }
                            .tabItem { Label(item.title, systemImage: item.icon) }
                            .tag(item)
                    }
                }
            }
        }
        .tint(PocketStyle.accent)
        .task { await timetable.restore() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await timetable.loadToday(on: CampusClock.day(.now)) }
        }
        .sheet(item: loginSheet) { attempt in
            SchoolLoginView(attempt: attempt, timetable: timetable)
                .interactiveDismissDisabled()
        }
    }

    private var sidebarSelection: Binding<CampusDestination?> {
        Binding(get: { destination }, set: { if let item = $0 { destination = item } })
    }

    private var loginSheet: Binding<SchoolLogin?> {
        Binding(get: { timetable.login }, set: { attempt in
            if attempt == nil { Task { await timetable.cancelLogin() } }
        })
    }

    @ViewBuilder
    private func screen(_ item: CampusDestination) -> some View {
        switch item {
        case .home:
            HomeView(timetable: timetable, preferredCampus: classrooms.preferredCampus) { destination = $0 }
        case .timetable:
            TimetableView(model: timetable)
        case .classrooms:
            ClassroomView(model: classrooms)
        case .settings:
            SettingsView(timetable: timetable, classrooms: classrooms)
        }
    }
}
