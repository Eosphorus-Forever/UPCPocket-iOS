import SwiftUI

struct HomeView: View {
    let timetable: TimetableModel
    let preferredCampus: CampusChoice
    let navigate: (CampusDestination) -> Void

    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let day = CampusClock.day(context.date)
            GeometryReader { geometry in
                PageScroll {
                    VStack(alignment: .leading, spacing: 18) {
                        header(day: day)
                        if geometry.size.width >= 740 && !textSize.isAccessibilitySize {
                            HStack(alignment: .top, spacing: 18) {
                                overview(day: day, now: context.date)
                                    .frame(maxWidth: .infinity)
                                today(day: day)
                                    .frame(maxWidth: .infinity)
                            }
                        } else {
                            overview(day: day, now: context.date)
                            today(day: day)
                        }
                    }
                }
            }
            .task(id: day) { await timetable.loadToday(on: day) }
        }
        .navigationTitle("首页")
    }

    private func header(day: String) -> some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 7) {
                Text("\(CampusClock.shortDate(day))  \(CampusClock.weekday(day))")
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityAddTraits(.isHeader)
                Label(timetable.session.description, systemImage: timetable.session == .signedIn ? "person.crop.circle.badge.checkmark" : "person.crop.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func overview(day: String, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if timetable.todayDay == day, let week = timetable.today.value {
                nextCourse(in: week, now: now)
            }
            PocketCard {
                VStack(alignment: .leading, spacing: 2) {
                    shortcut(.timetable, detail: "查看周课表和离线缓存")
                    Divider()
                    shortcut(.classrooms, detail: "\(preferredCampus.name)校区")
                }
            }
        }
    }

    private func nextCourse(in week: SchoolWeek, now: Date) -> some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("下一节", systemImage: "clock")
                    .font(.headline)
                    .foregroundStyle(PocketStyle.accent)
                    .accessibilityAddTraits(.isHeader)
                if let next = week.nextCourse(at: now, time: { timetable.time(for: $0) }) {
                    CourseRow(course: next, time: timetable.time(for: next))
                } else {
                    let unknownTime = week.courses(on: CampusClock.day(now)).contains { timetable.time(for: $0) == nil }
                    Text(unknownTime ? "请在今日课程中查看时间待确认的安排。" : "今天没有下一节课")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func shortcut(_ destination: CampusDestination, detail: String) -> some View {
        Button {
            navigate(destination)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: destination.icon)
                    .font(.title3)
                    .foregroundStyle(PocketStyle.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(destination.title).font(.headline).foregroundStyle(.primary)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func today(day: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今日课程")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            switch timetable.today {
            case .ready(let week) where timetable.todayDay == day:
                let courses = week.courses(on: day)
                if courses.isEmpty {
                    StatePanel(title: "今日无课", detail: "本机缓存 · 第 \(week.selection.number) 周", icon: "calendar")
                } else {
                    PocketCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("本机缓存 · 第 \(week.selection.number) 周")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            ForEach(courses) { course in
                                Divider()
                                CourseRow(course: course, time: timetable.time(for: course))
                            }
                        }
                    }
                }
            case .failed(let issue):
                StatePanel(
                    title: issue == .cacheMissing ? "暂无今日课表" : issue.title,
                    detail: issue == .cacheMissing ? "同步今天所在教学周后，可在这里查看课程。" : issue.detail,
                    icon: "calendar",
                    actionLabel: timetable.session == .cleanupRequired ? "打开设置" : "打开课表",
                    action: { navigate(timetable.session == .cleanupRequired ? .settings : .timetable) }
                )
            case .idle, .loading, .ready:
                BusyPanel(title: timetable.session == .clearing ? "正在清除课表" : "正在读取今日课表")
            }
        }
    }
}
