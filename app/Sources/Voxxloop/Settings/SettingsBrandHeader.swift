import AppKit
import SwiftUI

/// The top of the settings sidebar: the app icon, the name, the version, and whether the
/// speech model is ready.
struct SettingsBrandHeader: View {
    let status: TranscriberStatus
    let modelName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "voxxloop")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Text("Version \(Self.version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 7, height: 7)
                        .shadow(color: dotColor.opacity(0.8), radius: 3)
                    Text(status.localizedDescription)
                        .lineLimit(2)
                }
                Text(verbatim: modelName)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 13)
            }
            .font(.caption)
        }
    }

    private var dotColor: Color {
        switch status {
        case .ready: .green
        case .failed: .red
        case .notPrepared, .loading, .downloading: .orange
        }
    }

    private static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
