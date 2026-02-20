//
//  MetalView.swift
//  MetalDemoApp
//
//  Created by Bilal Shirazi on 2026-02-05.
//

import SwiftUI
import MetalKit
#if os(macOS)
import AppKit

struct MetalView: NSViewRepresentable {
    @ObservedObject var settings: RendererSettings
    
    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1.0)
        view.depthStencilPixelFormat = .depth32Float
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.framebufferOnly = false
        
        let renderer = Renderer(mtkView: view, settings: settings)
        view.delegate = renderer
        context.coordinator.renderer = renderer
        
        return view
    }
    
    func updateNSView(_ nsView: MTKView, context: Context) {
        context.coordinator.renderer?.updateSettings(settings)
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    class Coordinator {
        var renderer: Renderer?
    }
}

#else
import UIKit

struct MetalView: UIViewRepresentable {
    @ObservedObject var settings: RendererSettings
    
    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1.0)
        view.depthStencilPixelFormat = .depth32Float
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.framebufferOnly = false
        
        let renderer = Renderer(mtkView: view, settings: settings)
        view.delegate = renderer
        context.coordinator.renderer = renderer
        
        return view
    }
    
    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.renderer?.updateSettings(settings)
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    class Coordinator {
        var renderer: Renderer?
    }
}
#endif

