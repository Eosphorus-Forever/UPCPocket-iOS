import SwiftUI

private enum TimetableLayout: String {
    case automatic, grid, day
}

struct TimetableView: View {
    @Environment(\.appearance) private var appearance
    let model: TimetableModel
    let planner: LocalPlanner
    @Binding var focusedDay: String?

    @Environment(\.dynamicTypeSize) private var textSize
    @AppStorage("timetable.layout") private var layout: TimetableLayout = .automatic
    @State private var courseDetail: TimetableGridBlock?
    @State private var showBellSchedule = false
    @State private var showAgenda = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let today = CampusClock.day(context.date)
            GeometryReader { geometry in
                let width = max(0, min(1120, geometry.size.width - 40))
                let selectedDay = model.week.value.flatMap { day(in: $0, today: today) }
                PageScroll {
                    VStack(spacing: 14) {
                        controls
                        if let issue = model.notice { issuePanel(issue) }
                        content(width: width, today: today, selectedDay: selectedDay)
                    }
                }
            }
        }
        .navigationTitle("课表")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAgenda = true
                } label: {
                    Label("个人日程", systemImage: "checklist")
                }
            }
        }
        .sheet(isPresented: $showAgenda) {
            let today = CampusClock.day(.now)
            PlannerAgendaSheet(planner: planner, day: model.week.value.flatMap { day(in: $0, today: today) } ?? today)
        }
        .sheet(isPresented: $showBellSchedule) { bellSchedule }
        .sheet(item: $courseDetail) { block in
            if block.courses.count == 1, let course = block.courses.first {
                CourseDetailView(course: course, time: model.time(for: course))
            } else {
                CourseGroupView(courses: block.courses, time: model.time(for:))
            }
        }
        .onChange(of: model.selection) { _, _ in courseDetail = nil }
        .onChange(of: model.session) { _, session in
            if session == .clearing || session == .cleanupRequired { courseDetail = nil }
        }
    }

    private var controls: some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 12) {
                if let info = model.index.value, let selected = model.selection, let term = info.term(selected.term) {
                    Picker("学期", selection: termSelection(info: info, selected: selected)) {
                        ForEach(info.terms) { Text($0.label).tag($0.id) }
                    }
                    .pickerStyle(.menu)
                    .accessibilityLabel("学期")
                    .disabled(!model.allowsWeekActions)

                    HStack(spacing: 5) {
                        weekArrow("chevron.left", label: "上一周", number: selected.number - 1, term: term)
                        Picker("教学周", selection: weekSelection(selected)) {
                            ForEach(1...term.totalWeeks, id: \.self) { Text("第 \($0) 周").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .disabled(!model.allowsWeekActions)
                        weekArrow("chevron.right", label: "下一周", number: selected.number + 1, term: term)
                    }
                }
                Label(model.session.description,
                      systemImage: model.session == .signedIn ? "person.crop.circle.badge.checkmark" : "person.crop.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        syncButton
                        bellButton
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading) {
                        syncButton
                        bellButton
                    }
                }
            }
        }
    }

    private var syncLabel: String { model.session == .signedIn ? "同步所选周" : "登录并同步" }

    private var canSync: Bool {
        model.allowsWeekActions && (model.session != .signedIn || model.selection != nil)
    }

    private var syncButton: some View {
        Button {
            Task { await model.synchronize() }
        } label: {
            if model.isSyncing {
                ProgressView().accessibilityLabel("正在同步所选周")
            } else {
                Label(syncLabel, systemImage: model.session == .signedIn ? "arrow.clockwise" : "person.crop.circle")
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(!canSync)
    }

    private var bellButton: some View {
        Button {
            showBellSchedule = true
        } label: {
            Label("节次作息", systemImage: "clock")
        }
        .buttonStyle(.bordered)
    }

    private func termSelection(info: SchoolIndex, selected: WeekSelection) -> Binding<TermID> {
        Binding(get: { selected.term }, set: { id in
            guard id != selected.term, let term = info.term(id) else { return }
            let week = term.week(on: CampusClock.day(.now)) ?? 1
            Task { await model.select(WeekSelection(term: id, number: week)) }
        })
    }

    private func weekSelection(_ selected: WeekSelection) -> Binding<Int> {
        Binding(get: { selected.number }, set: { number in
            guard number != selected.number else { return }
            Task { await model.select(WeekSelection(term: selected.term, number: number)) }
        })
    }

    private func weekArrow(_ icon: String, label: String, number: Int, term: SchoolTerm) -> some View {
        Button {
            Task { await model.select(WeekSelection(term: term.id, number: number)) }
        } label: {
            Image(systemName: icon).frame(minWidth: 34, minHeight: 28)
        }
        .buttonStyle(.bordered)
        .disabled(!model.allowsWeekActions || !(1...term.totalWeeks).contains(number))
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func content(width: CGFloat, today: String, selectedDay: String?) -> some View {
        switch model.week {
        case .idle, .loading:
            BusyPanel(title: model.isSyncing ? "正在同步所选周" : "正在读取课表")
        case .failed(let issue):
            issuePanel(issue)
        case .ready(let week):
            let choice = layoutChoice(width: width)
            VStack(alignment: .leading, spacing: 12) {
                cacheCaption(week)
                Picker("课表视图", selection: choice) {
                    Label("周网格", systemImage: "square.grid.3x3").tag(TimetableLayout.grid)
                    Label("日列表", systemImage: "list.bullet").tag(TimetableLayout.day)
                }
                .pickerStyle(.segmented)
                if week.courses.isEmpty {
                    dayPicker(week.days, selectedDay: selectedDay)
                    StatePanel(title: "本周无课", detail: "本机已保存本周完整的七天。", icon: "calendar.badge.checkmark")
                } else if choice.wrappedValue == .grid {
                    TimetableGrid(week: week, availableWidth: width, today: today, selectedDay: selectedDay,
                                  time: model.time(for:), selectDay: { focusedDay = $0 }, showDetails: { courseDetail = $0 })
                } else {
                    dayPicker(week.days, selectedDay: selectedDay)
                    dayList(week, selectedDay: selectedDay)
                }
            }
        }
    }

    private func layoutChoice(width: CGFloat) -> Binding<TimetableLayout> {
        Binding(
            get: {
                if layout != .automatic { return layout }
                return WeekLayout.usesColumns(width: width, accessibilitySize: textSize.isAccessibilitySize) ? .grid : .day
            },
            set: { layout = $0 }
        )
    }

    private func day(in week: SchoolWeek, today: String) -> String? {
        if let focusedDay, week.days.contains(focusedDay) { return focusedDay }
        return week.days.contains(today) ? today : week.days.first
    }

    @ViewBuilder
    private func issuePanel(_ issue: PocketIssue) -> some View {
        if model.session == .cleanupRequired {
            StatePanel(title: issue.title, detail: issue.detail, icon: "exclamationmark.circle", actionLabel: "重试清除缓存") {
                Task { await model.signOut() }
            }
        } else if issue == .storage || issue == .superseded {
            StatePanel(title: issue.title, detail: issue.detail, icon: "exclamationmark.circle", actionLabel: "重读本机缓存") {
                Task { await model.reloadCache() }
            }
        } else if issue != .loginInProgress && canSync {
            StatePanel(title: issue.title, detail: issue.detail, icon: issue == .cacheMissing ? "tray" : "exclamationmark.circle",
                       actionLabel: issue == .cacheMissing || issue == .authRequired ? syncLabel : "重试") {
                Task { await model.synchronize() }
            }
        } else {
            StatePanel(title: issue.title, detail: issue.detail, icon: "info.circle")
        }
    }

    private func cacheCaption(_ week: SchoolWeek) -> some View {
        let day = CampusClock.shortDate(CampusClock.day(week.fetchedAt))
        return Label("本机缓存 · \(day) \(CampusClock.clockLabel(week.fetchedAt)) 同步", systemImage: "internaldrive")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dayPicker(_ days: [String], selectedDay: String?) -> some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(spacing: 5) {
                    ForEach(days, id: \.self) { day in
                        let selected = day == selectedDay
                        Button {
                            focusedDay = day
                        } label: {
                            TimetableDayLabel(day: day, selected: selected)
                                .padding(.horizontal, 4)
                                .frame(minWidth: 43, minHeight: 49)
                                .background(selected ? appearance.accent.color.opacity(0.17) : PocketStyle.card,
                                            in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .id(day)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: selectedDay, initial: true) { _, day in
                if let day { scroll.scrollTo(day) }
            }
        }
    }

    @ViewBuilder
    private func dayList(_ week: SchoolWeek, selectedDay: String?) -> some View {
        if let day = selectedDay {
            let courses = week.courses(on: day)
            if courses.isEmpty {
                StatePanel(title: "这一天无课", detail: "\(CampusClock.weekday(day)) \(CampusClock.shortDate(day))", icon: "calendar")
            }
            ForEach(courses) { course in
                Button {
                    courseDetail = TimetableGridBlock(firstPeriod: course.firstPeriod, lastPeriod: course.lastPeriod, courses: [course])
                } label: {
                    PocketCard { CourseRow(course: course, time: model.time(for: course)) }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var bellSchedule: some View {
        NavigationStack {
            PageScroll(maxWidth: 560) {
                PocketCard {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(WeekLayout.periods, id: \.self) { period in
                            if period > WeekLayout.periods.lowerBound { Divider() }
                            LabeledContent("第 \(period) 节", value: model.time(for: period)?.label ?? "时间待确认")
                        }
                    }
                }
            }
            .navigationTitle("节次作息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { showBellSchedule = false } }
            }
        }
    }
}

struct CourseDetailView: View {
    let course: CourseMeeting
    let time: BellTime?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PageScroll(maxWidth: 600) { CourseDetailCard(course: course, time: time) }
                .navigationTitle("课程详情")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct CourseGroupView: View {
    let courses: [CourseMeeting]
    let time: (CourseMeeting) -> BellTime?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PageScroll(maxWidth: 600) {
                VStack(spacing: 14) {
                    ForEach(courses) { CourseDetailCard(course: $0, time: time($0)) }
                }
            }
            .navigationTitle("同一时段课程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct CourseDetailCard: View {
    @Environment(\.appearance) private var appearance
    let course: CourseMeeting
    let time: BellTime?

    var body: some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    PocketIconBadge(icon: "book", tint: CoursePalette.color(for: course, palette: appearance.palette))
                    Text(course.name).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                }
                Divider()
                LabeledContent("日期", value: "\(course.day) \(CampusClock.weekday(course.day))")
                LabeledContent("节次", value: course.periods)
                LabeledContent("时间", value: time?.label ?? "时间待确认")
                LabeledContent("地点", value: course.location ?? "校方未提供")
                LabeledContent("教师", value: course.teacher ?? "校方未提供")
                if !course.weeks.isEmpty { LabeledContent("教学周", value: course.weeks) }
            }
        }
    }
}
