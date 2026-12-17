// Local coordinates refer to the source painting, so the same join is used at
// every zoom. Distant scenery can pan inside fixed architectural openings.
uniform sampler2D inlay : source_color, filter_linear, repeat_disable;
uniform sampler2D street_vista : source_color, filter_nearest, repeat_disable;
uniform vec2 well_shift = vec2(0.0);
uniform int recess = 0;
uniform float skyline_scroll = 0.0;

vec3 bay(vec2 panel, vec2 uv) {
    return texture(inlay, (panel + clamp(uv, vec2(0.012), vec2(0.988))) * 0.5).rgb;
}

float arch_distance(vec2 p, float radius) {
    return length(vec2(p.x, min(0.0, p.y))) - radius;
}

// Inside edges of the shop fronts in 05_street_repaint, including the
// overhanging eaves, diagonal braces and the ledge above the lower storey.
vec2 street_opening(float y) {
    float left = y < 114.0 ? 327.0 : max(299.0, 314.0 - (y - 114.0));
    if (y >= 237.0) {
        left = 297.0;
    }
    float right = 698.0;
    if (y >= 215.0) {
        right = min(735.0, 728.0 + (y - 215.0));
    } else if (y >= 204.0) {
        right = 720.0;
    } else if (y >= 127.0) {
        right = min(722.0, 710.0 + (y - 127.0));
    } else if (y >= 118.0) {
        right = 697.0;
    }
    // The paving widens below the shop fronts.
    float spread = clamp((y - 343.0) / 33.0, 0.0, 1.0);
    return mix(vec2(left, right), vec2(188.0, 832.0), spread);
}

