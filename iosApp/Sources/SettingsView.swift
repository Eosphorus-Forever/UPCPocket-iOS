import SwiftUI

struct SettingsView: View {
    let timetable: TimetableModel
    let classrooms: ClassroomModel
    @State private var confirmSignOut = false

    var body: some View {
        Form {
            Section {
                LabeledContent("状态", value: timetable.session.description)
                if timetable.session == .signedOut {
                    Button("校园登录") { Task { await timetable.beginLogin() } }
                        .disabled(!timetable.allowsWeekActions)
                }
                if timetable.session == .cleanupRequired {
                    Button("重试清除缓存", role: .destructive) { Task { await timetable.signOut() } }
                } else {
                    Button("退出登录并清除课表缓存", role: .destructive) { confirmSignOut = true }
                        .disabled(timetable.session.isChanging)
                }
                if let issue = timetable.notice {
                    Text("\(issue.title)。\(issue.detail)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("课表会话")
            } footer: {
                Text("已同步的教学周保存在本机。退出登录后会清除这些课程。")
            }
            Section("偏好") {
                Picker("常用校区", selection: Binding(
                    get: { classrooms.preferredCampus }, set: classrooms.setPreferredCampus
                )) {
                    ForEach(CampusChoice.allCases) { Text($0.name).tag($0) }
                }
            }
            Section("关于") {
                LabeledContent("版本", value: version)
                Text("面向中国石油大学（华东）的非官方校园工具。校园账号登录由学校统一认证页面处理。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Link("项目主页", destination: URL(string: "https://github.com/UPC-Open-Dev/UPCPocket-iOS")!)
            }
        }
        .navigationTitle("设置")
        .confirmationDialog("退出登录并清除课表缓存？", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("退出并清除", role: .destructive) {
                Task { await timetable.signOut() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("再次查看课表时，需要登录并重新同步所需教学周。")
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "原型"
    }
}
