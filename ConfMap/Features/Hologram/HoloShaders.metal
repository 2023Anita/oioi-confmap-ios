// OiOi ConfMap · SwiftUI Metal shader for the hologram card title (iOS 17+ .layerEffect).
// Applied only to the title Text (pure SwiftUI content) — never to views containing materials,
// Liquid Glass or UIKit-backed views, which layer effects cannot rasterize.
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// RGB split along x. `amount` in points (0 = off). Alpha keeps the union so fringes show.
[[ stitchable ]] half4 holoChromatic(float2 position, SwiftUI::Layer layer, float amount, float time) {
    float wobble = sin(position.y * 0.09 + time * 9.0) * 0.35 + 1.0;
    float2 off = float2(amount * wobble, 0.0);
    half4 c = layer.sample(position);
    half4 r = layer.sample(position + off);
    half4 b = layer.sample(position - off);
    half a = max(c.a, max(r.a, b.a));
    return half4(r.r, c.g, b.b, a);
}
