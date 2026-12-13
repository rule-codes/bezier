#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Bezier
    import Testing

    extension Allocations {
        @Test
        func `Bezier map, split and patch`() throws {
            let curve = Bezier(start: 0.0, control1: 1.0, control2: 3.0, end: 4.0)
            let rows: [[Double]] = [[0, 1, 2], [3, 4, 5]]
            let middle: (Double, Double, Double) -> Double = { a, b, t in a + (b - a) * t }
            Self.record("Bezier.map(_:)", expected: 1) { Benchmark.consume(curve.map { $0 * 2 }) }
            Self.record("Bezier.split(at:interpolating:)", expected: 2) {
                Benchmark.consume(curve.split(at: 0.5, interpolating: middle))
            }
            Self.record("Bezier.Patch.init(controlPoints:)", expected: 1) {
                do { Benchmark.consume(try Bezier<Double>.Patch(controlPoints: rows)) } catch {}
            }
        }
    }
#endif
