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
            points.reserveCapacity(Bezier.capacity(rows.count, first.controlPoints.count))
            for row in rows { points.append(contentsOf: row.controlPoints) }
            self.controlPoints = points
            self.width = first.controlPoints.count
        }
    }
}

extension Bezier.Patch {
    @inlinable
    internal var height: Int { controlPoints.count / width }

    @inlinable
    internal var starts: StrideTo<Int> { stride(from: 0, to: controlPoints.count, by: width) }

    @inlinable
    public var degree: (u: Int, v: Int) { (width - 1, height - 1) }

    @inlinable
    public subscript(row: Ordinal, column: Ordinal) -> Point? {
        guard let row = Int(exactly: row), let column = Int(exactly: column), column < width else { return nil }
        let start = row.multipliedReportingOverflow(by: width)
        guard !start.overflow, start.partialValue < controlPoints.count else { return nil }
        return controlPoints[start.partialValue + column]
    }

    @inlinable
    public var transposed: Self {
        var points: [Point] = []
        points.reserveCapacity(controlPoints.count)
        for column in 0..<width {
            var index = column
            while index < controlPoints.count {
                points.append(controlPoints[index])
                index += width
            }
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
        try work.withUnsafeMutableBufferPointer { work throws(Failure) in
            for column in 0..<width {
                unsafe try Bezier.collapse(work, from: column, by: width, count: height, at: v, interpolating: interpolate)
            }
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
        try work.withUnsafeMutableBufferPointer { work throws(Failure) in
            unsafe try collapseRows(of: work, at: u, interpolating: interpolate)
        }
        work.removeSubrange(height...)
        return Bezier(nonempty: work)
    }

    @inlinable
    public func value<Parameter, Failure: Swift::Error>(
        at u: Parameter,
        _ v: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Point {
        unsafe try Bezier.withCopy(of: controlPoints) { work throws(Failure) -> Point in
            unsafe try collapseRows(of: work, at: u, interpolating: interpolate)
            return unsafe try Bezier.collapse(work, from: 0, by: 1, count: height, at: v, interpolating: interpolate)
        }
    }

    @inlinable
    internal func collapseRows<Parameter, Failure: Swift::Error>(
        of work: UnsafeMutableBufferPointer<Point>,
        at u: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) {
        for (row, start) in starts.enumerated() {
            unsafe work[row] = try Bezier.collapse(work, from: start, by: 1, count: width, at: u, interpolating: interpolate)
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
        points.reserveCapacity(Bezier.capacity(rows.count, first.count))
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
            for start in starts {
                var row = rows.nestedUnkeyedContainer()
                for column in 0..<width { try row.encode(controlPoints[start + column]) }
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
                points.reserveCapacity(Bezier.capacity(announced: rows.count, row.count))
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
