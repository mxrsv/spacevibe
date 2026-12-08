import Foundation

// Entry point. The screenshot mode has to run before SwiftUI creates a window, so `WinchApp` is not `@main`.
switch LaunchMode.current() {
case .shots(let directory):
    MainActor.assumeIsolated { ShotRenderer.run(into: directory) }
case .normal, .gallery:
    WinchApp.main()
}
