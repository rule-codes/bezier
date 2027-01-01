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
            let patch = try Bezier<Double>.Patch(controlPoints: rows)
            let lerp: (Double, Double, Double) -> Double = { a, b, t in a + (b - a) * t }
            Self.record("Bezier.Patch.degree", expected: 0) { Benchmark.consume(patch.degree) }
            let curves = [Bezier(start: 0.0, end: 1.0), Bezier(start: 2.0, end: 3.0)]
            Self.record("Bezier.Patch.init(rows:)", expected: 0) {
                do { Benchmark.consume(try Bezier<Double>.Patch(rows: curves)) } catch {}
            }
            Self.record("Bezier.Patch.controlPoints", expected: 2) { Benchmark.consume(patch.controlPoints) }
            Self.record("Bezier.Patch.width", expected: 0) { Benchmark.consume(patch.width) }
            Self.record("Bezier.Patch.subscript(_:_:)", expected: 0) { Benchmark.consume(patch[1, 2]) }
            Self.record("Bezier.Patch.transposed", expected: 4) { Benchmark.consume(patch.transposed) }
            Self.record("Bezier.Patch.map(_:)", expected: 3) { Benchmark.consume(patch.map { $0 * 2 }) }
            Self.record("Bezier.Patch.row(at:interpolating:)", expected: 5) {
                Benchmark.consume(patch.row(at: 0.5, interpolating: lerp))
            }
            Self.record("Bezier.Patch.column(at:interpolating:)", expected: 1) {
                Benchmark.consume(patch.column(at: 0.5, interpolating: lerp))
            }
            Self.record("Bezier.Patch.value(at:_:interpolating:)", expected: 0) {
                Benchmark.consume(patch.value(at: 0.5, 0.5, interpolating: lerp))
            }
        }
    }
#endif
