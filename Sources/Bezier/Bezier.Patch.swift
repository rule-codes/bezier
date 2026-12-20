public import Ordinal

extension Bezier {
    public struct Patch {
        public let controlPoints: [Point]
        public let width: Int

        @inlinable
        public init(rows: [Bezier<Point>]) throws(Bezier<Point>.Error) {
            guard let first = rows.first else { throw .empty }
            guard rows.allSatisfy({ $0.degree == first.degree }) else { throw .ragged }
            var points: [Point] = []
            points.reserveCapacity(rows.count * first.controlPoints.count)
            for row in rows { points.append(contentsOf: row.controlPoints) }
            self.controlPoints = points
            self.width = first.controlPoints.count
        }
    }
}

extension Bezier.Patch {
    @inlinable
    public var degree: (u: Int, v: Int) { (width - 1, controlPoints.count / width - 1) }

    @inlinable
    public subscript(row: Ordinal, column: Ordinal) -> Point {
        let row = Int(bitPattern: row)
        let column = Int(bitPattern: column)
        return controlPoints[row * width + column]
    }

    @inlinable
    public var transposed: Self {
        let height = controlPoints.count / width
        var points: [Point] = []
        points.reserveCapacity(controlPoints.count)
        for column in 0..<width {
            for row in 0..<height { points.append(controlPoints[row * width + column]) }
        }
        return Self(rectangular: points, width: height)
    }

    @inlinable
    public func map<Result, Failure: Swift::Error>(
        _ transform: (Point) throws(Failure) -> Result
    ) throws(Failure) -> Bezier<Result>.Patch {
        var result: [Result] = []
        result.reserveCapacity(controlPoints.count)
        for point in controlPoints { result.append(try transform(point)) }
        return Bezier<Result>.Patch(rectangular: result, width: width)
    }

    @inlinable
    public func row<Parameter, Failure: Swift::Error>(
        at v: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Bezier<Point> {
        var work = controlPoints
        var count = work.count / width
        while count > 1 {
            for row in 0..<(count - 1) {
                for column in 0..<width {
                    let index = row * width + column
                    work[index] = try interpolate(work[index], work[index + width], v)
                }
            }
            count -= 1
        }
        work.removeSubrange(width...)
        return Bezier(nonempty: work)
    }

    @inlinable
    public func column<Parameter, Failure: Swift::Error>(
        at u: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Bezier<Point> {
        var work = controlPoints
        try Self.collapseRows(&work, width: width, at: u, interpolating: interpolate)
        let height = work.count / width
        for row in 0..<height { work[row] = work[row * width] }
        work.removeSubrange(height...)
        return Bezier(nonempty: work)
    }

    @inlinable
    public func value<Parameter, Failure: Swift::Error>(
        at u: Parameter,
        _ v: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Point {
        let width = width
        return try withUnsafeTemporaryAllocation(
            of: Point.self,
            capacity: controlPoints.count
        ) { work throws(Failure) -> Point in
            let initialized = unsafe work.initialize(from: controlPoints).index
            defer { unsafe work.deinitialize() }
            var start = 0
            while start < initialized {
                var count = width
                while count > 1 {
                    for index in start..<(start + count - 1) {
                        unsafe work[index] = try interpolate(work[index], work[index + 1], u)
                    }
                    count -= 1
                }
                start += width
            }
            var count = initialized / width
            while count > 1 {
                for row in 0..<(count - 1) {
                    unsafe work[row * width] = try interpolate(
                        work[row * width],
                        work[(row + 1) * width],
                        v
                    )
                }
                count -= 1
            }
            return unsafe work[0]
        }
    }

    @inlinable
    internal static func collapseRows<Parameter, Failure: Swift::Error>(
        _ work: inout [Point],
        width: Int,
        at u: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) {
        var start = 0
        while start < work.count {
            var count = width
            while count > 1 {
                for index in start..<(start + count - 1) {
                    work[index] = try interpolate(work[index], work[index + 1], u)
                }
                count -= 1
            }
            start += width
        }
    }
}

extension Bezier.Patch: Equatable where Point: Equatable {}
extension Bezier.Patch: Hashable where Point: Hashable {}
extension Bezier.Patch: Sendable where Point: Sendable {}

extension Bezier.Patch {
    @inlinable
    public init(controlPoints rows: [[Point]]) throws(Bezier<Point>.Error) {
        guard let first = rows.first, !first.isEmpty else { throw .empty }
        var points: [Point] = []
        points.reserveCapacity(rows.count * first.count)
        for row in rows {
            guard !row.isEmpty else { throw .empty }
            guard row.count == first.count else { throw .ragged }
            points.append(contentsOf: row)
        }
        self.controlPoints = points
        self.width = first.count
    }

    @usableFromInline
    internal init(rectangular points: [Point], width: Int) {
        self.controlPoints = points
        self.width = width
    }
}

#if !hasFeature(Embedded)
    extension Bezier.Patch: Encodable where Point: Encodable {
        @inlinable
        public func encode(to encoder: any Encoder) throws {
            var rows = encoder.unkeyedContainer()
            var start = 0
            while start < controlPoints.count {
                var row = rows.nestedUnkeyedContainer()
                for index in start..<(start + width) { try row.encode(controlPoints[index]) }
                start += width
            }
        }
    }

    extension Bezier.Patch: Decodable where Point: Decodable {
        @inlinable
        public init(from decoder: any Decoder) throws {
            var rows = try decoder.unkeyedContainer()
            var points: [Point] = []
            var width = 0
            while !rows.isAtEnd {
                var row = try rows.nestedUnkeyedContainer()
                if points.isEmpty, let height = rows.count, let count = row.count {
                    points.reserveCapacity(height * count)
                }
                var count = 0
                while !row.isAtEnd {
                    points.append(try row.decode(Point.self))
                    count += 1
                }
                if width == 0 { width = count }
                guard count > 0, count == width else {
                    throw DecodingError.dataCorruptedError(
                        in: rows,
                        debugDescription: "A Bezier patch requires at least one row and rows of one degree"
                    )
                }
            }
            guard width > 0 else {
                throw DecodingError.dataCorruptedError(
                    in: rows,
                    debugDescription: "A Bezier patch requires at least one row and rows of one degree"
                )
            }
            self.init(rectangular: points, width: width)
        }
    }
#endif
