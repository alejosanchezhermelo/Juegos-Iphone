import SceneKit
import UIKit

/// Junta las mallas estáticas de un árbol de nodos en una geometría por material
/// (con las transformaciones ya aplicadas). Reemplaza a `flattenedClone()`.
/// Lo que no se puede leer (formatos raros) se copia tal cual.
enum MeshMerge {
    private struct Bucket {
        var material: SCNMaterial
        var pos: [Float] = []
        var nor: [Float] = []
        var uv: [Float] = []
        var idx: [UInt32] = []
    }

    static func merge(_ root: SCNNode, castsShadow: Bool = true) -> SCNNode {
        var buckets: [ObjectIdentifier: Bucket] = [:]
        var order: [ObjectIdentifier] = []
        let out = SCNNode()
        let fallbackMaterial = SCNMaterial()

        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry, !n.isHidden else { return }
            let m = n.simdConvertTransform(matrix_identity_float4x4, to: root)
            guard let vs = g.sources(for: .vertex).first, let verts = read(vs), vs.componentsPerVector >= 3,
                  supported(g) else {
                let c = n.clone()
                for ch in c.childNodes { ch.removeFromParentNode() }
                c.simdTransform = m
                out.addChildNode(c)
                return
            }
            let vc = vs.componentsPerVector
            let count = vs.vectorCount
            // Las primitivas paramétricas (SCNBox, SCNCylinder…) entregan los vértices de su plantilla,
            // no los de su tamaño real: se llevan a su caja envolvente real.
            var fixScale = SIMD3<Float>(1, 1, 1), fixOffset = SIMD3<Float>(0, 0, 0)
            if type(of: g) != SCNGeometry.self, count > 0 {
                var lo = SIMD3<Float>(repeating: .greatestFiniteMagnitude), hi = -lo
                for i in 0..<count {
                    let v = SIMD3(verts[i * vc], verts[i * vc + 1], verts[i * vc + 2])
                    lo = simd_min(lo, v)
                    hi = simd_max(hi, v)
                }
                let (bmin, bmax) = g.boundingBox
                let glo = SIMD3<Float>(Float(bmin.x), Float(bmin.y), Float(bmin.z))
                let ghi = SIMD3<Float>(Float(bmax.x), Float(bmax.y), Float(bmax.z))
                for a in 0..<3 {
                    let ss = hi[a] - lo[a], gs = ghi[a] - glo[a]
                    if ss > 1e-5 && gs > 1e-5 {
                        fixScale[a] = gs / ss
                        fixOffset[a] = glo[a] - lo[a] * fixScale[a]
                    }
                }
            }
            let ns = g.sources(for: .normal).first
            let normals = ns.flatMap { read($0) }
            let nc = ns?.componentsPerVector ?? 3
            let ts = g.sources(for: .texcoord).first
            let uvs = ts.flatMap { read($0) }
            let tc = ts?.componentsPerVector ?? 2
            let nm = simd_float3x3(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z),
                                   SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
                                   SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))
            let mats = g.materials
            for (e, el) in g.elements.enumerated() {
                let mat = mats.isEmpty ? fallbackMaterial : mats[e % mats.count]
                let key = ObjectIdentifier(mat)
                if buckets[key] == nil {
                    buckets[key] = Bucket(material: mat)
                    order.append(key)
                }
                guard let tris = triangles(el) else { continue }
                var b = buckets.removeValue(forKey: key) ?? Bucket(material: mat)
                let base = UInt32(b.pos.count / 3)
                b.pos.reserveCapacity(b.pos.count + count * 3)
                for i in 0..<count {
                    let lv = SIMD3(verts[i * vc], verts[i * vc + 1], verts[i * vc + 2]) * fixScale + fixOffset
                    let p = m * SIMD4<Float>(lv.x, lv.y, lv.z, 1)
                    b.pos.append(p.x); b.pos.append(p.y); b.pos.append(p.z)
                    if let nn = normals, nn.count >= (i + 1) * nc {
                        var q = nm * (SIMD3(nn[i * nc], nn[i * nc + 1], nn[i * nc + 2]) / fixScale)
                        let l = simd_length(q)
                        q = l > 1e-6 ? q / l : SIMD3(0, 1, 0)
                        b.nor.append(q.x); b.nor.append(q.y); b.nor.append(q.z)
                    } else {
                        b.nor.append(0); b.nor.append(1); b.nor.append(0)
                    }
                    if let tt = uvs, tt.count >= (i + 1) * tc, tc >= 2 {
                        b.uv.append(tt[i * tc]); b.uv.append(tt[i * tc + 1])
                    } else {
                        b.uv.append(0); b.uv.append(0)
                    }
                }
                for t in tris where Int(t) < count { b.idx.append(base + t) }
                buckets[key] = b
            }
        }

        for key in order {
            guard let b = buckets[key], !b.idx.isEmpty else { continue }
            let geo = SCNGeometry(sources: [source(b.pos, .vertex, 3), source(b.nor, .normal, 3), source(b.uv, .texcoord, 2)],
                                  elements: [SCNGeometryElement(indices: b.idx, primitiveType: .triangles)])
            geo.materials = [b.material]
            let n = SCNNode(geometry: geo)
            n.castsShadow = castsShadow
            out.addChildNode(n)
        }
        return out
    }

    private static func supported(_ g: SCNGeometry) -> Bool {
        for el in g.elements where el.primitiveType != .triangles && el.primitiveType != .triangleStrip {
            return false
        }
        return !g.elements.isEmpty
    }

    static func source(_ a: [Float], _ semantic: SCNGeometrySource.Semantic, _ comps: Int) -> SCNGeometrySource {
        let data = a.withUnsafeBufferPointer { Data(buffer: $0) }
        return SCNGeometrySource(data: data, semantic: semantic, vectorCount: a.count / comps,
                                 usesFloatComponents: true, componentsPerVector: comps,
                                 bytesPerComponent: MemoryLayout<Float>.size, dataOffset: 0,
                                 dataStride: MemoryLayout<Float>.size * comps)
    }

    private static func read(_ s: SCNGeometrySource) -> [Float]? {
        guard s.usesFloatComponents, s.bytesPerComponent == 4 else { return nil }
        let comps = s.componentsPerVector
        let count = s.vectorCount
        let stride = s.dataStride == 0 ? comps * 4 : s.dataStride
        let offset = s.dataOffset
        var out = [Float](repeating: 0, count: count * comps)
        let ok: Bool = s.data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Bool in
            guard count == 0 || offset + (count - 1) * stride + comps * 4 <= raw.count else { return false }
            for i in 0..<count {
                let base = offset + i * stride
                for c in 0..<comps {
                    out[i * comps + c] = raw.loadUnaligned(fromByteOffset: base + c * 4, as: Float.self)
                }
            }
            return true
        }
        return ok ? out : nil
    }

    private static func triangles(_ el: SCNGeometryElement) -> [UInt32]? {
        let bpi = el.bytesPerIndex
        let n: Int
        switch el.primitiveType {
        case .triangles: n = el.primitiveCount * 3
        case .triangleStrip: n = el.primitiveCount + 2
        default: return nil
        }
        var raw = [UInt32](repeating: 0, count: n)
        let ok: Bool = el.data.withUnsafeBytes { (buf: UnsafeRawBufferPointer) -> Bool in
            guard n * bpi <= buf.count else { return false }
            for i in 0..<n {
                switch bpi {
                case 1: raw[i] = UInt32(buf[i])
                case 2: raw[i] = UInt32(buf.loadUnaligned(fromByteOffset: i * 2, as: UInt16.self))
                default: raw[i] = buf.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self)
                }
            }
            return true
        }
        guard ok else { return nil }
        if el.primitiveType == .triangles { return raw }
        var out: [UInt32] = []
        out.reserveCapacity(el.primitiveCount * 3)
        for i in 0..<el.primitiveCount {
            let a = raw[i], b = raw[i + 1], c = raw[i + 2]
            if a == b || b == c || a == c { continue }
            if i % 2 == 0 { out += [a, b, c] } else { out += [b, a, c] }
        }
        return out
    }
}
