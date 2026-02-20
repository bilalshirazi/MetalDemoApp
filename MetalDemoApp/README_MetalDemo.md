# Metal Demo Overview

This project demonstrates key Metal capabilities with a single SwiftUI screen hosting an `MTKView`:

- Real-time 3D rendering of a lit, rotating cube (vertex + fragment shader)
- Depth testing and 4x MSAA toggle for anti-aliasing
- Compute shader post-process (Sobel edge) applied to the rendered color buffer
- SwiftUI controls for MSAA, compute effect, rotation speed, and live GPU info

## Files
- Shaders.metal: Vertex/fragment shaders and the compute kernel
- Renderer.swift: Metal setup, pipelines, draw loop, mesh, and math
- MetalView.swift: SwiftUI wrapper for MTKView
- RendererSettings.swift: ObservableObject for UI controls
- ContentView.swift: UI that hosts the view and controls

## Try it
- Toggle 4x MSAA on/off to see jaggies disappear.
- Toggle Compute Post-Process to apply edge highlighting.
- Adjust rotation speed to stress test the GPU.

## Ideas to extend
- Add textures and a sampler.
- Add more meshes and instancing.
- Add a second compute pass for bloom or color grading.
- Use indirect command buffers to scale draw calls.
- Add a Metal Performance Shaders (MPS) CNN for ML inference.
