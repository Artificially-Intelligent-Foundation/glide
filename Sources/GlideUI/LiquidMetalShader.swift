public enum LiquidMetalShader {
    public static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct VOut {
        float4 position [[position]];
        float2 uv;
    };

    struct Uniforms {
        float2 resolution;
        float time;
    };

    static inline float hash21(float2 p) {
        p = fract(p * float2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
    }

    static inline float vnoise(float2 p) {
        float2 i = floor(p);
        float2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash21(i);
        float b = hash21(i + float2(1.0, 0.0));
        float c = hash21(i + float2(0.0, 1.0));
        float d = hash21(i + float2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
    }

    static inline float fbm(float2 p) {
        float sum = 0.0;
        float amp = 0.55;
        for (int i = 0; i < 3; ++i) {
            sum += amp * vnoise(p);
            p *= 2.01;
            amp *= 0.5;
        }
        return sum;
    }

    static inline float height(float2 p, float t) {
        float2 q = float2(fbm(p * 0.75 + t * 0.8), fbm(p * 0.75 + 9.0 - t * 0.8));
        float2 r = float2(fbm(p * 1.05 + q * 1.15 + t * 0.5),
                          fbm(p * 1.05 + q * 1.15 + 4.0 - t * 0.6));
        float base = fbm(p * 1.30 + r * 1.35);
        float ridge = 1.0 - abs(fbm(p * 1.95 + r * 1.2) * 2.0 - 1.0);
        return base * 0.90 + ridge * 0.10;
    }

    static inline float3 studio(float3 n) {
        float nx = n.x;
        float ny = n.y;
        float3 col = float3(0.05, 0.055, 0.075);

        col += float3(1.00, 1.00, 1.02) * pow(saturate(ny * 0.5 + 0.5), 3.0) * 1.05;
        col += float3(0.70, 0.82, 1.00) * pow(saturate(-nx * 0.5 + 0.5), 5.0) * 0.85;
        col += float3(1.00, 0.66, 0.88) * pow(saturate( nx * 0.5 + 0.5), 5.0) * 0.70;

        float band = smoothstep(0.05, 0.16, ny) * (1.0 - smoothstep(0.22, 0.38, ny));
        col += float3(1.00, 1.00, 1.00) * band * 2.10;

        float crease = pow(saturate(1.0 - abs(nx) * 2.2), 24.0);
        col += float3(0.95, 0.98, 1.00) * crease * 0.85;

        return col;
    }

    vertex VOut fullscreen_vertex(uint vid [[vertex_id]]) {
        float2 corners[3] = { float2(-1.0, -3.0), float2(-1.0, 1.0), float2(3.0, 1.0) };
        VOut out;
        out.position = float4(corners[vid], 0.0, 1.0);
        out.uv = (corners[vid] * 0.5) + 0.5;
        return out;
    }

    fragment float4 liquid_fragment(VOut in [[stage_in]],
                                    constant Uniforms &u [[buffer(0)]]) {
        float2 uv = in.uv;
        float2 p = (uv - 0.5) * float2(u.resolution.x / max(u.resolution.y, 1.0), 1.0);
        float t = u.time * 0.18;

        float h = height(p, t);
        float e = 0.0040;
        float hx = height(p + float2(e, 0.0), t) - h;
        float hy = height(p + float2(0.0, e), t) - h;
        float3 n = normalize(float3(-hx / e * 0.105, -hy / e * 0.105, 1.0));

        float3 v = float3(0.0, 0.0, 1.0);
        float3 r = reflect(-v, n);
        float fres = pow(1.0 - saturate(dot(n, v)), 2.2);

        float3 irid = 0.5 + 0.5 * cos(6.28318 * (float3(0.0, 0.33, 0.66)
                                                 + fres * 1.30 + h * 0.95 + r.y * 0.35));

        float3 col = studio(n) * (0.55 + 0.75 * irid);

        float3 l1 = normalize(float3(0.35, 0.86, 0.50));
        float3 l2 = normalize(float3(-0.72, 0.26, 0.45));
        col += pow(saturate(dot(r, l1)), 110.0) * 2.8;
        col += pow(saturate(dot(r, l2)), 42.0) * 1.0;
        col += irid * fres * 0.9;

        col *= 1.0 - 0.40 * pow(length(uv - 0.5) * 1.30, 2.0);
        col = col / (col + 1.0);

        float dither = (hash21(uv * u.resolution + u.time) - 0.5) / 255.0;
        return float4(col + dither, 1.0);
    }
    """
}
