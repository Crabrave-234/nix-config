#version 300 es
precision highp float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;
const float RADIUS = 12.0;

void main() {
    vec2 res = vec2(textureSize(tex, 0));
    vec2 px = gl_FragCoord.xy;
    vec2 distFromEdge = min(px, res - px);
    vec2 cornerOffset = max(vec2(RADIUS) - distFromEdge, 0.0);
    float dist = length(cornerOffset);
    float mask = 1.0 - smoothstep(RADIUS - 1.0, RADIUS, dist);
    mask = pow(mask, 1.0 / 2.2);
    vec4 color = texture(tex, v_texcoord);
    fragColor = vec4(color.rgb * mask, color.a);
}