vec3 fit_masonry(vec2 p, vec3 stone) {
    vec2 a = vec2(0.0);
    if (recess == 1) {
        // Porticoes beyond the lift. Retain both rows of fluted marble columns.
        float x = p.x < 512.0 ? 343.0 : 681.0;
        a = p - vec2(x, 127.0);
        if (arch_distance(a, 43.0) < 0.0 && p.y < 301.0) {
            vec2 uv = vec2((x > 512.0 ? 0.764 : 0.5) + (a.x - skyline_scroll) / 490.0, 0.24 + (p.y - 80.0) / 353.0);
            return bay(vec2(0.0), uv) * vec3(0.72, 0.88, 0.97);
        }
    } else if (recess == 2) {
        // Blue glass between the original lead jambs of the cloister.
        a = p - vec2(302.0, 122.0);
        if (abs(a.x) < 16.0 && a.y > -12.0 && p.y < 209.0) {
            return bay(vec2(1, 0), vec2(0.5 + (a.x - skyline_scroll) / 218.0, 0.26 + a.y / 144.0));
        }
    } else if (recess == 4) {
        a = p - vec2(272.0, 145.0);
        float edge = min(48.0 - abs(a.x), a.y + 57.0 - abs(a.x) * 0.70);
        if (edge > 0.0 && p.y < 253.0) {
            vec2 uv = vec2(0.5 + a.x / 280.0, (p.y - 83.0) / 177.0);
            return bay(vec2(0, 1), uv) * (0.51 + 0.31 * smoothstep(0.0, 18.0, edge));
        }
    } else if (recess == 5) {
        vec2 opening = street_opening(p.y);
        float side = min(p.x - opening.x, opening.y - p.x);
        // Split at the waterline so the coping and paving stay fixed underfoot.
        if (side <= 0.0) {
            return stone;
        }
        if (p.y < 311.0) {
            vec2 uv = vec2((p.x - 215.0 - skyline_scroll) / 590.0,
                (p.y - 80.0) / 231.0 * 0.599);
            vec3 city = texture(street_vista, uv).rgb;
            return mix(stone, city * 0.88, smoothstep(0.0, 2.0, side));
        }
        vec2 uv = vec2((p.x - 188.0) / 644.0,
            0.599 + (p.y - 311.0) / 129.0 * 0.401);
        vec3 quay = texture(street_vista, uv).rgb;
        return mix(stone, quay * 0.93, smoothstep(0.0, 5.0, side));
    } else if (recess == 6) {
        // The old stone arch is the frame, including its wet sill.
        a = p - vec2(303.0, 168.0);
        float edge = -arch_distance(a, 43.0);
        if (edge > 0.0 && p.y < 231.0) {
            vec2 uv = vec2(0.5 + (a.x - skyline_scroll) / 270.0, 0.24 + (p.y - 125.0) / 147.0);
            return bay(vec2(1.0), uv) * (0.32 + 0.47 * smoothstep(0.0, 18.0, min(edge, 231.0 - p.y)));
        }
    } else if (recess == 7) {
        // Clerestories sit inside the timber bays, behind the fly ropes.
        if (p.x > 417.0 && p.x < 717.0 && p.y > 71.0 && p.y < 127.0 && stone.r < 0.24) {
            vec2 uv = vec2(0.31 + (p.x - 417.0) / 638.0, 0.15 + (p.y - 71.0) / 270.0);
            return bay(vec2(1, 0), uv) * 0.74;
        }
    } else if (recess == 8) {
        // Cabinet sides, worktop, lamp and the breakable blue window stay put.
        if (p.x > 176.0 && p.x < 477.0 && p.y < 176.0) {
            if (p.y >= 166.0) { return p.y < 168.0 ? vec3(0.71, 0.39, 0.12) : vec3(0.21, 0.09, 0.055); }
            vec2 uv = vec2(0.41 + (p.x - 326.0) / 386.0, 0.14 + (p.y - 80.0) / 196.0);
            return bay(vec2(0, 1), uv) * 0.87;
        }
    } else if (recess == 9) {
        a = p - vec2(595.0, 263.0);
        float edge = arch_distance(a, 107.0);
        if (edge < 0.0 && p.y < 336.0) {
            if (edge > -6.0) {
                return edge > -2.0 ? vec3(0.48, 0.32, 0.17) : vec3(0.13, 0.15, 0.12);
            }
            return bay(vec2(1.0), vec2(0.48 + a.x / 760.0, 0.61 + a.y / 451.0)) * vec3(0.77, 0.91, 0.92);
        }
    } else if (recess == 10) {
        a = (p - vec2(512.0, 134.0)) * vec2(0.61, 1.0);
        if (length(a) < 60.0 && a.y < 0.0) {
            return bay(vec2(0, 1), vec2(0.5, 0.437) + a / vec2(391.0, 195.0));
        }
    } else if (recess == 11) {
        // Short stair: use two adjacent arches on the sheet, with one shared pier.
        float tread = floor((p.x - 160.0) / 32.0);
        float clearance = (p.x < 160.0 ? 282.0 : 274.0 - 16.0 * tread) - p.y;
        if (p.x >= 94.0 && p.x < 460.0 && clearance > 0.0) {
            vec2 panel = vec2(887.0, 443.5);
            vec2 wall = vec2(320.0, 194.0) + (p - vec2(269.0, 86.0))
                * vec2(1.44, p.y < 86.0 ? 1.48 : 1.19);
            bool left = wall.x < 320.0;
            vec2 arch = wall - vec2(left ? 191.0 : 451.0, 194.0);
            // Follow the outer stones, including the keystone and projecting capitals.
            float border = arch_distance(arch, 120.0);
            if (abs(arch.x) < 22.0) {
                border = min(border, wall.y - 70.0);
            }
            if (wall.y >= 194.0) {
                float half_width = wall.y < 217.0 ? 125.0 : 119.0;
                border = max(69.0 - wall.x, wall.x - (451.0 + half_width));
            }
            // The central capital spans both arches, including the gap between them.
            border = min(border, max(abs(wall.x - 320.0) - 50.0, 194.0 - wall.y));
            if (border > 0.0) {
                return stone * (0.60 + 0.40 * smoothstep(0.0, 10.0, border));
            }
            vec3 shade = vec3(0.78, 0.65, 0.59) + 0.18 * smoothstep(145.0, 430.0, p.x);
            float contact = 0.54 + 0.46 * smoothstep(0.0, 15.0, clearance);

            // Follow the painted inner rim, stepping out below the capitals
            // and back in at the plinths. The stone already carries its shadow.
            vec2 reveal = wall - vec2(left ? 193.0 : 448.0, 194.0);
            float radius = wall.y < 222.0 ? 65.0 : (wall.y < 356.0 ? 74.0 : 67.0);
            if (arch_distance(reveal, radius) < 0.0) {
                // Keep the moving sample between the distant bridge piers.
                vec2 bridge = vec2(left ? 204.0 : 464.0, 223.0)
                    + reveal * vec2(0.31, 0.74)
                    - well_shift * vec2(0.32, 0.85);
                vec3 vista = bay(vec2(0.0), bridge / panel);
                return (vista * 1.16 + vec3(0.005, 0.033, 0.032)) * contact;
            }
            return bay(vec2(0.0), wall / panel) * shade * contact;
        }
    } else if (recess == 12) {
        a = p - vec2(576.0, 389.0);
        float edge = -arch_distance(a, 86.0);
        if (edge > 0.0 && p.y < 673.0) {
            return bay(vec2(1.0), vec2(0.5 + a.x / 654.0, (p.y - 299.0) / 393.0))
                * (0.34 + 0.47 * smoothstep(0.0, 29.0, edge));
        }
    }
    return stone;
}
