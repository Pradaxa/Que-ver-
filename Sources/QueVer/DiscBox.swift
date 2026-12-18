import SwiftUI
import QuartzCore

private struct Point3 {
    var x: CGFloat
    var y: CGFloat
    var z: CGFloat
    static func + (left: Self, right: Self) -> Self { .init(x: left.x + right.x, y: left.y + right.y, z: left.z + right.z) }
    static func * (p: Self, s: CGFloat) -> Self { .init(x: p.x * s, y: p.y * s, z: p.z * s) }
    func dot(_ p: Self) -> CGFloat { x * p.x + y * p.y + z * p.z }
}

/// The front and spine are two faces of one cuboid. All six faces share the
/// same model-space edges, yaw, scale and camera, so the seam stays attached.
struct DiscBox: View {
    let film: Film
    let width: CGFloat
    let gap: Double
    private let depth: CGFloat = 34
    private let lens: CGFloat = 1100
    private enum Face: CaseIterable, Hashable { case front, spine, right, back, top, bottom }
    private struct Surface {
        let origin: Point3
        let u: Point3
        let v: Point3
        let normal: Point3
        let width: CGFloat
        let height: CGFloat
    }
    private var height: CGFloat { width * 1.5 }
    private var turn: CGFloat { min(1, abs(CGFloat(gap))) }
    private var shift: CGFloat {
        CGFloat(gap) * 42 + (gap < 0 ? -1 : 1) * (width / 2 - 15) * turn
    }
    private var easing: CGFloat { turn * turn * (3 - 2 * turn) }
    private var angle: CGFloat { easing * (.pi / 2 - atan(shift / lens)) }
    private var size: CGFloat { 1 - 0.12 * easing }
    var body: some View {
        ZStack {
            ForEach(Face.allCases, id: \.self) { face in
                let s = surface(face)
                let center = s.origin + s.u * (s.width / 2) + s.v * (s.height / 2)
                let turned = rotate(center) * size + Point3(x: shift, y: 0, z: 0)
                let look = Point3(x: -turned.x, y: -turned.y, z: lens - turned.z)
                if rotate(s.normal).dot(look) > 0 {
                    skin(face, s)
                        .projectionEffect(transform(s))
                        .zIndex(Double(turned.z))
                }
            }
        }
        .frame(width: width, height: height)
        // Mask only the projected outer silhouette, not the individual faces.
        // A wider mask canvas keeps projected boxes outside the original layout
        // frame visible when they move sideways.
        .frame(width: maskWidth, height: maskHeight)
        .mask { contour.fill(.white) }
        .frame(width: width, height: height)
    }

    private var maskWidth: CGFloat { 2 * (abs(shift) + width + depth) }
    private var maskHeight: CGFloat { height + 40 }
    private var contour: Path {
        let halfWidth: CGFloat = width * 0.5
        let halfHeight: CGFloat = height * 0.5
        let halfDepth: CGFloat = depth * 0.5
        let midX: CGFloat = maskWidth * 0.5
        let midY: CGFloat = maskHeight * 0.5
        let shiftVector = Point3(x: shift, y: 0, z: 0)
        let factor = size
        var points: [CGPoint] = []
        for x in [-halfWidth, halfWidth] {
            for y in [-halfHeight, halfHeight] {
                for z in [-halfDepth, halfDepth] {
                    let vertex = Point3(x: x, y: y, z: z)
                    let rotated: Point3 = rotate(vertex)
                    let zoomed: Point3 = rotated * factor
                    let p: Point3 = zoomed + shiftVector
                    let perspective: CGFloat = 1 - p.z / lens
                    let screenX: CGFloat = midX + p.x / perspective
                    let screenY: CGFloat = midY + p.y / perspective
                    points.append(CGPoint(x: screenX, y: screenY))
                }
            }
        }
        points.sort { a, b in
            if a.x == b.x { return a.y < b.y }
            return a.x < b.x
        }
        func halfHull(_ ordered: [CGPoint]) -> [CGPoint] {
            var chain: [CGPoint] = []
            for p in ordered {
                while chain.count > 1 {
                    let a = chain[chain.count - 2], b = chain[chain.count - 1]
                    let cross = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
                    if cross > 0.0001 { break }
                    chain.removeLast()
                }
                chain.append(p)
            }
            return chain
        }
        let hull = Array(halfHull(points).dropLast()) + Array(halfHull(Array(points.reversed())).dropLast())
        guard hull.count >= 3 else { return Path() }
        func toward(_ v: CGPoint, _ other: CGPoint) -> CGPoint {
            let dx = other.x - v.x, dy = other.y - v.y
            let distance = hypot(dx, dy)
            guard distance > 0 else { return v }
            let t = min(4.5, distance * 0.34) / distance
            return CGPoint(x: v.x + t * dx, y: v.y + t * dy)
        }
        return Path { path in
            for i in hull.indices {
                let vertex = hull[i]
                let incoming = toward(vertex, hull[(i + hull.count - 1) % hull.count])
                let outgoing = toward(vertex, hull[(i + 1) % hull.count])
                if i == 0 { path.move(to: incoming) } else { path.addLine(to: incoming) }
                path.addQuadCurve(to: outgoing, control: vertex)
            }
            path.closeSubpath()
        }
    }

