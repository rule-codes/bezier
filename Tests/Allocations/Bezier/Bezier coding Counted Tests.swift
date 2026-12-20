#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Bezier
    import Testing

    extension Allocations {
        @Test
        func `Bezier and Bezier.Patch coding`() throws {
            let curve = Bezier(start: 0.0, control1: 1.0, control2: 3.0, end: 4.0)
            let patch = try Bezier<Double>.Patch(controlPoints: [[0, 1, 2], [3, 4, 5]])
            Self.record("Bezier.encode(to:)", expected: 0) {
                do { try curve.encode(to: Coder.Discarding()) } catch {}
            }
            Self.record("Bezier.init(from:)", expected: 1) {
                do { Benchmark.consume(try Bezier<Double>(from: Coder.Grid(height: 0, width: 4))) } catch {}
            }
            Self.record("Bezier.Patch.encode(to:)", expected: 0) {
                do { try patch.encode(to: Coder.Discarding()) } catch {}
            }
            Self.record("Bezier.Patch.init(from:)", expected: 1) {
                do {
                    Benchmark.consume(try Bezier<Double>.Patch(from: Coder.Grid(height: 2, width: 3)))
                } catch {}
            }
        }
    }

    extension Allocations {
        enum Coder {
            struct Discarding: Encoder {
                var codingPath: [any CodingKey] { [] }
                var userInfo: [CodingUserInfoKey: Any] { [:] }

                func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> {
                    preconditionFailure("A Bezier encodes no keyed container")
                }

                func unkeyedContainer() -> any UnkeyedEncodingContainer { Elements() }

                func singleValueContainer() -> any SingleValueEncodingContainer { Elements() }

                struct Elements: UnkeyedEncodingContainer, SingleValueEncodingContainer {
                    var count = 0
                    var codingPath: [any CodingKey] { [] }

                    mutating func encodeNil() throws { count += 1 }

                    mutating func encode<T: Encodable>(_ value: T) throws { count += 1 }

                    mutating func nestedContainer<NestedKey: CodingKey>(
                        keyedBy keyType: NestedKey.Type
                    ) -> KeyedEncodingContainer<NestedKey> {
                        preconditionFailure("A Bezier encodes no keyed container")
                    }

                    mutating func nestedUnkeyedContainer() -> any UnkeyedEncodingContainer {
                        count += 1
                        return Elements()
                    }

                    mutating func superEncoder() -> any Encoder { Coder.Discarding() }
                }
            }

            struct Grid: Decoder {
                let height: Int
                let width: Int
                var codingPath: [any CodingKey] { [] }
                var userInfo: [CodingUserInfoKey: Any] { [:] }

                func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
                    preconditionFailure("A Bezier decodes no keyed container")
                }

                func unkeyedContainer() throws -> any UnkeyedDecodingContainer {
                    Elements(height: height, width: width, currentIndex: 0)
                }

                func singleValueContainer() throws -> any SingleValueDecodingContainer { Number() }

                struct Elements: UnkeyedDecodingContainer {
                    let height: Int
                    let width: Int
                    var currentIndex: Int
                    var codingPath: [any CodingKey] { [] }
                    var count: Int? { height == 0 ? width : height }
                    var isAtEnd: Bool { currentIndex >= (height == 0 ? width : height) }

                    mutating func decodeNil() throws -> Bool { false }

                    mutating func decode<T: Decodable>(_ type: T.Type) throws -> T {
                        currentIndex += 1
                        return try T(from: Coder.Grid(height: 0, width: 0))
                    }

                    mutating func nestedContainer<NestedKey: CodingKey>(
                        keyedBy type: NestedKey.Type
                    ) throws -> KeyedDecodingContainer<NestedKey> {
                        preconditionFailure("A Bezier decodes no keyed container")
                    }

                    mutating func nestedUnkeyedContainer() throws -> any UnkeyedDecodingContainer {
                        currentIndex += 1
                        return Elements(height: 0, width: width, currentIndex: 0)
                    }

                    mutating func superDecoder() throws -> any Decoder { Coder.Grid(height: height, width: width) }
                }

                struct Number: SingleValueDecodingContainer {
                    var codingPath: [any CodingKey] { [] }

                    func decodeNil() -> Bool { false }

                    func decode(_ type: Double.Type) throws -> Double { 0.5 }

                    func decode<T: Decodable>(_ type: T.Type) throws -> T {
                        try T(from: Coder.Grid(height: 0, width: 0))
                    }
                }
            }
        }
    }
#endif
