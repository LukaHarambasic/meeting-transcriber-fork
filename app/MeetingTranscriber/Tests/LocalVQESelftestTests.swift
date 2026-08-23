// Pure-logic tests for the LocalVQE selftest argument parsing — the decision
// AppLauncher uses to divert a launch into the bundle probe instead of the
// GUI. The probe itself runs only via scripts/localvqe-bundle-check.sh.
#if !APPSTORE
    @testable import MeetingTranscriber
    import XCTest

    final class LocalVQESelftestTests: XCTestCase {
        func testAbsentFlagMeansNormalLaunch() {
            XCTAssertNil(LocalVQESelftest.parse(arguments: ["/path/to/app"]))
            XCTAssertNil(LocalVQESelftest.parse(arguments: ["/path/to/app", "--auto-watch"]))
        }

        func testBareFlagRunsLinkOnlyProbe() {
            let mode = LocalVQESelftest.parse(arguments: ["/path/to/app", "--localvqe-selftest"])
            XCTAssertEqual(mode, .linkOnly)
        }

        func testFlagWithPathRunsModelProbe() {
            let mode = LocalVQESelftest.parse(
                arguments: ["/path/to/app", "--localvqe-selftest", "/tmp/model.gguf"],
            )
            XCTAssertEqual(mode, .model(path: "/tmp/model.gguf"))
        }

        func testFollowingFlagIsNotMistakenForAModelPath() {
            let mode = LocalVQESelftest.parse(
                arguments: ["/path/to/app", "--localvqe-selftest", "--auto-watch"],
            )
            XCTAssertEqual(mode, .linkOnly)
        }
    }
#endif
