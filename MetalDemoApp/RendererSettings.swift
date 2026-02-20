import Combine
import SwiftUI

public enum DemoMode: String, CaseIterable, Identifiable {
    case cube
    case plasma
    case particles
    case raymarch

    public var id: Self { self }

    public var displayName: String {
        switch self {
        case .cube: return "Lit Cube"
        case .plasma: return "Neon Plasma"
        case .particles: return "GPU Galaxy"
        case .raymarch: return "Ray Marching"
        }
    }
    
    public var description: String {
        switch self {
        case .cube:
            return "Classic 3D rendering. Uses a Vertex Buffer for geometry and a Fragment Shader for Blinn-Phong lighting. MSAA handles anti-aliasing."
        case .plasma:
            return "Mathematical pattern generation. Every pixel's color is calculated using overlapping sine waves directly in the Fragment Shader."
        case .particles:
            return "High-performance simulation. 10,000 particles are updated via a Compute Shader (GPGPU) and rendered as point primitives."
        case .raymarch:
            return "Mesh-less 3D rendering. The sphere is defined by a mathematical formula (SDF) and 'marched' by the GPU for every pixel."
        }
    }
}

final class RendererSettings: ObservableObject {
    @Published var useMSAA: Bool = true
    @Published var useCompute: Bool = true
    @Published var speed: Float = 1.0
    @Published var stats: String = ""
    @Published var demo: DemoMode = .cube
}
