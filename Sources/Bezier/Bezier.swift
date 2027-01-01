public struct Bezier<Point> {
    public let controlPoints: [Point]

    @inlinable
    public init(controlPoints: [Point]) throws(Error) {
        guard !controlPoints.isEmpty else { throw .empty }
        self.controlPoints = controlPoints
    }
}

extension Bezier {
    @inlinable
    public var degree: Int { controlPoints.endIndex - 1 }
    @inlinable
    public var start: Point { controlPoints[0] }
    @inlinable
    public var end: Point { controlPoints[controlPoints.endIndex - 1] }
    @inlinable
    public var reversed: Self { Self(nonempty: controlPoints.reversed()) }

    @inlinable
    public func map<Result, Failure: Swift::Error>(
        _ transform: (Point) throws(Failure) -> Result
    ) throws(Failure) -> Bezier<Result> {
        var result: [Result] = []
        result.reserveCapacity(controlPoints.count)
        for point in controlPoints { result.append(try transform(point)) }
        return Bezier<Result>(nonempty: result)
    }

    @inlinable
    public func value<Parameter, Failure: Swift::Error>(
        at parameter: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> Point {
        try value(at: parameter, interpolating: interpolate) { point throws(Failure) in point }
    }

    @inlinable
    internal func value<Value, Parameter, Failure: Swift::Error>(
        at parameter: Parameter,
        interpolating interpolate: (Value, Value, Parameter) throws(Failure) -> Value,
        of value: (Point) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        try withTemporaryAllocation(of: Value.self, capacity: controlPoints.count) { work throws(Failure) -> Value in
            for point in controlPoints { work.append(try value(point)) }
            var values = work.mutableSpan
            var last = degree
            while last > 0 {
                for index in 0..<last {
                    values[index] = try interpolate(values[index], values[index + 1], parameter)
                }
                last -= 1
            }
            return values[0]
        }
    }

    @inlinable
    public func split<Parameter, Failure: Swift::Error>(
        at parameter: Parameter,
        interpolating interpolate: (Point, Point, Parameter) throws(Failure) -> Point
    ) throws(Failure) -> (left: Self, right: Self) {
        let last = controlPoints.endIndex - 1
        var left = controlPoints
        var right = controlPoints
        var level = 1
        while level <= last {
            var index = last
            while index >= level {
                left[index] = try interpolate(left[index - 1], left[index], parameter)
                index -= 1
            }
            right[last - level] = left[last]
            level += 1
        }
        return (Self(nonempty: left), Self(nonempty: right))
    }
}

extension Bezier: Equatable where Point: Equatable {}
extension Bezier: Hashable where Point: Hashable {}
extension Bezier: Sendable where Point: Sendable {}

extension Bezier {

    @inlinable
    public init(point: Point) { self.controlPoints = [point] }

    @inlinable
    public init(start: Point, end: Point) {
        self.controlPoints = [start, end]
    }

    @inlinable
    public init(start: Point, control: Point, end: Point) {
        self.controlPoints = [start, control, end]
    }

    @inlinable
    public init(start: Point, control1: Point, control2: Point, end: Point) {
        self.controlPoints = [start, control1, control2, end]
    }

    @usableFromInline
    internal init(nonempty controlPoints: [Point]) { self.controlPoints = controlPoints }
}

#if !hasFeature(Embedded)
    extension Bezier {
        @usableFromInline
        internal static func capacity(announced count: Int?) -> Int { Swift.max(0, Swift.min(count ?? 0, 4096)) }
    }

    extension Bezier: Encodable where Point: Encodable {
        @inlinable
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.unkeyedContainer()
            for point in controlPoints { try container.encode(point) }
        }
    }

    extension Bezier: Decodable where Point: Decodable {
        @inlinable
        public init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            var points: [Point] = []
            points.reserveCapacity(Self.capacity(announced: container.count))
            while !container.isAtEnd { points.append(try container.decode(Point.self)) }
            guard !points.isEmpty else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "A Bezier curve requires at least one control point"
                )
            }
            self.init(nonempty: points)
        }
    }
#endif
