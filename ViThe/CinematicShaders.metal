#include <metal_stdlib>
using namespace metal;

struct VSOut {
    float4 position [[position]];
    float2 uv;
};

vertex VSOut cinematicVertex(uint vid [[vertex_id]]) {
    float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
    float2 uv[3]  = { float2(0.0, 0.0), float2(2.0, 0.0), float2(0.0, 2.0) };
    VSOut o;
    o.position = float4(pos[vid], 0.0, 1.0);
    o.uv = uv[vid];
    return o;
}

float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise2(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1,0));
    float c = hash21(i + float2(0,1));
    float d = hash21(i + float2(1,1));
    return mix(mix(a,b,f.x), mix(c,d,f.x), f.y);
}

float fbm(float2 p) {
    float s = 0.0;
    float a = 0.5;
    for (int i=0; i<5; i++) {
        s += a * noise2(p);
        p = p * 2.03 + float2(17.7, 9.2);
        a *= 0.5;
    }
    return s;
}

float3 palette(float t, float3 a, float3 b, float3 c, float3 d) {
    return a + b*cos(6.28318*(c*t+d));
}

fragment float4 cinematicFragment(VSOut in [[stage_in]],
                                  constant float &time [[buffer(0)]],
                                  constant uint &theme [[buffer(1)]],
                                  constant float2 &resolution [[buffer(2)]]) {
    float2 uv = in.uv;
    float aspect = max(resolution.x / max(resolution.y, 1.0), 0.1);
    float2 p = uv;
    p.x *= aspect;
    float t = time;

    float alpha = 0.0;
    float3 color = float3(0.0);

    if (theme == 1u) { // fire / coral
        float2 q = float2(p.x * 2.6, (1.0 - uv.y) * 3.2);
        float n = fbm(q + float2(sin(t*0.45)*0.25, -t*0.62));
        float flame = smoothstep(0.18, 0.88, n + pow(max(1.0-uv.y,0.0), 2.0)*0.72);
        float core = smoothstep(0.52, 1.0, flame);
        color = mix(float3(0.75,0.05,0.01), float3(1.0,0.48,0.04), flame);
        color = mix(color, float3(1.0,0.92,0.45), core*0.72);
        alpha = flame * 0.34;
    } else if (theme == 2u) { // ice / arctic
        float wave = sin((p.x*5.4 + t*0.30) + sin(uv.y*10.0 - t*0.22))*0.5+0.5;
        float crack = abs(sin((p.x+p.y)*13.0 + fbm(p*3.0+t*0.06)*5.0));
        float mist = fbm(p*2.5 + float2(t*0.03,-t*0.02));
        float glow = smoothstep(0.38,0.9,wave*0.58 + (1.0-crack)*0.24 + mist*0.36);
        color = mix(float3(0.20,0.60,0.95), float3(0.82,0.99,1.0), glow);
        alpha = glow * 0.24;
    } else if (theme == 3u) { // forest / emerald
        float2 q = p*2.2;
        float canopy = fbm(q + float2(t*0.018,0));
        float rays = max(0.0, sin((p.x*6.0) + t*0.11 + canopy*2.0));
        rays = pow(rays, 5.0) * smoothstep(0.95,0.18,uv.y);
        float mist = fbm(p*2.7 + float2(0,t*0.025));
        color = mix(float3(0.01,0.16,0.10), float3(0.18,0.78,0.42), canopy);
        color += float3(0.95,0.78,0.32) * rays * 0.60;
        alpha = 0.11 + mist*0.10 + rays*0.12;
    } else if (theme == 4u) { // liquid / glass mint
        float a = sin(p.x*10.0 + sin(p.y*8.0+t*0.35));
        float b = sin(p.y*12.0 + sin(p.x*7.0-t*0.28));
        float caustic = pow(max(0.0, (a+b)*0.5+0.45), 3.0);
        float n = fbm(p*2.1 + float2(t*0.025,-t*0.018));
        color = float3(0.24,0.90,0.78)*caustic + float3(0.72,1.0,0.94)*n*0.12;
        alpha = 0.10 + caustic*0.20 + n*0.04;
    } else if (theme == 5u) { // midnight / graphite
        float band = sin(p.x*3.3 + sin(p.y*4.2 + t*0.19)*1.7 + t*0.15);
        float aurora = pow(smoothstep(0.10,0.95, band*0.5+0.5), 3.0) * smoothstep(1.0,0.12,uv.y);
        float n = fbm(p*1.8 + float2(t*0.015,0));
        color = palette(n+aurora, float3(0.08,0.18,0.20), float3(0.07,0.22,0.26), float3(1.0), float3(0.45,0.62,0.72));
        color += float3(0.05,0.85,0.95)*aurora*0.52;
        alpha = 0.08 + aurora*0.22;
    } else { // pearl / rose / lavender / champagne
        float n = fbm(p*2.0 + float2(t*0.02,-t*0.015));
        float halo = 1.0 - smoothstep(0.0,0.8,length(uv-float2(0.72+0.08*sin(t*0.11),0.24+0.05*cos(t*0.09))));
        color = float3(0.95,0.78,0.92)*n*0.20 + float3(1.0,0.92,0.70)*halo*0.18;
        alpha = 0.05 + n*0.08 + halo*0.08;
    }

    return float4(color, clamp(alpha, 0.0, 0.42));
}
