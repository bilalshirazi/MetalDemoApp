//
//  Renderer.swift
//  MetalDemoApp
//
//  Created by Bilal Shirazi on 2026-02-05.
//

import Metal
import MetalKit
import simd

struct Particle {
    var position: SIMD3<Float>
    var velocity: SIMD3<Float>
    var color: SIMD4<Float>
    var life: Float
    var seed: Float
}

struct Vertex {
    var position: SIMD3<Float>
    var normal: SIMD3<Float>
}

struct Uniforms {
    var mvp: float4x4
    var model: float4x4
    var lightDir: SIMD3<Float>
}

class Renderer: NSObject, MTKViewDelegate {
    weak var mtkView: MTKView?
    var device: MTLDevice
    var commandQueue: MTLCommandQueue
    var settings: RendererSettings
    
    // Pipeline states
    var cubePipelineState: MTLRenderPipelineState?
    var plasmaPipelineState: MTLRenderPipelineState?
    var particleRenderPipeline: MTLRenderPipelineState?
    var particleComputePipeline: MTLComputePipelineState?
    var raymarchPipelineState: MTLRenderPipelineState?
    var sobelComputePipeline: MTLComputePipelineState?
    
    // Resources
    var cubeVertexBuffer: MTLBuffer?
    var cubeIndexBuffer: MTLBuffer?
    var quadBuffer: MTLBuffer?
    var particleBuffer: MTLBuffer?
    var uniformBuffer: MTLBuffer?
    
    // Depth state
    var depthState: MTLDepthStencilState?
    var particleDepthState: MTLDepthStencilState?
    
    // Timing
    var time: Float = 0
    var lastFrameTime: CFTimeInterval = 0
    
    let particleCount = 10000
    
    init?(mtkView: MTKView, settings: RendererSettings) {
        self.mtkView = mtkView
        self.device = mtkView.device!
        self.commandQueue = self.device.makeCommandQueue()!
        self.settings = settings
        
        super.init()
        
        setupPipelines()
        setupResources()
        setupDepthStates()
    }
    
    func updateSettings(_ settings: RendererSettings) {
        self.settings = settings
    }
    
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    
    func draw(in view: MTKView) {
        let currentTime = CACurrentMediaTime()
        if lastFrameTime == 0 { lastFrameTime = currentTime }
        let deltaTime = Float(currentTime - lastFrameTime)
        lastFrameTime = currentTime
        self.time += deltaTime
        
        // Update stats on main thread
        let fps = 1.0 / max(0.001, deltaTime)
        DispatchQueue.main.async {
            self.settings.stats = String(format: "FPS: %.1f", fps)
        }
        
        guard let drawable = view.currentDrawable else { return }
        let commandBuffer = commandQueue.makeCommandBuffer()!
        
        switch settings.demo {
        case .cube:
            drawCube(view: view, drawable: drawable, commandBuffer: commandBuffer)
        case .plasma:
            drawFullScreenEffect(view: view, drawable: drawable, commandBuffer: commandBuffer, pipeline: plasmaPipelineState)
        case .particles:
            drawParticles(view: view, drawable: drawable, commandBuffer: commandBuffer, deltaTime: deltaTime)
        case .raymarch:
            drawFullScreenEffect(view: view, drawable: drawable, commandBuffer: commandBuffer, pipeline: raymarchPipelineState)
        }
    }
    
