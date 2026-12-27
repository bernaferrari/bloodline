// A headless frame never constructs the native application menu. Exercise
// that startup path in a new hidden process without any UI automation grants.
import AppKit

let workspace = NSWorkspace.shared
let existing = Set(workspace.runningApplications.map(\.processIdentifier))
let options = NSWorkspace.OpenConfiguration()
options.createsNewApplicationInstance = true
options.activates = false
options.hides = true
options.arguments = ["--read-only", CommandLine.arguments[2]]
let url = URL(fileURLWithPath: CommandLine.arguments[1])
workspace.openApplication(at: url, configuration: options) { app, error in
    guard let app, !existing.contains(app.processIdentifier),
          app.bundleIdentifier == "com.gitlizard.blood.preview" else {
        print("Failed to launch an isolated preview", error?.localizedDescription ?? "")
        exit(1)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
        // A hidden instance may never become active. Check the actual
        // child process, independent of the workspace launch notifications.
        guard !app.isTerminated && kill(app.processIdentifier, 0) == 0 else {
            print("Native window exited during startup")
            exit(1)
        }
        _ = app.terminate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if !app.isTerminated { _ = app.forceTerminate() }
            print("Launch Services interactive process survived startup")
            exit(0)
        }
    }
}
RunLoop.main.run()
