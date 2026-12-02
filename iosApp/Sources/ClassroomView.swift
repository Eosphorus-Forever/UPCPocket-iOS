import SwiftUI

struct ClassroomView: View {
    let model: ClassroomModel

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 16) {
                filters
                results
            }
        }
        .navigationTitle("空闲教室")
        .environment(\.calendar, CampusClock.calendar)
        .environment(\.timeZone, CampusClock.timeZone)
    }

    private var filters: some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 14) {
                Picker("校区", selection: Binding(get: { model.filters.campus }, set: model.selectCampus)) {
                    ForEach(CampusChoice.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("校区")

                DatePicker("查询日期", selection: dateSelection, displayedComponents: .date)
                Picker("教学楼", selection: Binding(get: { model.filters.building }, set: model.selectBuilding)) {
                    ForEach(model.buildings, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                if model.buildings.count == 1 {
                    Text("首次查询后可选择学校返回的教学楼。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Divider()
                Text("查询节次")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 8)], spacing: 8) {
                    ForEach(1...13, id: \.self) { period in
                        periodButton(period)
                    }
                }
                if model.filters.periods.isEmpty {
                    Text("至少选择一节课。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await model.query() }
                } label: {
                    Label("查询空闲教室", systemImage: "magnifyingglass")
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.filters.periods.isEmpty || model.availability.isLoading)
            }
        }
    }

    private var dateSelection: Binding<Date> {
        Binding(get: { CampusClock.date(model.filters.day) ?? .now }, set: model.selectDate)
    }

    private func periodButton(_ period: Int) -> some View {
        let selected = model.filters.periods.contains(period)
        return Button {
            model.togglePeriod(period)
        } label: {
            Text("\(period)")
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? PocketStyle.accent : Color.primary)
                .background(selected ? PocketStyle.accent.opacity(0.17) : PocketStyle.background,
                            in: RoundedRectangle(cornerRadius: 9))
                .overlay {
                    if selected { RoundedRectangle(cornerRadius: 9).strokeBorder(PocketStyle.accent, lineWidth: 1) }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("第 \(period) 节")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var results: some View {
        switch model.availability {
        case .idle:
            StatePanel(title: "等待查询", detail: "查询结果包含所选节次都空闲的教室。", icon: "door.left.hand.open")
        case .loading:
            BusyPanel(title: "正在查询空闲教室")
        case .failed(let issue):
            StatePanel(title: issue.title, detail: issue.detail, icon: "exclamationmark.circle", actionLabel: "重试查询") {
                Task { await model.query() }
            }
        case .ready(let result):
            if result.rooms.isEmpty {
                StatePanel(title: "没有符合条件的空闲教室",
                           detail: "试试调整节次、教学楼或查询日期。", icon: "door.left.hand.closed")
            } else {
                roomGroups(result.rooms)
            }
        }
    }

    private func roomGroups(_ rooms: [AvailableClassroom]) -> some View {
        let grouped = Dictionary(grouping: rooms, by: \.building)
        return VStack(alignment: .leading, spacing: 10) {
            Text("\(rooms.count) 间空闲教室")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 14, alignment: .top)], spacing: 14) {
                ForEach(grouped.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }), id: \.self) { building in
                    PocketCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(building)
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            ForEach((grouped[building] ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { room in
                                Divider()
                                HStack(alignment: .firstTextBaseline) {
                                    Text(room.name)
                                    Spacer()
                                    if let capacity = room.capacity {
                                        Text("\(capacity) 座")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
        }
    }
}
