// Tests for LocalVQECanceller, the EchoCancelling seam over the vendored
// LocalVQE C API. The always-on tests exercise the linked static library
// (context creation failure + error reporting) without any model file. Tests
// that need a real .gguf model skip unless MEETINGTRANSCRIBER_LOCALVQE_MODEL
// points at one — the model is not bundled with the repository.
@testable import MeetingTranscriber
import XCTest

final class LocalVQECancellerTests: XCTestCase {
    /// Path to a LocalVQE AEC .gguf model, or nil when the opt-in env var is
    /// unset. Model-dependent tests skip cleanly without it.
    private var optInModelPath: String? {
        guard let path = ProcessInfo.processInfo.environment["MEETINGTRANSCRIBER_LOCALVQE_MODEL"],
              FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }

    private func requireModel() throws -> String {
        guard let path = optInModelPath else {
            throw XCTSkip("Set MEETINGTRANSCRIBER_LOCALVQE_MODEL to a LocalVQE .gguf to run")
        }
        return path
    }

    /// Deterministic speech-band test tone: a 440 Hz sine with a slow
    /// amplitude wobble so it is not spectrally trivial. Synthetic by design —
    /// no recorded audio is used anywhere in these tests.
    private func syntheticFarEnd(seconds: Double, sampleRate: Double = 16000) -> [Float] {
        let count = Int(seconds * sampleRate)
        return (0 ..< count).map { i in
            let t = Double(i) / sampleRate
            let wobble = 0.6 + 0.4 * sin(2 * .pi * 1.3 * t)
            return Float(0.5 * wobble * sin(2 * .pi * 440 * t))
        }
    }

    private func rms(_ signal: ArraySlice<Float>) -> Double {
        guard !signal.isEmpty else { return 0 }
        let acc = signal.reduce(0.0) { $0 + Double($1) * Double($1) }
        return (acc / Double(signal.count)).squareRoot()
    }

    // MARK: - Always-on (no model required)

    func testEmptyInputReturnsEmptyWithoutLoadingTheModel() async throws {
        // A nonexistent model path proves the short-circuit: reaching
        // localvqe_new would throw modelLoadFailed instead.
        let canceller = LocalVQECanceller(modelPath: "/nonexistent/model.gguf")
        let out = try await canceller.cancelEcho(mic: [], reference: [])
        XCTAssertEqual(out, [])
    }

    func testMissingModelThrowsModelLoadFailedWithLibraryMessage() async {
        let canceller = LocalVQECanceller(modelPath: "/nonexistent/model.gguf")
        do {
            _ = try await canceller.cancelEcho(mic: [0.1, 0.2], reference: [0.1, 0.2])
            XCTFail("expected modelLoadFailed")
        } catch let EchoCancellationError.modelLoadFailed(message) {
            // The message comes from localvqe_last_error — pin only that the
            // plumbing carries something through, not the exact wording.
            XCTAssertFalse(message.isEmpty)
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }

    // MARK: - Model-gated (skip when no .gguf is available)

    func testOutputMatchesInputLengthIncludingPartialTrailingHop() async throws {
        let model = try requireModel()
        let farEnd = syntheticFarEnd(seconds: 2)
        // Deliberately not a multiple of the 256-sample hop.
        let mic = Array(farEnd.prefix(farEnd.count - 100))
        let out = try await LocalVQECanceller(modelPath: model)
            .cancelEcho(mic: mic, reference: farEnd)
        XCTAssertEqual(out.count, mic.count)
        XCTAssertTrue(out.allSatisfy(\.isFinite))
    }

    func testPureEchoIsAttenuated() async throws {
        let model = try requireModel()
        let farEnd = syntheticFarEnd(seconds: 4)
        // Mic hears only the loudspeaker at reduced level — the canonical
        // far-end-only case every AEC must attenuate.
        let mic = farEnd.map { $0 * 0.5 }
        let out = try await LocalVQECanceller(modelPath: model)
            .cancelEcho(mic: mic, reference: farEnd)
        // Ignore the first second: the canceller converges from zero state.
        let settled = 16000
        let before = rms(mic[settled...])
        let after = rms(out[settled...])
        XCTAssertLessThan(after, before * 0.5, "echo-only input should drop by >6 dB")
    }

    func testCancellationStopsTheFrameLoop() async throws {
        let model = try requireModel()
        let farEnd = syntheticFarEnd(seconds: 60)
        let mic = farEnd.map { $0 * 0.5 }
        let task = Task {
            try await LocalVQECanceller(modelPath: model)
                .cancelEcho(mic: mic, reference: farEnd)
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("expected cancellation")
        } catch is CancellationError {
            // expected
        }
    }

    func testShortReferenceIsZeroPaddedNotCrashing() async throws {
        let model = try requireModel()
        let mic = syntheticFarEnd(seconds: 1)
        let reference = Array(mic.prefix(1000))
        let out = try await LocalVQECanceller(modelPath: model)
            .cancelEcho(mic: mic, reference: reference)
        XCTAssertEqual(out.count, mic.count)
    }
}
