# bezier

Use this package when you need a Bézier curve of any degree over a point type you choose, and you want to evaluate it, subdivide it, reverse it or map its control points without the curve knowing anything about your coordinate arithmetic.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/bezier", branch: "main")`
- `.product(name: "Bezier", package: "bezier")`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Bezier` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Bezier

- `Bezier` (struct)
- `Bezier.Error` (enum)
- `Bezier.Patch` (struct)
