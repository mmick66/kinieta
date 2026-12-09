#if canImport(UIKit)
import Testing
import UIKit

@testable import Kinieta

/// Scaling tests. Each one times the same work at two sizes and checks that
/// four times the work takes well under sixteen times as long, the ratio a
/// quadratic cost would give. Part of `EngineTests` so they run serialized
/// with the other tests that drive `Engine.shared`.
extension EngineTests {

    // MARK: Performance

    @Test func presetEasingsShareOneBakedTable() {
        let curves: [Easing.Curve] = [.sine, .quad, .cubic, .quart, .quint, .expo, .back]
        let easings: [(Easing.Curve) -> Easing] = [Easing.in, Easing.out, Easing.inOut]
        for curve in curves {
            for easing in easings {
                let first = easing(curve).bezier.points
                let second = easing(curve).bezier.points
                #expect(tableAddress(first) == tableAddress(second))
            }
        }
    }

    @Test func longTimelinesBuildAndRunInLinearTime() {
        let frames = ManualFrameDriver.install()
        defer { frames.uninstall() }
        expectLinearScaling(from: 2_500, to: 10_000) { count in buildAndRunTimeline(of: count, frames) }
    }

    @Test func manyTimelinesFinishingTogetherRunInLinearTime() {
        let frames = ManualFrameDriver.install()
        defer { frames.uninstall() }
        expectLinearScaling(from: 2_500, to: 10_000) { count in runTimelines(count, frames) }
    }

    @Test func groupingAndCancellingManyTimelinesRunInLinearTime() {
        let frames = ManualFrameDriver.install()
        defer { frames.uninstall() }
        expectLinearScaling(from: 2_500, to: 10_000) { count in groupAndCancel(count, frames) }
    }

    private func tableAddress(_ points: [Bezier.Point]) -> UnsafeRawPointer? {
        points.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) }
    }

    /// One timeline of `count` eased animations, in groups of four, run to the end.
    private func buildAndRunTimeline(of count: Int, _ frames: ManualFrameDriver) {
        let view = UIView()
        let handle = Kinieta(for: view)
        for index in 0..<count {
            handle.animate(.x(CGFloat(index)), duration: 0.001).easeInOut(.back)
            if index % 4 == 3 { handle.parallel() }
        }
        while handle.state != .finished && frames.isRunning { frames.step() }
        #expect(handle.state == .finished)
    }

    /// `count` timelines that all finish on the same frame.
    private func runTimelines(_ count: Int, _ frames: ManualFrameDriver) {
        let view = UIView()
        let handles = (0..<count).map { _ in view.animate(.x(1), duration: 0.01) }
        while frames.isRunning { frames.step() }
        #expect(handles.allSatisfy { $0.state == .finished })
    }

    /// `count` timelines grouped while `count` others run, then the group
    /// cancelled, which cancels its timelines too.
    private func groupAndCancel(_ count: Int, _ frames: ManualFrameDriver) {
        let view = UIView()
        let others = (0..<count).map { _ in view.animate(.y(1), duration: 0.01) }
        let handles = (0..<count).map { _ in view.animate(.x(1), duration: 1) }
        Kinieta.group(handles).cancel()
        #expect(handles.allSatisfy { $0.state == .cancelled })
        while frames.isRunning { frames.step() }
        #expect(others.allSatisfy { $0.state == .finished })
    }

    /// Expects `work` at the `large` size, four times `small`, to cost less than
    /// eight times as much.
    ///
    /// The cost is the CPU time of the calling thread, not time on the wall
    /// clock: a stretch in which the thread is not scheduled, which a busy CI
    /// runner has many of, then counts for nothing. The two sizes are timed in
    /// turn and the best of each is kept, for three rounds and then for up to
    /// seven more while the ratio is over the limit. Noise only ever adds time,
    /// so more rounds bring both closer to the real cost, and a quadratic one
    /// stays over the limit however many there are.
    private func expectLinearScaling(
        from small: Int, to large: Int, sourceLocation: SourceLocation = #_sourceLocation, _ work: (Int) -> Void
    ) {
        func cpuTime(_ count: Int) -> UInt64 {
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            work(count)
            return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start
        }
        var smallTime = UInt64.max
        var largeTime = UInt64.max
        var rounds = 0
        repeat {
            smallTime = min(smallTime, cpuTime(small))
            largeTime = min(largeTime, cpuTime(large))
            rounds += 1
        } while rounds < 3 || (rounds < 10 && largeTime >= smallTime * 8)
        // In the failure too: CI shows that, and not what a test prints.
        let measured: Comment = """
            \(small): \(Duration.nanoseconds(smallTime)), \(large): \(Duration.nanoseconds(largeTime)), \
            ratio \(Double(largeTime) / Double(smallTime)) after \(rounds) rounds
            """
        print(measured)
        #expect(largeTime < smallTime * 8, measured, sourceLocation: sourceLocation)
    }
}
#endif