    private func setupPipelines() {
        guard let library = device.makeDefaultLibrary() else { return }
        let colorFormat = mtkView?.colorPixelFormat ?? .bgra8Unorm_srgb
        let depthFormat: MTLPixelFormat = .depth32Float
        
        // Cube
        let cubeDesc = MTLRenderPipelineDescriptor()
        cubeDesc.vertexFunction = library.makeFunction(name: "vs_main")
        cubeDesc.fragmentFunction = library.makeFunction(name: "fs_lit")
        cubeDesc.colorAttachments[0].pixelFormat = colorFormat
        cubeDesc.depthAttachmentPixelFormat = depthFormat
        cubePipelineState = try? device.makeRenderPipelineState(descriptor: cubeDesc)
        
        // Particles
        let partDesc = MTLRenderPipelineDescriptor()
        partDesc.vertexFunction = library.makeFunction(name: "vs_particles")
        partDesc.fragmentFunction = library.makeFunction(name: "fs_particles")
        partDesc.colorAttachments[0].pixelFormat = colorFormat
        partDesc.depthAttachmentPixelFormat = depthFormat
        partDesc.colorAttachments[0].isBlendingEnabled = true
        partDesc.colorAttachments[0].rgbBlendOperation = .add
        partDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        partDesc.colorAttachments[0].destinationRGBBlendFactor = .one
        particleRenderPipeline = try? device.makeRenderPipelineState(descriptor: partDesc)
        
        if let kernel = library.makeFunction(name: "update_particles") {
            particleComputePipeline = try? device.makeComputePipelineState(function: kernel)
        }
        
        // Quad Effects
        let vsQuad = library.makeFunction(name: "vs_quad")
        
        let plasmaDesc = MTLRenderPipelineDescriptor()
        plasmaDesc.vertexFunction = vsQuad
        plasmaDesc.fragmentFunction = library.makeFunction(name: "fs_plasma")
        plasmaDesc.colorAttachments[0].pixelFormat = colorFormat
        plasmaDesc.depthAttachmentPixelFormat = depthFormat
        plasmaPipelineState = try? device.makeRenderPipelineState(descriptor: plasmaDesc)
        
        let rayDesc = MTLRenderPipelineDescriptor()
        rayDesc.vertexFunction = vsQuad
        rayDesc.fragmentFunction = library.makeFunction(name: "fs_raymarch")
        rayDesc.colorAttachments[0].pixelFormat = colorFormat
        rayDesc.depthAttachmentPixelFormat = depthFormat
        raymarchPipelineState = try? device.makeRenderPipelineState(descriptor: rayDesc)
        
        if let sobel = library.makeFunction(name: "sobel_edge") {
            sobelComputePipeline = try? device.makeComputePipelineState(function: sobel)
        }
    }
    
    private func setupResources() {
        // Cube Data
        let v: [Vertex] = [
            Vertex(position: [-1,-1, 1], normal: [0,0,1]), Vertex(position: [ 1,-1, 1], normal: [0,0,1]),
            Vertex(position: [ 1, 1, 1], normal: [0,0,1]), Vertex(position: [-1, 1, 1], normal: [0,0,1]),
            Vertex(position: [-1,-1,-1], normal: [0,0,-1]), Vertex(position: [-1, 1,-1], normal: [0,0,-1]),
            Vertex(position: [ 1, 1,-1], normal: [0,0,-1]), Vertex(position: [ 1,-1,-1], normal: [0,0,-1]),
            Vertex(position: [-1, 1,-1], normal: [0,1,0]), Vertex(position: [-1, 1, 1], normal: [0,1,0]),
            Vertex(position: [ 1, 1, 1], normal: [0,1,0]), Vertex(position: [ 1, 1,-1], normal: [0,1,0]),
            Vertex(position: [-1,-1,-1], normal: [0,-1,0]), Vertex(position: [ 1,-1,-1], normal: [0,-1,0]),
            Vertex(position: [ 1,-1, 1], normal: [0,-1,0]), Vertex(position: [-1,-1, 1], normal: [0,-1,0]),
            Vertex(position: [ 1,-1,-1], normal: [1,0,0]), Vertex(position: [ 1, 1,-1], normal: [1,0,0]),
            Vertex(position: [ 1, 1, 1], normal: [1,0,0]), Vertex(position: [ 1,-1, 1], normal: [1,0,0]),
            Vertex(position: [-1,-1,-1], normal: [-1,0,0]), Vertex(position: [-1,-1, 1], normal: [-1,0,0]),
            Vertex(position: [-1, 1, 1], normal: [-1,0,0]), Vertex(position: [-1, 1,-1], normal: [-1,0,0])
        ]
        let indices: [UInt16] = [
            0,1,2,0,2,3, 4,5,6,4,6,7, 8,9,10,8,10,11, 12,13,14,12,14,15, 16,17,18,16,18,19, 20,21,22,20,22,23
        ]
        cubeVertexBuffer = device.makeBuffer(bytes: v, length: v.count * MemoryLayout<Vertex>.stride, options: [])
        cubeIndexBuffer = device.makeBuffer(bytes: indices, length: indices.count * 2, options: [])
        
        let quad: [Float] = [-1,-1,0,0,1, 1,-1,0,1,1, -1,1,0,0,0, -1,1,0,0,0, 1,-1,0,1,1, 1,1,0,1,0]
        quadBuffer = device.makeBuffer(bytes: quad, length: quad.count * 4, options: [])
        
        let particles = (0..<particleCount).map { i in
            let angle = Float(i) / Float(particleCount) * 2 * .pi
            let r = Float.random(in: 1.0...3.0)
            return Particle(position: [cos(angle)*r, Float.random(in: -0.2...0.2), sin(angle)*r], 
                            velocity: [0,0,0], color: [0.2, 0.6, 1.0, 1.0], life: 1, seed: Float.random(in: 0...100))
        }
        particleBuffer = device.makeBuffer(bytes: particles, length: particles.count * MemoryLayout<Particle>.stride, options: [])
        uniformBuffer = device.makeBuffer(length: 1024, options: [])
    }
    
