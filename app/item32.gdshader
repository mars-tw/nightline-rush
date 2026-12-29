shader_type spatial;
// 路面道具只用一個材質。負 U 取現有燈光圖，正 U 取夜市圖集。
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D sheet: source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lamp: source_color, filter_linear_mipmap, repeat_disable;
void fragment() {
    if (UV.x < 0.0) {
        vec4 glow = texture(lamp, vec2(-UV.x, UV.y));
        ALBEDO = COLOR.rgb * 1.8;
        ALPHA = glow.a * max(glow.r, glow.b) * COLOR.a;
    } else {
        vec4 texel = texture(sheet, UV);
        float neon = smoothstep(.30,.91,max(texel.g,texel.b));
        ALBEDO = texel.rgb * COLOR.rgb * (1.13 + neon * .68);
        ALPHA = texel.a * COLOR.a;
    }
}
