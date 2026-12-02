import SwiftUI

struct TimetableView: View {
    let model: TimetableModel
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var focusedDay: String?
    @State private var courseDetail: CourseMeeting?
    @State private var showBellSchedule = false

    var body: some View {
        GeometryReader { geometry in
            PageScroll {
                VStack(spacing: 14) {
                    controls
                    if let issue = model.notice { issuePanel(issue) }
                    content(useColumns: WeekLayout.usesColumns(
                        width: geometry.size.width - 40, accessibilitySize: textSize.isAccessibilitySize
                    ))
                }
            }
        }
        .navigationTitle("课表")
        .sheet(isPresented: $showBellSchedule) { bellSchedule }
        .sheet(item: $courseDetail) { course in
            CourseDetailView(course: course, time: model.time(for: course))
        }
    }

    private var controls: some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 13) {
                if let info = model.index.value, let selected = model.selection, let term = info.term(selected.term) {
                    Picker("学期", selection: termSelection(info: info, selected: selected)) {
                        ForEach(info.terms) { Text($0.label).tag($0.id) }
                    }
                    .pickerStyle(.menu)
                    .accessibilityLabel("学期")
                    .disabled(!model.allowsWeekActions)

                    HStack {
                        weekArrow("chevron.left", label: "上一周", number: selected.number - 1, term: term)
                        Picker("周次", selection: weekSelection(selected)) {
                            ForEach(1...term.totalWeeks, id: \.self) { Text("第 \($0) 周").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .accessibilityLabel("教学周")
                        .disabled(!model.allowsWeekActions)
                        weekArrow("chevron.right", label: "下一周", number: selected.number + 1, term: term)
                    }
                }
                Text(model.session.description)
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

    private var syncButton: some View {
        Button {
            Task { await model.synchronize() }
        } label: {
            if model.isSyncing {
                ProgressView().tint(.white)
                    .accessibilityLabel("正在同步所选周")
            } else {
                Label(model.session == .signedIn ? "同步所选周" : "登录并同步",
                      systemImage: model.session == .signedIn ? "arrow.clockwise" : "person.crop.circle")
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(!model.allowsWeekActions || (model.session == .signedIn && model.selection == nil))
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
            Image(systemName: icon)
                .frame(minWidth: 32, minHeight: 28)
        }
        .buttonStyle(.bordered)
        .disabled(!model.allowsWeekActions || !(1...term.totalWeeks).contains(number))
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func content(useColumns: Bool) -> some View {
        switch model.week {
        case .idle, .loading:
            BusyPanel(title: model.isSyncing ? "正在同步所选周" : "正在读取课表")
        case .failed(let issue):
            issuePanel(issue)
        case .ready(let week):
            VStack(alignment: .leading, spacing: 12) {
                cacheCaption(week)
                if week.courses.isEmpty {
                    StatePanel(title: "本周无课", detail: "已同步本周完整的七天。", icon: "calendar.badge.checkmark")
                }
                if useColumns {
                    weekColumns(week)
                } else {
                    focusedDayList(week)
                }
            }
        }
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
        } else {
            StatePanel(title: issue.title, detail: issue.detail, icon: issue == .cacheMissing ? "tray" : "info.circle")
        }
    }

    private func cacheCaption(_ week: SchoolWeek) -> some View {
        let day = CampusClock.shortDate(CampusClock.day(week.fetchedAt))
        return Label("本机缓存 · \(day) \(CampusClock.clockLabel(week.fetchedAt)) 同步", systemImage: "internaldrive")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func weekColumns(_ week: SchoolWeek) -> some View {
        let today = CampusClock.day(.now)
        return HStack(alignment: .top, spacing: 8) {
            ForEach(week.days, id: \.self) { day in
                VStack(alignment: .leading, spacing: 8) {
                    dayLabel(day, highlighted: today == day)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(PocketStyle.card, in: RoundedRectangle(cornerRadius: 12))
                    let courses = week.courses(on: day)
                    if courses.isEmpty {
                        Text("无课")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    ForEach(courses) { course in
                        courseButton(course, compact: true)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func focusedDayList(_ week: SchoolWeek) -> some View {
        let today = CampusClock.day(.now)
        let day = focusedDay.flatMap { week.days.contains($0) ? $0 : nil }
            ?? (week.days.contains(today) ? today : week.days.first)
        return VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 5) {
                    ForEach(week.days, id: \.self) { date in
                        Button {
                            focusedDay = date
                        } label: {
                            dayLabel(date, highlighted: date == day)
                                .frame(minWidth: 40, minHeight: 50)
                                .padding(.horizontal, 2)
                                .background(date == day ? PocketStyle.accent.opacity(0.13) : PocketStyle.card,
                                            in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(date == day ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            if let day {
                let courses = week.courses(on: day)
                if courses.isEmpty && !week.courses.isEmpty {
                    StatePanel(title: "这一天无课", detail: "\(CampusClock.weekday(day)) \(CampusClock.shortDate(day))",
                               icon: "calendar")
                }
                ForEach(courses) { course in
                    courseButton(course, compact: false)
                }
            }
        }
    }

    private func dayLabel(_ day: String, highlighted: Bool) -> some View {
        VStack(spacing: 4) {
            Text(CampusClock.weekday(day)).font(.subheadline.weight(.semibold))
            Text(CampusClock.shortDate(day)).font(.caption.monospacedDigit())
        }
        .foregroundStyle(highlighted ? PocketStyle.accent : Color.primary)
        .accessibilityElement(children: .combine)
    }

    private func courseButton(_ course: CourseMeeting, compact: Bool) -> some View {
        Button {
            courseDetail = course
        } label: {
            Group {
                if compact {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(course.periods).font(.caption.weight(.semibold)).foregroundStyle(PocketStyle.accent)
                        Text(course.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(4)
                        if let location = course.location {
                            Text(location).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                } else {
                    CourseRow(course: course, time: model.time(for: course))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(compact ? 9 : 14)
            .background(PocketStyle.card, in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var bellSchedule: some View {
        NavigationStack {
            List(1...14, id: \.self) { period in
                LabeledContent("第 \(period) 节", value: model.time(for: period)?.label ?? "时间待确认")
            }
            .navigationTitle("节次作息")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { showBellSchedule = false } }
            }
        }
    }
}

private struct CourseDetailView: View {
    let course: CourseMeeting
    let time: BellTime?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(course.name)
                        .font(.title2.weight(.semibold))
                    LabeledContent("日期", value: "\(course.day) \(CampusClock.weekday(course.day))")
                    LabeledContent("节次", value: course.periods)
                    LabeledContent("时间", value: time?.label ?? "时间待确认")
                    if let location = course.location { LabeledContent("地点", value: location) }
                    if let teacher = course.teacher { LabeledContent("教师", value: teacher) }
                    if !course.weeks.isEmpty { LabeledContent("教学周", value: course.weeks) }
                }
            }
            .navigationTitle("课程详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
    }
}
