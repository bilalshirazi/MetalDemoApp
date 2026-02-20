#include <metal_stdlib>
using namespace metal;

// Shared data structures that mirror Swift-side structs
struct Vertex {
    float3 position;
    float3 normal;
};

struct Particle {
    float3 position;
    float3 velocity;
    float4 color;
    float life;
    float seed;
    float2 _pad; // padding to 16-byte align
};

struct Uniforms {
    float4x4 mvp;
    float4x4 model;
    float3 lightDir;
    float pad;
};

// MARK: - Boids Simulation
struct Boid {
    float2 position;
    float2 velocity;
};

kernel void update_boids(device Boid *boids [[buffer(0)]],
                         constant float &time [[buffer(1)]],
                         constant float &speed [[buffer(2)]],
                         constant float2 &res [[buffer(3)]],
                         uint gid [[thread_position_in_grid]]) {
    Boid b = boids[gid];
    float2 pos = b.position;
    float2 vel = b.velocity;
    
    float2 separation = float2(0);
    float2 alignment = float2(0);
    float2 cohesion = float2(0);
    int neighbors = 0;
    
    float visualRange = 60.0;
    float minDistance = 20.0;
    
    // N^2 simulation - The GPU handles this parallel loop across 10,000 items
    for (uint i = 0; i < 4096; i++) { // Capped for performance demo
        if (i == gid) continue;
        float d = distance(pos, boids[i].position);
        if (d < visualRange) {
            alignment += boids[i].velocity;
            cohesion += boids[i].position;
            neighbors++;
        }
        if (d < minDistance) {
            separation += (pos - boids[i].position);
        }
    }
    
    if (neighbors > 0) {
        alignment = (alignment / neighbors - vel) * 0.05;
        cohesion = (cohesion / neighbors - pos) * 0.005;
    }
    
    vel += (alignment + cohesion + separation * 0.05);
    
    // Screen boundary check
    float margin = 50.0;
    float turnFactor = 0.5;
    if (pos.x < margin) vel.x += turnFactor;
    if (pos.x > res.x - margin) vel.x -= turnFactor;
    if (pos.y < margin) vel.y += turnFactor;
    if (pos.y > res.y - margin) vel.y -= turnFactor;
    
    // Limit speed
    float s = length(vel);
    float maxS = 5.0 * speed;
    if (s > maxS) vel = (vel / s) * maxS;
    
    boids[gid].position += vel;
    boids[gid].velocity = vel;
}

struct BoidOut {
    float4 position [[position]];
    float4 color;
};

vertex BoidOut vs_boids(device const Boid *boids [[buffer(0)]],
                       constant float2 &res [[buffer(1)]],
                       uint vid [[vertex_id]],
                       uint iid [[instance_id]]) {
    BoidOut out;
    Boid b = boids[iid];
    
    // Triangle shape oriented towards velocity
    float2 v = normalize(b.velocity);
    float2 n = float2(-v.y, v.x);
    float2 modelPos;
    if (vid == 0) modelPos = v * 12.0; // Tip
    else if (vid == 1) modelPos = -v * 6.0 + n * 4.0; // Left back
    else modelPos = -v * 6.0 - n * 4.0; // Right back
    
    float2 worldPos = b.position + modelPos;
    float2 ndc = (worldPos / res) * 2.0 - 1.0;
    
    out.position = float4(ndc, 0.0, 1.0);
    out.color = float4(0.3, 0.7, 1.0, 1.0);
    return out;
}

fragment float4 fs_boids(BoidOut in [[stage_in]]) {
    return float4(in.color);
}

// MARK: - Cube Shaders (vs_main, fs_lit)
struct VSOut {
    float4 position [[position]];
    float3 normal;
};

vertex VSOut vs_main(device const Vertex *vertices [[buffer(0)]],
                     constant Uniforms &u [[buffer(1)]],
                     uint vid [[vertex_id]]) {
    VSOut out;
    Vertex v = vertices[vid];
    out.position = u.mvp * float4(v.position, 1.0);
    // transform normal by model matrix (ignore non-uniform scale for simplicity)
    float3 normal = (u.model * float4(v.normal, 0.0)).xyz;
    out.normal = normalize(normal);
    return out;
}

fragment float4 fs_lit(VSOut in [[stage_in]],
                      constant Uniforms &u [[buffer(0)]]) {
    float3 n = normalize(in.normal);
    float3 light = normalize(u.lightDir);
    float diff = max(dot(n, light), 0.0);
    float3 viewColor = float3(0.8, 0.6, 0.4);
    float3 ambient = 0.1 * viewColor;
    float3 color = ambient + diff * viewColor;
    return float4(color, 1.0);
}

// MARK: - Particles (compute + render)
kernel void update_particles(device Particle *particles [[buffer(0)]],
                             constant float &time [[buffer(1)]],
                             constant float &dt [[buffer(2)]],
                             uint gid [[thread_position_in_grid]]) {
    // simple orbital motion similar to CPU fallback
    Particle p = particles[gid];
    float speed = (0.5 + p.seed * 0.01) * 1.0; // `speed` parameter is not passed here; we follow CPU behavior approximated
    float angle = time * speed;
    float r = 2.0 + sin(time * 0.5 + p.seed);
    p.position = float3(cos(angle)*r, sin(time + p.seed)*0.5, sin(angle)*r);
    particles[gid] = p;
}

