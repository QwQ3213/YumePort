import SwiftUI

struct CheckForUpdatesButton: View {
    @State private var task: Task<Void, Never>?
    @State private var result: AppUpdateChecker.Result?
    @State private var failure: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Button(action: check) {
                    Label("Check for Updates", systemImage: "arrow.clockwise")
                }
                .nativeAction()
                .disabled(task != nil)
                .accessibilityIdentifier("check-for-updates")
                if task != nil {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Checking for Updates")
                }
            }
            outcome
                .font(.callout)
        }
        .onDisappear { task?.cancel() }
    }

    @ViewBuilder
    private var outcome: some View {
        if let failure {
            Text(failure).foregroundStyle(.secondary)
        } else if let result {
            switch result {
            case .current:
                Text("YumePort is up to date.").foregroundStyle(.secondary)
            case .noPublishedRelease:
                Text("No published YumePort release was found.").foregroundStyle(.secondary)
            case .available(let version, let url):
                HStack {
                    Text("Update Available")
                    Text(verbatim: version).monospacedDigit()
                    Link("View Release on GitHub", destination: url)
                }
            }
        }
    }

    private func check() {
        guard task == nil else { return }
        result = nil
        failure = nil
        guard let installedVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            failure = "Could not check for updates."
            return
        }
        task = Task {
            defer { task = nil }
            do {
                let outcome = try await AppUpdateChecker().check(installedVersion: installedVersion)
                try Task.checkCancellation()
                result = outcome
            } catch AppUpdateChecker.Failure.rateLimited {
                if !Task.isCancelled {
                    failure = "GitHub’s request limit was reached. Try again later."
                }
            } catch {
                if !Task.isCancelled {
                    failure = "Could not check for updates."
                }
            }
        }
    }
}