    private func setupDepthStates() {
        let desc = MTLDepthStencilDescriptor()
        desc.depthCompareFunction = .less
        desc.isDepthWriteEnabled = true
        depthState = device.makeDepthStencilState(descriptor: desc)
        
        let pDesc = MTLDepthStencilDescriptor()
        pDesc.depthCompareFunction = .always
        pDesc.isDepthWriteEnabled = false
        particleDepthState = device.makeDepthStencilState(descriptor: pDesc)
    }
    
    private func drawCube(view: MTKView, drawable: CAMetalDrawable, commandBuffer: MTLCommandBuffer) {
        guard let pipeline = cubePipelineState, let rpd = view.currentRenderPassDescriptor else { return }
        
        let angle = self.time * settings.speed 
        let model = float4x4(rotationY: angle) * float4x4(rotationX: angle * 0.7)
        let aspect = Float(view.drawableSize.width / view.drawableSize.height)
        let projection = float4x4(perspectiveFovY: 45 * .pi / 180, aspect: aspect, nearZ: 0.1, farZ: 100)
        let mvp = projection * float4x4(translation: [0, 0, -6]) * model
        
        var uniforms = Uniforms(mvp: mvp, model: model, lightDir: [0.5, 0.7, -0.3])
        memcpy(uniformBuffer?.contents(), &uniforms, MemoryLayout<Uniforms>.size)
        
        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: rpd)!
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depthState)
        encoder.setVertexBuffer(cubeVertexBuffer, offset: 0, index: 0)
        encoder.setVertexBuffer(uniformBuffer, offset: 0, index: 1)
        encoder.setFragmentBuffer(uniformBuffer, offset: 0, index: 0)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: 36, indexType: .uint16, indexBuffer: cubeIndexBuffer!, indexBufferOffset: 0)
        encoder.endEncoding()
        
        if settings.useCompute {
            applyPostProcess(commandBuffer: commandBuffer, sourceTexture: drawable.texture, destinationTexture: drawable.texture)
        }
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
    
    private func drawParticles(view: MTKView, drawable: CAMetalDrawable, commandBuffer: MTLCommandBuffer, deltaTime: Float) {
        guard let renderPSO = particleRenderPipeline, let rpd = view.currentRenderPassDescriptor else { return }
        
        if settings.useCompute, let computePSO = particleComputePipeline {
            let ce = commandBuffer.makeComputeCommandEncoder()!
            ce.setComputePipelineState(computePSO)
            ce.setBuffer(particleBuffer, offset: 0, index: 0)
            var t = self.time * settings.speed; var dt = deltaTime
            ce.setBytes(&t, length: 4, index: 1)
            ce.setBytes(&dt, length: 4, index: 2)
            ce.dispatchThreads(MTLSize(width: particleCount, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: computePSO.threadExecutionWidth, height: 1, depth: 1))
            ce.endEncoding()
        } else {
            updateParticlesCPU(deltaTime: deltaTime)
        }
        
        let aspect = Float(view.drawableSize.width / view.drawableSize.height)
        var vp = float4x4(perspectiveFovY: 45 * .pi / 180, aspect: aspect, nearZ: 0.1, farZ: 100) * float4x4(translation: [0, 0, -8])
        
        let re = commandBuffer.makeRenderCommandEncoder(descriptor: rpd)!
        re.setRenderPipelineState(renderPSO)
        re.setDepthStencilState(particleDepthState)
        re.setVertexBuffer(particleBuffer, offset: 0, index: 0)
        re.setVertexBytes(&vp, length: 64, index: 1)
        re.drawPrimitives(type: .point, vertexStart: 0, vertexCount: particleCount)
        re.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
    
    private func drawFullScreenEffect(view: MTKView, drawable: CAMetalDrawable, commandBuffer: MTLCommandBuffer, pipeline: MTLRenderPipelineState?) {
        guard let pipeline = pipeline, let rpd = view.currentRenderPassDescriptor else { return }
        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: rpd)!
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(particleDepthState) 
        encoder.setVertexBuffer(quadBuffer, offset: 0, index: 0)
        var t = self.time * settings.speed
        var res = SIMD2<Float>(Float(view.drawableSize.width), Float(view.drawableSize.height))
        encoder.setFragmentBytes(&t, length: 4, index: 0)
        encoder.setFragmentBytes(&res, length: 8, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
    
    private func updateParticlesCPU(deltaTime: Float) {
        guard let buffer = particleBuffer else { return }
        let p = buffer.contents().bindMemory(to: Particle.self, capacity: particleCount)
        for i in 0..<particleCount {
            let speed = (0.5 + p[i].seed * 0.01) * settings.speed
            let angle = self.time * speed
            let r = 2.0 + sin(self.time * 0.5 + p[i].seed)
            p[i].position = [cos(angle)*r, sin(self.time + p[i].seed)*0.5, sin(angle)*r]
        }
    }
    
    private func applyPostProcess(commandBuffer: MTLCommandBuffer, sourceTexture: MTLTexture, destinationTexture: MTLTexture) {
        guard let pso = sobelComputePipeline else { return }
        let ce = commandBuffer.makeComputeCommandEncoder()!
        ce.setComputePipelineState(pso)
        ce.setTexture(sourceTexture, index: 0)
        ce.setTexture(destinationTexture, index: 1)
        let w = pso.threadExecutionWidth, h = pso.maxTotalThreadsPerThreadgroup / w
        ce.dispatchThreadgroups(MTLSize(width: (sourceTexture.width+w-1)/w, height: (sourceTexture.height+h-1)/h, depth: 1), threadsPerThreadgroup: MTLSize(width: w, height: h, depth: 1))
        ce.endEncoding()
    }
}

// MARK: - SIMD Helpers
extension float4x4 {
    init(rotationY angle: Float) {
        let c = cos(angle), s = sin(angle)
        self.init([ [c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1] ])
    }
    init(rotationX angle: Float) {
        let c = cos(angle), s = sin(angle)
        self.init([ [1, 0, 0, 0], [0, c, -s, 0], [0, s, c, 0], [0, 0, 0, 1] ])
    }
    init(translation t: SIMD3<Float>) {
        self.init([ [1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [t.x, t.y, t.z, 1] ])
    }
    init(perspectiveFovY fov: Float, aspect: Float, nearZ: Float, farZ: Float) {
        let y = 1 / tan(fov * 0.5), x = y / aspect, z = farZ / (nearZ - farZ)
        self.init([ [x, 0, 0, 0], [0, y, 0, 0], [0, 0, z, -1], [0, 0, z * nearZ, 0] ])
    }
}
