public import Ordinal

extension Bezier {
    public struct Patch {
        @usableFromInline
        internal let rows: Bezier<Bezier<Point>>

        @inlinable
        public init(rows: [Bezier<Point>]) throws(Bezier<Point>.Error) {
            guard let first = rows.first else { throw .empty }
            guard rows.allSatisfy({ $0.degree == first.degree }) else { throw .ragged }
            self.rows = Bezier<Bezier<Point>>(nonempty: rows)
        }

        @usableFromInline
        internal init(rectangular rows: Bezier<Bezier<Point>>) { self.rows = rows }
    }
}

extension Bezier.Patch {
    @inlinable
    public init(controlPoints rows: [[Point]]) throws(Bezier<Point>.Error) {
        var curves: [Bezier<Point>] = []
        curves.reserveCapacity(rows.count)
        for row in rows { curves.append(try Bezier(controlPoints: row)) }
        try self.init(rows: curves)
    }

    @inlinable
    public var controlPoints: [Point] { rows.controlPoints.flatMap { $0.controlPoints } }

    @inlinable
    public var width: Int { rows.start.controlPoints.count }

    @inlinable
    public var degree: (u: Int, v: Int) { (rows.start.degree, rows.degree) }

    @inlinable
    public subscript(row: Ordinal, column: Ordinal) -> Point? {
        guard let row = Int(exactly: row), row < rows.controlPoints.count else { return nil }
        let points = rows.controlPoints[row].controlPoints
        guard let column = Int(exactly: column), column < points.count else { return nil }
        return points[column]
    }

    @inlinable
    public var transposed: Self {
        let columns = rows.start.controlPoints.indices.map { column in rows.map { $0.controlPoints[column] } }
        return Self(rectangular: Bezier<Bezier<Point>>(nonempty: columns))
    }

    @inlinable
    public func map<Result, Failure: Swift::Error>(
        _ transform: (Point) throws(Failure) -> Result
    ) throws(Failure) -> Bezier<Result>.Patch {
        Bezier<Result>.Patch(rectangular: try rows.map { row throws(Failure) in try row.map(transform) })
    }

    @inlinable
    public func row<Parameter, Failure: Swift::Error>(
        at v: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Bezier<Point> {
        try transposed.column(at: v, interpolating: interpolate)
    }

    @inlinable
    public func column<Parameter, Failure: Swift::Error>(
        at u: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Bezier<Point> {
        try rows.map { row throws(Failure) in try row.value(at: u, interpolating: interpolate) }
    }

    @inlinable
    public func value<Parameter, Failure: Swift::Error>(
        at u: Parameter,
        _ v: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Point {
        try rows.value(at: v, interpolating: interpolate) { row throws(Failure) in
            try row.value(at: u, interpolating: interpolate)
        }
    }
}

extension Bezier.Patch: Equatable where Point: Equatable {}
extension Bezier.Patch: Hashable where Point: Hashable {}
extension Bezier.Patch: Sendable where Point: Sendable {}

#if !hasFeature(Embedded)
    extension Bezier.Patch: Encodable where Point: Encodable {
        @inlinable
        public func encode(to encoder: any Encoder) throws {
            var rows = encoder.unkeyedContainer()
            for curve in self.rows.controlPoints {
                var row = rows.nestedUnkeyedContainer()
                for point in curve.controlPoints { try row.encode(point) }
            }
        }
    }

    extension Bezier.Patch: Decodable where Point: Decodable {
        @inlinable
        public init(from decoder: any Decoder) throws {
            var rows = try decoder.unkeyedContainer()
            var net: [[Point]] = []
            net.reserveCapacity(Bezier.capacity(announced: rows.count))
            while !rows.isAtEnd {
                var row = try rows.nestedUnkeyedContainer()
                var points: [Point] = []
                points.reserveCapacity(Bezier.capacity(announced: row.count))
                while !row.isAtEnd { points.append(try row.decode(Point.self)) }
                net.append(points)
            }
            do throws(Bezier<Point>.Error) {
                try self.init(controlPoints: net)
            } catch {
                throw DecodingError.dataCorruptedError(
                    in: rows,
                    debugDescription: "A Bezier patch requires at least one row and rows of one degree"
                )
            }
        }
    }
#endif
