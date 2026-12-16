import SwiftUI

enum ParallaxPattern: String, CaseIterable {
    case scanBands, pinstripes, crosshatch, dashes, railroad, barcode, rain, driftLines, brackets, chain
    case rings, diamonds, squares, triangles, hexagons, octagons, arches, pills, chevrons, prisms
    case dots, sparkles, crosses, asterisks, confetti, bubbles, targets, fourPetals, snowflakes, halftone
    case sineWaves, zigzags, ripples, scallops, orbitals, spirals, contour, coils, ribbons, bowties
    case checkerboard, weave, circuit, lattice, stairs, maze, stars, fans, sunburst, dashField

    var fill: Bool {
        switch self {
        case .scanBands, .barcode, .confetti, .dots, .halftone, .checkerboard, .dashes, .dashField:
            return true
        default: return false
        }
    }

    private static let tiles = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.makeTile) })

    var tile: Path { Self.tiles[self] ?? Path() }

    private var makeTile: Path {
        Path { path in
            func lines(_ points: [(Double, Double)], closed: Bool = false) {
                guard let first = points.first else { return }
                path.move(to: CGPoint(x: first.0, y: first.1))
                for point in points.dropFirst() {
                    path.addLine(to: CGPoint(x: point.0, y: point.1))
                }
                if closed { path.closeSubpath() }
            }

            func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
                path.addRect(CGRect(x: x, y: y, width: width, height: height))
            }

            func ellipse(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
                path.addEllipse(in: CGRect(x: x, y: y, width: width, height: height))
            }

            func polygon(_ sides: Int, _ radius: Double, rotation: Double = -.pi / 2) {
                lines((0..<sides).map { index in
                    let angle = rotation + Double(index) * 2 * .pi / Double(sides)
                    return (0.5 + radius * cos(angle), 0.5 + radius * sin(angle))
                }, closed: true)
            }

            func wave(_ height: Double, _ amplitude: Double, _ phase: Double = 0) {
                lines((0...24).map { index in
                    let x = Double(index) / 24
                    return (x, height + sin(x * 2 * .pi + phase) * amplitude)
                })
            }

            switch self {
            case .scanBands:
                rect(0.03, 0, 0.38, 1)
                rect(0.50, 0, 0.08, 1)
            case .pinstripes:
                for x in [0.09, 0.18, 0.29, 0.56, 0.64, 0.78] { lines([(x, 0), (x, 1)]) }
            case .crosshatch:
                lines([(0, 0), (1, 1)]); lines([(0, 1), (1, 0)])
                lines([(0, 0.5), (0.5, 1)]); lines([(0.5, 0), (1, 0.5)])
                lines([(0.5, 0), (0, 0.5)]); lines([(1, 0.5), (0.5, 1)])
            case .dashes:
                rect(0.08, 0.22, 0.48, 0.06); rect(0.57, 0.67, 0.32, 0.06)
            case .railroad:
                lines([(0.27, 0), (0.27, 1)]); lines([(0.73, 0), (0.73, 1)])
                for y in [0.18, 0.50, 0.82] { lines([(0.13, y), (0.87, y)]) }
            case .barcode:
                for (x, w) in [(0.08, 0.04), (0.18, 0.10), (0.38, 0.04), (0.48, 0.12), (0.71, 0.08), (0.88, 0.028)] {
                    rect(x, 0.12, w, 0.76)
                }
            case .rain:
                lines([(0.2, 0.03), (0.2, 0.43)]); lines([(0.44, 0.51), (0.44, 0.74)])
                lines([(0.69, 0.17), (0.69, 0.75)]); lines([(0.87, 0.68), (0.87, 0.96)])
            case .driftLines:
                for y in [0.08, 0.24, 0.57, 0.83] { lines([(0.10, y), (0.82, y + 0.12)]) }
            case .brackets:
                lines([(0.30, 0.15), (0.14, 0.15), (0.14, 0.85), (0.30, 0.85)])
                lines([(0.70, 0.15), (0.86, 0.15), (0.86, 0.85), (0.70, 0.85)])
            case .chain:
                ellipse(0.07, 0.25, 0.57, 0.47); ellipse(0.36, 0.25, 0.57, 0.47)
            case .rings:
                for r in [0.14, 0.26, 0.37] { ellipse(0.5 - r, 0.5 - r, 2 * r, 2 * r) }
            case .diamonds:
                polygon(4, 0.40); polygon(4, 0.19)
            case .squares:
                rect(0.14, 0.14, 0.72, 0.72); rect(0.30, 0.30, 0.40, 0.40)
            case .triangles:
                polygon(3, 0.44); polygon(3, 0.30, rotation: .pi / 2)
            case .hexagons:
                polygon(6, 0.42, rotation: 0)
                lines([(0.08, 0.5), (0.5, 0.5), (0.71, 0.14)])
                lines([(0.5, 0.5), (0.71, 0.86)])
            case .octagons:
                polygon(8, 0.43, rotation: .pi / 8); polygon(8, 0.29)
            case .arches:
                for step in [0.21, 0.34, 0.43] {
                    lines((0...20).map { index in
                        let a = .pi * Double(index) / 20
                        return (0.5 + step * cos(a), 0.73 - step * sin(a))
                    })
                }
            case .pills:
                path.addRoundedRect(in: CGRect(x: 0.05, y: 0.34, width: 0.90, height: 0.32),
                                    cornerSize: CGSize(width: 0.16, height: 0.16))
                lines([(0.5, 0.34), (0.5, 0.66)])
            case .chevrons:
                for y in [0.10, 0.32, 0.54] { lines([(0.12, y + 0.27), (0.50, y), (0.88, y + 0.27)]) }
            case .prisms:
                lines([(0.5, 0.10), (0.88, 0.33), (0.88, 0.71), (0.50, 0.92),
                       (0.12, 0.71), (0.12, 0.33)], closed: true)
                lines([(0.12, 0.33), (0.5, 0.53), (0.88, 0.33)]); lines([(0.5, 0.53), (0.5, 0.92)])
            case .dots:
                for x in [0.21, 0.68] { for y in [0.21, 0.68] { ellipse(x, y, 0.10, 0.10) } }
            case .sparkles:
                lines([(0.50, 0.10), (0.59, 0.41), (0.90, 0.50), (0.59, 0.59),
                       (0.50, 0.90), (0.41, 0.59), (0.10, 0.50), (0.41, 0.41)], closed: true)
            case .crosses:
                lines([(0.17, 0.50), (0.83, 0.50)]); lines([(0.50, 0.17), (0.50, 0.83)])
            case .asterisks:
                for index in 0..<3 {
                    let a = Double(index) * .pi / 3
                    lines([(0.5 - cos(a) * 0.35, 0.5 - sin(a) * 0.35),
                           (0.5 + cos(a) * 0.35, 0.5 + sin(a) * 0.35)])
                }
            case .confetti:
                rect(0.13, 0.15, 0.15, 0.041); rect(0.72, 0.49, 0.05, 0.18)
                lines([(0.24, 0.73), (0.38, 0.78), (0.34, 0.88), (0.19, 0.83)], closed: true)
                ellipse(0.56, 0.11, 0.10, 0.10)
            case .bubbles:
                ellipse(0.13, 0.38, 0.48, 0.48); ellipse(0.59, 0.13, 0.29, 0.29)
                ellipse(0.68, 0.63, 0.13, 0.13)
            case .targets:
                ellipse(0.17, 0.17, 0.66, 0.66); ellipse(0.42, 0.42, 0.16, 0.16)
                lines([(0.50, 0.06), (0.50, 0.31)]); lines([(0.50, 0.69), (0.50, 0.94)])
                lines([(0.06, 0.50), (0.31, 0.50)]); lines([(0.69, 0.50), (0.94, 0.50)])
            case .fourPetals:
                ellipse(0.39, 0.09, 0.22, 0.42); ellipse(0.39, 0.49, 0.22, 0.42)
                ellipse(0.09, 0.39, 0.42, 0.22); ellipse(0.49, 0.39, 0.42, 0.22)
            case .snowflakes:
                for index in 0..<6 {
                    let a = Double(index) * .pi / 3
                    let tip = (0.5 + 0.38 * cos(a), 0.5 + 0.38 * sin(a))
                    lines([(0.5, 0.5), tip])
                    let fork = (0.5 + 0.25 * cos(a), 0.5 + 0.25 * sin(a))
                    for side in [-1.0, 1.0] {
                        lines([fork, (fork.0 + 0.11 * cos(a + side * 1.2),
                                      fork.1 + 0.11 * sin(a + side * 1.2))])
                    }
                }
            case .halftone:
                for row in 0..<4 {
                    for column in 0..<4 {
                        let diameter = 0.035 + Double(row + column) * 0.019
                        ellipse(0.08 + Double(column) * 0.23, 0.08 + Double(row) * 0.23, diameter, diameter)
                    }
                }
            case .sineWaves:
                for y in [0.23, 0.50, 0.77] { wave(y, 0.12) }
            case .zigzags:
                for y in [0.25, 0.50, 0.75] {
                    lines((0...6).map { (Double($0) / 6, y + ($0.isMultiple(of: 2) ? -0.08 : 0.08)) })
                }
            case .ripples:
                wave(0.17, 0.08, 0); wave(0.39, 0.09, 0.9); wave(0.61, 0.10, 1.8); wave(0.83, 0.11, 2.7)
            case .scallops:
                for row in [0.27, 0.65] {
                    for column in [0.25, 0.75] {
                        lines((0...12).map { index in
                            let a = .pi * Double(index) / 12
                            return (column + 0.25 * cos(a), row + 0.22 * sin(a))
                        })
                    }
                }
            case .orbitals:
                ellipse(0.08, 0.34, 0.84, 0.32); ellipse(0.34, 0.08, 0.32, 0.84)
                ellipse(0.43, 0.43, 0.14, 0.14)
            case .spirals:
                lines((0...50).map { index in
                    let t = Double(index) / 50
                    return (0.5 + cos(t * .pi * 5) * t * 0.42, 0.5 + sin(t * .pi * 5) * t * 0.42)
                })
            case .contour:
                for r in [0.14, 0.24, 0.34, 0.43] {
                    lines((0..<28).map { index in
                        let a = Double(index) * 2 * .pi / 28
                        let shape = r * (1 + 0.12 * sin(3 * a) + 0.08 * cos(5 * a))
                        return (0.50 + shape * cos(a), 0.50 + shape * sin(a))
                    }, closed: true)
                }
            case .coils:
                wave(0.50, 0.26, 0); wave(0.50, 0.26, .pi)
                for x in [0.12, 0.35, 0.62, 0.84] { lines([(x, 0.37), (x, 0.63)]) }
            case .ribbons:
                wave(0.40, 0.30); wave(0.52, 0.30); wave(0.64, 0.30)
            case .bowties:
                lines([(0.14, 0.22), (0.86, 0.78), (0.86, 0.22), (0.14, 0.78)], closed: true)
                ellipse(0.44, 0.44, 0.12, 0.12)
            case .checkerboard:
                rect(0.02, 0.02, 0.46, 0.46); rect(0.52, 0.52, 0.46, 0.46)
            case .weave:
                for v in [0.16, 0.36, 0.64, 0.84] {
                    lines([(v, 0), (v, 0.31)]); lines([(v, 0.69), (v, 1)])
                    lines([(0, v), (0.31, v)]); lines([(0.69, v), (1, v)])
                }
                rect(0.30, 0.30, 0.40, 0.40)
            case .circuit:
                lines([(0, 0.31), (0.30, 0.31), (0.55, 0.56), (0.78, 0.56)])
                lines([(0.19, 1), (0.19, 0.68), (0.43, 0.44), (0.43, 0.11)])
                ellipse(0.74, 0.51, 0.10, 0.10); ellipse(0.38, 0.06, 0.10, 0.10)
            case .lattice:
                for coord in [0.25, 0.50, 0.75] {
                    lines([(coord, 0), (coord, 1)]); lines([(0, coord), (1, coord)])
                }
                rect(0.43, 0.43, 0.14, 0.14)
            case .stairs:
                for offset in [0.02, 0.20, 0.39] {
                    lines([(0, 0.60 + offset), (0.24, 0.60 + offset), (0.24, 0.40 + offset),
                           (0.48, 0.40 + offset), (0.48, 0.20 + offset), (0.72, 0.20 + offset),
                           (0.72, offset), (1, offset)])
                }
            case .maze:
                lines([(0.08, 0), (0.08, 0.90), (0.89, 0.90), (0.89, 0.10), (0.34, 0.10),
                       (0.34, 0.66), (0.69, 0.66), (0.69, 0.32), (0.52, 0.32), (0.52, 0.48)])
            case .stars:
                lines((0..<10).map { index in
                    let r = index.isMultiple(of: 2) ? 0.43 : 0.18
                    let a = Double(index) * .pi / 5 - .pi / 2
                    return (0.5 + r * cos(a), 0.5 + r * sin(a))
                }, closed: true)
            case .fans:
                for x in [0.05, 0.21, 0.37, 0.63, 0.79, 0.95] { lines([(0.5, 0.87), (x, 0.13)]) }
                lines([(0.05, 0.13), (0.95, 0.13)])
            case .sunburst:
                ellipse(0.36, 0.36, 0.28, 0.28)
                for index in 0..<12 {
                    let a = Double(index) * 2 * .pi / 12
                    lines([(0.5 + cos(a) * 0.21, 0.5 + sin(a) * 0.21),
                           (0.5 + cos(a) * 0.44, 0.5 + sin(a) * 0.44)])
                }
            case .dashField:
                for (x, y, w) in [(0.05, 0.16, 0.23), (0.57, 0.22, 0.18), (0.28, 0.50, 0.34), (0.74, 0.76, 0.15)] {
                    path.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: 0.044),
                                        cornerSize: CGSize(width: 0.02, height: 0.02))
                }
            }
        }
    }
}