struct POut {
    float4 position [[position]];
    float4 color;
    float pointSize [[point_size]];
};

vertex POut vs_particles(device const Particle *particles [[buffer(0)]],
                         constant float4x4 &vp [[buffer(1)]],
                         uint vid [[vertex_id]]) {
    POut out;
    Particle p = particles[vid];
    out.position = vp * float4(p.position, 1.0);
    out.color = p.color;
    out.pointSize = 4.0;
    return out;
}

fragment float4 fs_particles(POut in [[stage_in]]) {
    return float4(in.color);
}

// MARK: - Fullscreen Quad + Effects
struct QuadIn {
    float4 position [[position]];
    float2 uv;
};

vertex QuadIn vs_quad(device const float *verts [[buffer(0)]],
                      uint vid [[vertex_id]]) {
    QuadIn out;
    const uint stride = 5; // x,y,z,u,v
    uint base = vid * stride;
    float x = verts[base + 0];
    float y = verts[base + 1];
    float z = verts[base + 2];
    float u = verts[base + 3];
    float v = verts[base + 4];
    out.position = float4(x, y, z, 1.0);
    out.uv = float2(u, v);
    return out;
}

fragment float4 fs_plasma(QuadIn in [[stage_in]], constant float &time [[buffer(0)]], constant float2 &res [[buffer(1)]]) {
    float2 p = in.uv * res.xy / min(res.x, res.y);
    float colorFactor = sin(p.x * 3.0 + time) + sin(p.y * 5.0 - time * 0.8) + sin((p.x+p.y) * 4.0 + time * 0.5);
    float3 col = 0.5 + 0.5 * float3(sin(colorFactor), sin(colorFactor+2.0), sin(colorFactor+4.0));
    return float4(col, 1.0);
}

// Basic raymarch shader for a single sphere
float sdSphere(float3 p, float r) { return length(p) - r; }

float3 estimateNormal(float3 p) {
    float eps = 0.001;
    float3 ex = float3(eps,0,0);
    float3 ey = float3(0,eps,0);
    float3 ez = float3(0,0,eps);
    return normalize(float3(sdSphere(p+ex,1.0)-sdSphere(p-ex,1.0), sdSphere(p+ey,1.0)-sdSphere(p-ey,1.0), sdSphere(p+ez,1.0)-sdSphere(p-ez,1.0)));
}

fragment float4 fs_raymarch(QuadIn in [[stage_in]], constant float &time [[buffer(0)]], constant float2 &res [[buffer(1)]]) {
    // map uv to -1..1
    float2 uv = in.uv * 2.0 - 1.0;
    uv.x *= res.x / res.y;
    float3 ro = float3(0,0,-3);
    float3 rd = normalize(float3(uv, 1.5));
    float total = 0.0;
    float3 p;
    for (int i=0; i<60; i++) {
        p = ro + rd * total;
        float d = sdSphere(p, 1.0);
        if (d < 0.001) break;
        total += d;
        if (total > 50.0) break;
    }
    float3 color = float3(0.0);
    if (length(p - ro) <= 50.0) {
        float3 n = estimateNormal(p);
        float3 light = normalize(float3(0.5, 0.7, -0.3));
        float diff = max(dot(n, light), 0.0);
        color = float3(0.4, 0.7, 1.0) * diff;
    }
    return float4(color, 1.0);
}

// MARK: - Sobel Edge Compute
kernel void sobel_edge(texture2d<float, access::read> inTex [[texture(0)]],
                       texture2d<float, access::write> outTex [[texture(1)]],
                       uint2 gid [[thread_position_in_grid]]) {
    uint width = inTex.get_width();
    uint height = inTex.get_height();
    if (gid.x >= width || gid.y >= height) return;

    auto readPixel = [&](int2 p) -> float {
        int2 clamped = int2(clamp(p.x, 0, int(width-1)), clamp(p.y, 0, int(height-1)));
        return inTex.read(uint2(clamped)).g; // luminance approx using green channel
    };

    int2 c = int2(gid);
    float gx = -1*readPixel(c + int2(-1,-1)) + 1*readPixel(c + int2(1,-1))
             -2*readPixel(c + int2(-1,0))  + 2*readPixel(c + int2(1,0))
             -1*readPixel(c + int2(-1,1))  + 1*readPixel(c + int2(1,1));
    float gy = -1*readPixel(c + int2(-1,-1)) -2*readPixel(c + int2(0,-1)) -1*readPixel(c + int2(1,-1))
             +1*readPixel(c + int2(-1,1))  +2*readPixel(c + int2(0,1))  +1*readPixel(c + int2(1,1));
    float mag = sqrt(gx*gx + gy*gy);
    outTex.write(float4(mag, mag, mag, 1.0), gid);
}

// ... rest of the existing shaders (vs_main, fs_lit, etc.) ...