    private func surface(_ face: Face) -> Surface {
        let w = width / 2, h = height / 2, d = depth / 2
        let x = Point3(x: 1, y: 0, z: 0), y = Point3(x: 0, y: 1, z: 0), z = Point3(x: 0, y: 0, z: 1)
        switch face {
        case .front: return Surface(origin: Point3(x: -w, y: -h, z: d), u: x, v: y, normal: z, width: width, height: height)
        case .spine: return Surface(origin: Point3(x: -w, y: -h, z: -d), u: z, v: y, normal: x * -1, width: depth, height: height)
        case .right: return Surface(origin: Point3(x: w, y: -h, z: d), u: z * -1, v: y, normal: x, width: depth, height: height)
        case .back: return Surface(origin: Point3(x: w, y: -h, z: -d), u: x * -1, v: y, normal: z * -1, width: width, height: height)
        case .top: return Surface(origin: Point3(x: -w, y: -h, z: -d), u: x, v: z, normal: y * -1, width: width, height: depth)
        case .bottom: return Surface(origin: Point3(x: -w, y: h, z: d), u: x, v: z * -1, normal: y, width: width, height: depth)
        }
    }
    private func rotate(_ p: Point3) -> Point3 {
        let c = cos(angle), s = sin(angle)
        return .init(x: c * p.x + s * p.z, y: p.y, z: -s * p.x + c * p.z)
    }
    private func transform(_ face: Surface) -> ProjectionTransform {
        let origin = rotate(face.origin) * size + Point3(x: shift, y: 0, z: 0)
        let u = rotate(face.u) * size, v = rotate(face.v) * size
        let centeredX = face.width / 2, centeredY = face.height / 2
        let w0 = 1 - origin.z / lens, wu = -u.z / lens, wv = -v.z / lens
        var p = CATransform3DIdentity
        p.m11 = (u.x + wu * centeredX) / w0; p.m12 = (u.y + wu * centeredY) / w0; p.m14 = wu / w0
        p.m21 = (v.x + wv * centeredX) / w0; p.m22 = (v.y + wv * centeredY) / w0; p.m24 = wv / w0
        p.m41 = (origin.x + w0 * centeredX) / w0; p.m42 = (origin.y + w0 * centeredY) / w0
        return ProjectionTransform(p)
    }
    @ViewBuilder private func skin(_ face: Face, _ s: Surface) -> some View {
        let base = FilmCover(film: film).base
        switch face {
        case .front:
            FilmCover(film: film)
                .frame(width: s.width, height: s.height).clipped()
                .border(.white.opacity(0.20), width: 1)
        case .spine:
            LinearGradient(colors: [.black.opacity(0.8), base, base.opacity(0.88)], startPoint: .leading, endPoint: .trailing)
                .overlay {
                    Text(film.title.uppercased()).font(.caption2.weight(.heavy)).lineLimit(1)
                        .frame(width: s.height - 18).rotationEffect(.degrees(90)).foregroundStyle(.white)
                }
                .frame(width: s.width, height: s.height).clipped().border(.white.opacity(0.17), width: 1)
        default:
            base.opacity(face == .top ? 1 : 0.72)
                .frame(width: s.width, height: s.height).border(.white.opacity(0.14), width: 1)
        }
    }
}
