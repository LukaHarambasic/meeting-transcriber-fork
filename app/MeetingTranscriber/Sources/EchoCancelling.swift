// Seam for acoustic echo cancellation: removing the far-end (loudspeaker)
// signal's bleed from the microphone track before transcription. This file is
// the abstraction only — nothing in the pipeline consumes it yet; the concrete
// implementation is LocalVQECanceller.
import Foundation

/// Errors surfaced by an `EchoCancelling` implementation.
enum EchoCancellationError: Error, Equatable {
    /// The echo-cancellation model could not be loaded. The payload is the
    /// underlying library's own error message, passed through verbatim.
    case modelLoadFailed(String)
    /// A processing call failed mid-stream. `code` is the library's return
    /// code, `message` its error string at the time of failure.
    case processingFailed(code: Int32, message: String)
}

/// Removes far-end echo from a microphone recording.
///
/// Contract: both tracks are mono Float32 PCM at 16 kHz sharing one timeline
/// (sample `i` of `mic` and `reference` are simultaneous). The result has
/// exactly `mic.count` samples. No time alignment is performed — the seam
/// passes both tracks through as given; whether the underlying canceller
/// tolerates inter-track delay is its own property, not this contract's.
/// A `reference` shorter than `mic` is treated as silence past its end; a
/// longer one is ignored past `mic.count`.
protocol EchoCancelling: Sendable {
    // Referenced only through the concrete type until the pipeline consumer
    // lands in a follow-up; the analyzer cannot see that intent.
    // swiftlint:disable:next unused_declaration
    func cancelEcho(mic: [Float], reference: [Float]) async throws -> [Float]
}
