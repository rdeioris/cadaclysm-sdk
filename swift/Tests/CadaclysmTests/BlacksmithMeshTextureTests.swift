// Texture coordinates by projection and vertex colours from an image, at parity with the Python
// reference's test_triangle_mesh_colours_from_an_image: planar uvs over a unit square read a
// 2 x 2 PNG's texels by hand.
@testable import Blacksmith
import Foundation
import XCTest

/// The library's message for what `body` refused, or nil when it did not throw a BuildError.
private func refusal(_ body: () throws -> Void) -> String? {
    do {
        try body()
    } catch let error as BuildError {
        return error.message
    } catch {
        return "not a BuildError: \(error)"
    }
    return nil
}

/// A PNG of `width` x `height` RGB pixels (`rgb` rows top first), deflate-stored so no zlib is
/// needed: the CRC32 and Adler-32 by hand.
private func png(_ width: Int, _ height: Int, _ rgb: [UInt8]) -> [UInt8] {
    func crc(_ bytes: [UInt8]) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        for b in bytes {
            c ^= UInt32(b)
            for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        }
        return c ^ 0xFFFF_FFFF
    }
    func be32(_ v: UInt32) -> [UInt8] { [UInt8(v >> 24), UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)] }
    func chunk(_ kind: String, _ data: [UInt8]) -> [UInt8] {
        let body = Array(kind.utf8) + data
        return be32(UInt32(data.count)) + body + be32(crc(body))
    }
    var raw: [UInt8] = []
    for y in 0..<height {
        raw.append(0)
        raw += rgb[(3 * width * y)..<(3 * width * (y + 1))]
    }
    var a: UInt32 = 1, b: UInt32 = 0
    for byte in raw {
        a = (a + UInt32(byte)) % 65521
        b = (b + a) % 65521
    }
    let n = UInt16(raw.count)
    let zlib: [UInt8] = [0x78, 0x01, 0x01, UInt8(n & 0xFF), UInt8(n >> 8), UInt8(~n & 0xFF), UInt8(~n >> 8)] + raw + be32(b << 16 | a)
    let header = be32(UInt32(width)) + be32(UInt32(height)) + [8, 2, 0, 0, 0]
    return [137, 80, 78, 71, 13, 10, 26, 10] + chunk("IHDR", header) + chunk("IDAT", zlib) + chunk("IEND", [])
}

final class BlacksmithMeshTextureTests: XCTestCase {
    func testTriangleMeshColoursFromAnImage() throws {
        // Top row red, green; bottom row blue, white.
        let quad = png(2, 2, [255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255])
        let sq = try TriangleMesh.plane(.zero, xAxis: SIMD3(1, 0, 0), yAxis: SIMD3(0, 1, 0))
        let uvs = try sq.projectedUvs(.planar)
        let positions = try sq.positions, indices = try sq.indices
        XCTAssertEqual(uvs.count, indices.count)
        for (tri, corners) in zip(indices, uvs) {
            for (v, uv) in [(tri.0, corners.0), (tri.1, corners.1), (tri.2, corners.2)] {
                XCTAssertEqual(uv.x, positions[Int(v)].x, accuracy: 1e-12)
                XCTAssertEqual(uv.y, positions[Int(v)].y, accuracy: 1e-12)
            }
        }
        func want(_ right: Bool, _ upper: Bool) -> SIMD4<Double> {
            switch (right, upper) {
            case (false, false): return SIMD4(0, 0, 1, 1) // blue
            case (true, false): return SIMD4(1, 1, 1, 1) // white
            case (false, true): return SIMD4(1, 0, 0, 1) // red
            case (true, true): return SIMD4(0, 1, 0, 1) // green
            }
        }
        func same(_ got: SIMD4<Double>, _ expected: SIMD4<Double>, _ label: String) {
            let worst = (0..<4).map { Swift.abs(got[$0] - expected[$0]) }.max() ?? 0
            XCTAssertLessThanOrEqual(worst, 1e-9, "\(label): \(got), want \(expected)")
        }
        // Nearest, clamped, v = 0 the bottom row: each corner takes the image's corner texel.
        let got = try sq.vertexColours(quad, uvs: uvs, filter: .nearest, wrap: .clamp)
        XCTAssertEqual(got.count, positions.count)
        for (p, c) in zip(positions, got) { same(c, want(p.x > 0.5, p.y > 0.5), "nearest bottom") }
        // Top origin: the rows swap.
        let top = try sq.vertexColours(quad, uvs: uvs, filter: .nearest, wrap: .clamp, vOrigin: .top)
        for (p, c) in zip(positions, top) { same(c, want(p.x > 0.5, p.y <= 0.5), "nearest top") }
        // One coordinate a vertex: the image's centre blends all four texels equally.
        let centre = try sq.vertexColours(quad, vertexUVs: Array(repeating: SIMD2(0.5, 0.5), count: positions.count))
        for c in centre { same(c, SIMD4(0.5, 0.5, 0.5, 1), "bilinear centre") }
        let ply = String(decoding: try sq.colouredFile(got, "ply-ascii"), as: UTF8.self)
        XCTAssertTrue(ply.contains("property uchar red") && ply.contains(" 0 255 0 255"), ply)
        XCTAssertTrue(String(decoding: try sq.colouredFile(got, "gltf", name: "square"), as: UTF8.self).contains("COLOR_0"))

        let projection = try XCTUnwrap(refusal {
            _ = try sq.projectedUvs(code: 7, origin: .zero, zAxis: SIMD3(0, 0, 1), xAxis: SIMD3(1, 0, 0), size: SIMD3(1, 1, 1))
        })
        XCTAssertTrue(projection.hasPrefix("triangle_mesh_project_uvs: projection 7"), projection)
        let image = try XCTUnwrap(refusal { _ = try sq.vertexColours(Array("not a png".utf8), uvs: uvs) })
        XCTAssertTrue(image.hasPrefix("triangle_mesh_vertex_colours: the image could not be decoded"), image)
        let count = try XCTUnwrap(refusal { _ = try sq.colouredFile([got[0]], "ply") })
        XCTAssertTrue(count.hasPrefix("triangle_mesh_coloured_file: "), count)
    }
}
