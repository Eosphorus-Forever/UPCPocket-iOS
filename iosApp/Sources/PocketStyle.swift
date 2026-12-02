import SwiftUI
import UIKit

enum PocketStyle {
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let accent = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.44, green: 0.83, blue: 0.79, alpha: 1)
        }
        return UIColor(red: 0.06, green: 0.40, blue: 0.38, alpha: 1)
    })
}

struct PageScroll<Content: View>: View {
    var maxWidth: CGFloat = 1120
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .frame(maxWidth: maxWidth)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
        }
        .background(PocketStyle.background)
    }
}

struct PocketCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(PocketStyle.card, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct StatePanel: View {
    let title: String
    let detail: String
    var icon = "info.circle"
    var actionLabel: String?
    var action: (() -> Void)?

    var body: some View {
        PocketCard {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: icon)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let actionLabel, let action {
                    Button(actionLabel, action: action)
                        .buttonStyle(.bordered)
                }
            }
        }
    }
}

struct BusyPanel: View {
    let title: String

    var body: some View {
        PocketCard {
            ProgressView {
                Text(title).font(.subheadline)
            }
        }
    }
}

struct CourseRow: View {
    let course: CourseMeeting
    let time: BellTime?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(course.name)
                .font(.headline)
                .foregroundStyle(.primary)
            Text([course.periods, time?.label ?? "时间待确认"].joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(PocketStyle.accent)
            if let location = course.location {
                Label(location, systemImage: "mappin")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
