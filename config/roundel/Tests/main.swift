// The check program's entry point: runs every @Test in this program and exits with the result.
//
// 2026-12-12: there is no SwiftPM or Xcode here (decision 1), so the program starts Swift Testing itself.
// `__swiftPMEntryPoint` is the entry SwiftPM's own runner calls; it returns 0 when every test passed.
// If a future toolchain drops it, the fallback is decision 2's `check()` harness.
import Darwin
import Testing

let exitCode: CInt = await Testing.__swiftPMEntryPoint(passing: nil)
exit(exitCode)
