//
//  ContentView.swift
//  MetalDemoApp
//
//  Created by Bilal Shirazi on 2026-02-05.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var settings = RendererSettings()

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                MetalView(settings: settings)
                    .ignoresSafeArea()
                
                // Description Overlay
                VStack(alignment: .leading, spacing: 8) {
                    Text(settings.demo.displayName)
                        .font(.title2.bold())
                    Text(settings.demo.description)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
                .frame(maxWidth: 300)
                .background(.ultraThinMaterial)
                .cornerRadius(12)
                .padding()
            }
            
            controls
                .background(.ultraThinMaterial)
        }
    }

    private var controls: some View {
        VStack(spacing: 16) {
            Picker("Demo", selection: $settings.demo) {
                ForEach(DemoMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            
            HStack(spacing: 20) {
                // Shared Speed Control
                VStack(alignment: .leading) {
                    Text("Animation Speed").font(.caption).foregroundStyle(.secondary)
                    Slider(value: $settings.speed, in: 0.1...4.0)
                }
                
                // Demo Specific Toggles
                VStack(alignment: .leading) {
                    Text("Features").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        if settings.demo == .cube {
                            Toggle("MSAA", isOn: $settings.useMSAA).labelsHidden()
                            Text("MSAA").font(.caption)
                            
                            Toggle("Edges", isOn: $settings.useCompute).labelsHidden()
                            Text("Edges").font(.caption)
                        } else if settings.demo == .particles {
                            Toggle("GPU", isOn: $settings.useCompute).labelsHidden()
                            Text("GPU Physics").font(.caption)
                        }
                    }
                }
            }
            
            HStack {
                Text(settings.stats)
                    .font(.system(.caption, design: .monospaced))
                Spacer()
                Text("Metal 3.0 • Hardware Accelerated")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding()
    }
}

