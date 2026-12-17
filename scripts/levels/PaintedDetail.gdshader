shader_type canvas_item;

uniform sampler2D clockwork : source_color, filter_linear;
uniform bool treasury = false;
uniform float gear_phase = 0.0;
varying vec4 tint;

vec3 vault(vec2 pixel) {
    return texture(clockwork, pixel / vec2(textureSize(clockwork, 0))).rgb;
}

// The gears are painted into the wall. Sample the rotating metal separately
// from the fixed axle, and reveal a stationary panel between the spokes.
vec3 gear(vec2 offset, float radius, float angle, bool small) {
    vec2 axle = small ? vec2(990.0, 674.0) : vec2(1323.0, 628.0);
    float scale = small ? 75.0 : 108.0;
    vec2 p = offset / radius;
    float r = length(p);
    if (r < 0.29) {
        return vault(axle + p * scale);
    }
    float c = cos(angle);
    float s = sin(angle);
    vec2 q = mat2(vec2(c, -s), vec2(s, c)) * p;
    vec3 metal = vault(axle + q * scale);
    vec3 wall = vault(vec2(1325.0, 790.0) + p * vec2(26.0, 40.0)) * 0.57;
    if (r < 0.73) {
        // Distance to the nearest of three diameters, spaced 60 degrees apart.
        vec2 v = abs(small ? q : q.yx);
        float spoke = min(v.y, abs(0.8660254 * v.x - 0.5 * v.y));
        float gap = smoothstep(0.065, 0.09, spoke) * (1.0 - smoothstep(0.67, 0.73, r));
        metal = mix(metal, wall, gap);
    } else if (r > 0.87) {
        // Key the irregular painted teeth against the blue of the steel.
        float tooth = smoothstep(0.01, 0.12, metal.r - metal.b);
        metal = mix(wall, metal, tooth);
    }
    // Turned brass lips catch the light from the upper right.
    float lip = min(abs(r - 0.735), abs(r - 0.85));
    metal += vec3(0.29, 0.22, 0.11) * (1.0 - smoothstep(0.005, 0.027, lip))
        * clamp(0.52 + 0.48 * (p.x - p.y), 0.12, 1.0);
    return metal;
}

vec3 clockwork_at(vec2 pixel, bool left) {
    vec2 main_offset = pixel - (left ? vec2(990.0, 674.0) : vec2(1323.0, 628.0));
    float radius = left ? 75.0 : 108.0;
    if (length(main_offset) <= radius + 1.0) {
        return gear(main_offset, radius, gear_phase * (left ? 4.0 : -3.0), left);
    }
    vec2 lower = pixel - (left ? vec2(1130.0, 795.0) : vec2(1226.0, 766.0));
    float lower_radius = left ? 59.0 : 69.0;
    if (length(lower) <= lower_radius && (!left || pixel.x > 1075.0)) {
        return gear(lower, lower_radius, gear_phase * (left ? -5.0 : 5.0), true);
    }
    // Partly hidden wheels at the jambs, behind the main pair and the pipe.
    vec2 side = pixel - (left ? vec2(1140.0, 588.0) : vec2(1401.0, 731.0));
    float side_radius = left ? 76.0 : 39.0;
    if (length(side) <= side_radius && (left || pixel.y < 758.0)) {
        return gear(side, side_radius, gear_phase * (left ? -4.0 : 8.0), false) * 0.76;
    }
    return vault(pixel);
}

// An inset brass fan above each display plinth, in panorama texels.
vec3 niche(vec3 wall, vec2 p) {
    vec2 arch = vec2(abs(p.x), min(p.y, 0.0));
    float radius = length(arch);
    float trim = min(abs(radius - 41.0), abs(radius - 45.0));
    float spoke = min(arch.x, abs(0.866 * arch.x + 0.5 * arch.y));
    spoke = min(spoke, abs(0.5 * arch.x + 0.866 * arch.y));
    float fan = max(spoke, max(12.0 - radius, radius - 41.0));
    fan = min(fan, abs(radius - 12.0));
    float line = min(trim, max(fan, p.y));
    line = min(line, max(abs(p.y), abs(p.x) - 41.0));
    line = min(line, abs(abs(p.x) + abs(p.y) * 0.72 - 5.0));
    float fade = 1.0 - smoothstep(17.0, 38.0, p.y);
    wall *= 1.0 - 0.32 * fade * (1.0 - smoothstep(0.6, 2.0, line));
    return wall + vec3(0.36, 0.27, 0.12) * fade * (1.0 - smoothstep(0.15, 0.96, line));
}

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 x = vec2(TEXTURE_PIXEL_SIZE.x, 0.0);
    vec2 y = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
    vec4 l = texture(TEXTURE, UV - x);
    vec4 r = texture(TEXTURE, UV + x);
    vec4 u = texture(TEXTURE, UV - y);
    vec4 d = texture(TEXTURE, UV + y);
    vec4 base = texture(TEXTURE, UV);
    // Limit contrast changes at bright arch edges and skip cutout boundaries.
    vec3 detail = base.rgb - (l.rgb + r.rgb + u.rgb + d.rgb) * 0.25;
    float solid = min(min(l.a, r.a), min(u.a, d.a));
    float relief = dot(detail, vec3(0.299, 0.587, 0.114));
    base.rgb += clamp(relief * 0.85, -0.055, 0.055) * solid;
    if (treasury) {
        vec2 p = UV / TEXTURE_PIXEL_SIZE - 0.5;
        vec2 panel = (p - vec2(p.x < 1216.0 ? 1130.0 : 1293.0, 364.0)) * 1.24;
        if (abs(panel.x) < 48.0 && panel.y > -48.0 && panel.y < 38.0) {
            base.rgb = niche(base.rgb, panel);
        }
        bool left = p.x < 664.0;
        float dx = p.x - (left ? 577.0 : 750.0);
        float depth = 49.0 - length(vec2(dx, min(0.0, p.y - 360.0)));
        if (depth > 0.0 && p.y < 521.0) {
            // Frame a different axle in each arch of the vaults atlas.
            vec2 center = vec2(left ? 1012.0 : 1318.0, 665.0);
            vec2 pixel = center + vec2(dx, p.y - 413.0) * 2.04;
            vec3 metal = clockwork_at(pixel, left);
            // Keep the steel backing cool and catch warm light on the brass bevels.
            float brass = smoothstep(0.08, 0.60, metal.r - 0.45 * metal.b);
            vec3 light = mix(vec3(0.32, 0.52, 0.58), vec3(0.58, 0.62, 0.54), brass);
            float shade = smoothstep(0.0, 18.0, min(depth, 521.0 - p.y));
            base.rgb = metal * light * mix(0.35, 1.0, shade);
        }
    }
    COLOR = base * tint;
}
