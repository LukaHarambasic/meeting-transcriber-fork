// Process entry point. SwiftUI's App.main() is a protocol requirement, so a
// conforming type cannot intercept its own launch without recursing into
// itself; this separate @main enum makes the one pre-launch decision — divert
// into the LocalVQE selftest probe (scripts/localvqe-bundle-check.sh) or
// start the GUI — before any app state is constructed.
import SwiftUI

@main
enum AppLauncher {
    static func main() {
        if let mode = LocalVQESelftest.parse(arguments: CommandLine.arguments) {
            exit(LocalVQESelftest.run(mode))
        }
        MeetingTranscriberApp.main()
    }
}
