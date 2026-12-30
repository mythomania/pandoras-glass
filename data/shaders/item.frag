// Loops have a fixed number of rounds, which gpu/shader_termination.lua demands.
// It's compiled twice: with PLAIN only for what gpu.interface calls plain, which is most of a window. The card is faster with a small shader.
// The same as draw/shape_coverage.lua, draw/gradients_and_images.lua, draw/raster.lua and draw/blend.lua, for one pixel. Changes there belong here, too.
layout(location = 0) flat in uint item;
layout(location = 0) out vec4 result;

const float PI = 3.14159265358979;

// How wide a pixel of the target is among those of the records.
float wide() { return unit > 0.0 ? unit : 1.0; }

float real(uint at) { return uintBitsToFloat(records[at]); }
vec4 reals(uint at) { return vec4(real(at), real(at + 1u), real(at + 2u), real(at + 3u)); }
vec4 unpack(uint c) { return vec4((c >> 16) & 255u, (c >> 8) & 255u, c & 255u, c >> 24) / 255.0; }

// Outside of a picture Vulkan promises nothing.
vec4 texel(texture2D from, ivec2 at) { return texelFetch(from, clamp(at, ivec2(0), textureSize(from, 0) - 1), 0); }

// How far a corner reaches in from its side at height d above the middle of its ellipse.
float inset(vec2 r, float d) {
	if (d <= 0.0 || r.y <= 0.0) return 0.0;
	if (d >= r.y) return r.x;
	return r.x * (1.0 - sqrt(max(0.0, 1.0 - d * d / (r.y * r.y))));
}

// How much of a pixel lies in the box b without its corners.
float overlap(vec4 b, vec2 middle) {
	vec2 half_ = vec2(wide() / 2.0);
	vec2 both = max(vec2(0.0), min(middle + half_, b.zw) - max(middle - half_, b.xy));
	return both.x * both.y / (wide() * wide());
}

float box(uint at, vec2 middle) {
	vec2 pixel = middle - wide() / 2.0, end = middle + wide() / 2.0;
	vec4 b = reals(at), upper = reals(at + 4u), lower = reals(at + 8u);
	float from = max(pixel.y, b.y), to = min(end.y, b.w);
	if (to <= from) return 0.0;
	float left = max(upper.x, lower.z), right = max(upper.z, lower.x);
	float top = b.y + max(upper.y, upper.w), bottom = b.w - max(lower.y, lower.w);
	if (from >= top && to <= bottom || pixel.x >= b.x + left && end.x <= b.z - right) return overlap(b, middle);
	// The exact width of 16 slices of the row.
	const int SLICES = 16;
	float sum = 0.0;
	for (int i = 0; i < SLICES; i++) {
		float y = mix(from, to, (float(i) + 0.5) / float(SLICES));
		float x0 = b.x + max(inset(upper.xy, b.y + upper.y - y), inset(lower.zw, y - b.w + lower.w));
		float x1 = b.z - max(inset(upper.zw, b.y + upper.w - y), inset(lower.xy, y - b.w + lower.y));
		sum += max(0.0, min(end.x, x1) - max(pixel.x, x0));
	}
	return sum / float(SLICES) * (to - from) / (wide() * wide());
}

// How much of a Gaussian of deviation 1 lies below v: Abramowitz and Stegun 7.1.26.
float below(float v) {
	float z = abs(v) * 0.7071067811865476;
	float t = 1.0 / (1.0 + 0.3275911 * z);
	float tail = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) * exp(-z * z) / 2.0;
	return v < 0.0 ? tail : 1.0 - tail;
}

float soft(uint at, vec2 middle) {
	uint count = records[at];
	float s = real(at + 1u), sum = 0.0;
	for (uint i = 0u; i < MOST_SLICES; i++) {
		if (i >= count) break;
		vec4 slice = reals(at + 2u + 4u * i);
		float weight = below((slice.y - middle.y) / s) - below((slice.x - middle.y) / s);
		if (weight > 1e-6) sum += weight * (below((middle.x - slice.z) / s) - below((middle.x - slice.w) / s));
	}
	return min(1.0, sum);
}

float mask_at(uint at, ivec2 pixel) {
	ivec2 place = pixel - ivec2(records[at], records[at + 1u]);
	ivec2 size = ivec2(records[at + 4u], records[at + 5u]);
	if (any(lessThan(place, ivec2(0))) || any(greaterThanEqual(place, size))) return 0.0;
	return texel(masks, place + ivec2(records[at + 2u], records[at + 3u])).r;
}

float mask(uint at, vec2 middle) {
	ivec2 place = ivec2(floor(middle));
	if (unit == 0.0) return mask_at(at, place);
	place = ivec2(floor(middle - 0.5));
	vec2 part = middle - 0.5 - vec2(place);
	return mix(mix(mask_at(at, place), mask_at(at, place + ivec2(1, 0)), part.x),
		mix(mask_at(at, place + ivec2(0, 1)), mask_at(at, place + ivec2(1, 1)), part.x), part.y);
}

float stroke(uint at, vec2 middle) {
	uint count = min(records[at], MOST_POINTS);
	float width = real(at + 1u), nearest = 1e12;
	vec2 from = vec2(real(at + 2u), real(at + 3u));
	for (uint i = 1u; i < MOST_POINTS; i++) {
		if (i >= max(count, 2u)) break;
		vec2 to = i < count ? vec2(real(at + 2u + 2u * i), real(at + 3u + 2u * i)) : from;
		vec2 along = to - from;
		float squared = dot(along, along);
		float u = squared > 0.0 ? clamp(dot(middle - from, along) / squared, 0.0, 1.0) : 0.0;
		vec2 away = from + u * along - middle;
		nearest = min(nearest, dot(away, away));
		from = to;
	}
	return clamp(0.5 - (sqrt(nearest) - width / 2.0) / wide(), 0.0, 1.0);
}

float cover(uint kind, uint at, vec2 middle) {
	if (kind == COVER_BOX) return box(at, middle);
#ifdef PLAIN
	if (kind == COVER_MASK) return mask(at, middle);
	return 1.0;
#else
	if (kind == COVER_SOFT) return soft(at, middle);
	if (kind == COVER_MASK) return mask(at, middle);
	if (kind == COVER_STROKE) return stroke(at, middle);
	return 1.0;
#endif
}

// The color at a place along a gradient's way.
vec4 along(uint at, float way, bool repeats) {
	uint colors = records[at], size = records[at + 1u];
	float count = real(at + 2u), lo = real(at + 3u), first = real(at + 4u), last = real(at + 5u);
	float place = way;
	if (repeats) {
		if (last <= first) return unpack(records[colors + size - 1u]);
		place = first + fract((way - first) / (last - first)) * (last - first);
	}
	return unpack(records[colors + uint(clamp(floor((place - lo) * count), 0.0, float(size - 1u)))]);
}

vec2 mapped(uint at, vec2 p) {
	return vec2(real(at) * p.x + real(at + 2u) * p.y + real(at + 4u), real(at + 1u) * p.x + real(at + 3u) * p.y + real(at + 5u));
}

// The two pixels that place p of the box lies between, and how far it is from the first to the second.
ivec2 find(uint at, float p, bool again, out float part) {
	uint count = clamp(records[at], 1u, PIECES);
	if (again) {
		float start = real(at + 1u), size = real(at + 5u * count - 3u) - start;
		p -= floor((p - start) / size) * size;
	}
	uint piece = at + 1u;
	for (uint i = 1u; i < PIECES; i++) {
		if (i >= count) break;
		uint next = at + 1u + 5u * i;
		if (p >= real(next)) piece = next;
	}
	vec4 one = reals(piece);
	float times = real(piece + 4u), size = one.w - one.z;
	float u = (p - one.x) / (one.y - one.x) * times;
	if (times > 1.0) u -= clamp(floor(u), 0.0, times - 1.0);
	u = u * size - 0.5;
	// In 256ths, so that the middle of a pixel stays that, whatever the rounding.
	u = floor(u * 256.0 + 0.5) / 256.0;
	float i = floor(u);
	part = u - i;
	vec2 both = vec2(i, i + 1.0);
	if (again && count == 1u) both -= floor(both / size) * size;
	return ivec2(one.z + clamp(both, 0.0, size - 1.0));
}

vec4 pictured(uint at, vec2 middle) {
	vec2 p = mapped(at, middle);
	bool again = records[at + 6u] != 0u;
	ivec2 place = ivec2(records[at + 7u], records[at + 8u]);
	float u, v;
	ivec2 across = find(at + 10u, p.x, again, u), down = find(at + 11u + 5u * PIECES, p.y, again, v);
	vec4 upper = mix(texel(picture, place + ivec2(across.x, down.x)), texel(picture, place + ivec2(across.y, down.x)), u);
	vec4 lower = mix(texel(picture, place + ivec2(across.x, down.y)), texel(picture, place + ivec2(across.y, down.y)), u);
	return mix(upper, lower, v);
}

vec4 scaled(uint at, vec2 middle) {
	vec2 p = mapped(at, middle);
	if (any(lessThan(p, vec2(real(at + 6u), real(at + 7u)))) || any(greaterThanEqual(p, vec2(real(at + 8u), real(at + 9u))))) return vec4(0.0);
	vec2 u = (p - vec2(real(at + 10u), real(at + 11u))) / real(at + 12u) - 0.5;
	ivec2 place = ivec2(records[at + 13u], records[at + 14u]), last = ivec2(records[at + 15u], records[at + 16u]) - 1;
	// In 256ths of the way to the next pixel, which can be that one itself.
	ivec2 phases = ivec2(floor(u * float(PHASES) + 0.5));
	ivec2 first = phases >> 8, phase = phases & 255;
	uint n = records[at + 18u], m = records[at + 21u];
	uint across = records[at + 17u] + uint(phase.x) * n, down = records[at + 20u] + uint(phase.y) * m;
	first += ivec2(records[at + 19u], records[at + 22u]);
	vec4 sum = vec4(0.0);
	for (uint j = 0u; j < MOST_TAPS; j++) {
		if (j >= m) break;
		float weight = real(down + j);
		if (weight == 0.0) continue;
		vec4 row = vec4(0.0);
		for (uint i = 0u; i < MOST_TAPS; i++) {
			if (i >= n) break;
			row += real(across + i) * texel(picture, place + clamp(first + ivec2(i, j), ivec2(0), last));
		}
		sum += weight * row;
	}
	float a = clamp(sum.a, 0.0, 1.0);
	return vec4(clamp(sum.rgb, vec3(0.0), vec3(a)), a);
}

vec4 frame(uint at, vec2 middle) {
	vec4 b = reals(at);
	float r = real(at + 4u), width = real(at + 5u);
	vec4 fill = unpack(records[at + 6u]), border = unpack(records[at + 7u]);
	vec2 q = abs(middle - (b.xy + b.zw / 2.0)) - (b.zw / 2.0 - r);
	float away = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float outer = clamp(0.5 - away / wide(), 0.0, 1.0);
	float inner = width > 0.0 ? clamp(0.5 - (away + width) / wide(), 0.0, 1.0) : 1.0;
	fill = vec4(fill.rgb, 1.0) * (fill.a * inner * outer);
	border = vec4(border.rgb, 1.0) * (border.a * (outer - inner * outer));
	return border + fill * (1.0 - border.a);
}

// Nothing is outside of a layer.
vec4 layer_at(ivec2 place) {
	if (any(lessThan(place, ivec2(0))) || any(greaterThanEqual(place, textureSize(picture, 0)))) return vec4(0.0);
	return texelFetch(picture, place, 0);
}

vec4 layer(uint at, vec2 middle) {
	ivec2 place = ivec2(floor(middle)) - ivec2(records[at], records[at + 1u]);
	if (unit == 0.0) return layer_at(place);
	vec2 low = middle - 0.5 - vec2(ivec2(records[at], records[at + 1u])), part = fract(low);
	place = ivec2(floor(low));
	return mix(mix(layer_at(place), layer_at(place + ivec2(1, 0)), part.x),
		mix(layer_at(place + ivec2(0, 1)), layer_at(place + ivec2(1, 1)), part.x), part.y);
}

vec4 bent(uint at, vec2 middle) {
	vec2 p = (middle - vec2(ivec2(records[at], records[at + 1u]))) / float(records[at + 2u]);
	ivec2 cell = ivec2(floor(p)), cells = ivec2(records[at + 3u], records[at + 4u]);
	if (any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, cells))) return vec4(0.0);
	if (records[records[at + 10u] + uint(cell.y * cells.x + cell.x)] != records[at + 5u]) return vec4(0.0);
	uint upper = records[at + 9u] + 2u * uint(cell.y * (cells.x + 1) + cell.x), lower = upper + 2u * uint(cells.x + 1);
	vec4 above = reals(upper), below_ = reals(lower);
	vec2 part = p - vec2(cell);
	vec2 low = mix(mix(above.xy, above.zw, part.x), mix(below_.xy, below_.zw, part.x), part.y) * real(at + 6u) - vec2(ivec2(records[at + 7u], records[at + 8u])) - 0.5;
	// In 256ths, so that what isn't distorted stays as sharp as it was.
	low = floor(low * 256.0 + 0.5) / 256.0;
	ivec2 place = ivec2(floor(low));
	part = low - vec2(place);
	return mix(mix(layer_at(place), layer_at(place + ivec2(1, 0)), part.x),
		mix(layer_at(place + ivec2(0, 1)), layer_at(place + ivec2(1, 1)), part.x), part.y);
}

// Interpolated between the pixels that a filter may sample.
vec4 sampled(vec2 place, vec4 edge) {
	place = clamp(place, edge.xy, edge.zw);
	vec2 low = floor(place), part = place - low;
	ivec2 a = ivec2(low), b = ivec2(min(low + 1.0, edge.zw));
	return mix(mix(texel(picture, a), texel(picture, ivec2(b.x, a.y)), part.x), mix(texel(picture, ivec2(a.x, b.y)), texel(picture, b), part.x), part.y);
}

// From -0.5 to 0.5, as in draw/raster.lua.
float noise_at(ivec2 place) {
	uint seed = uint(place.x * 1619 + place.y * 31337) & 65535u;
	return float(((seed * seed * 15731u + seed * 789221u + 1376312589u) >> 16) & 255u) / 255.0 - 0.5;
}

vec4 filtered(uint at, vec2 middle) {
	vec2 place = middle * real(at + 2u) - vec2(ivec2(records[at], records[at + 1u])) - 0.5;
	vec4 edge = reals(at + 3u), sum = vec4(0.0);
	uint count = records[at + 7u], taps = records[at + 8u], kind = records[at + 9u];
	for (uint i = 0u; i < MOST_SAMPLES; i++) {
		if (i >= count) break;
		uint tap = taps + 3u * i;
		sum += real(tap + 2u) * sampled(place + vec2(real(tap), real(tap + 1u)), edge);
	}
	if (kind == 0u || sum.a <= 0.0) return sum;
	vec3 c = clamp(sum.rgb / sum.a, 0.0, 1.0);
	if (kind == 1u) {
		c = clamp((clamp(c * real(at + 10u), 0.0, 1.0) - 0.5) * real(at + 11u) + 0.5, 0.0, 1.0);
		float gray = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = clamp(gray + (c - gray) * real(at + 12u), 0.0, 1.0);
	} else c = clamp(c + noise_at(ivec2(floor(middle)) - ivec2(records[at + 11u], records[at + 12u])) * real(at + 10u), 0.0, 1.0);
	return vec4(c * sum.a, sum.a);
}

vec4 painted(uint kind, uint at, vec2 middle) {
	if (kind == PAINT_COLOR) {
		vec4 c = unpack(records[item + ITEM_COLOR]);
		return vec4(c.rgb * c.a, c.a);
	}
#ifndef PLAIN
	if (kind == PAINT_LINEAR) return along(at, real(at + 6u) + real(at + 7u) * middle.x + real(at + 8u) * middle.y, records[at + 9u] != 0u);
	if (kind == PAINT_RADIAL) return along(at, length(mapped(at + 6u, middle)), records[at + 12u] != 0u);
	if (kind == PAINT_CONIC) {
		vec2 p = mapped(at + 6u, middle);
		// At the middle itself, any angle would do, but atan isn't defined there.
		float turn = p == vec2(0.0) ? 0.0 : atan(p.x, -p.y);
		return along(at, fract((turn - real(at + 12u)) / (2.0 * PI)), false);
	}
	if (kind == PAINT_PICTURE) return pictured(at, middle);
	if (kind == PAINT_SCALED) return scaled(at, middle);
	if (kind == PAINT_BENT) return bent(at, middle);
	if (kind == PAINT_FILTERED) return filtered(at, middle);
#endif
	if (kind == PAINT_FRAME) return frame(at, middle);
	return layer(at, middle);
}

float hard_light(float cb, float cs) {
	if (cs <= 0.5) return cb * 2.0 * cs;
	float s = 2.0 * cs - 1.0;
	return cb + s - cb * s;
}
float separable(uint mode, float cb, float cs) {
	if (mode == MODE_MULTIPLY) return cb * cs;
	if (mode == MODE_SCREEN) return cb + cs - cb * cs;
	if (mode == MODE_OVERLAY) return hard_light(cs, cb);
	if (mode == MODE_DARKEN) return min(cb, cs);
	if (mode == MODE_LIGHTEN) return max(cb, cs);
	if (mode == MODE_COLOR_DODGE) return cb == 0.0 ? 0.0 : cs >= 1.0 ? 1.0 : min(1.0, cb / (1.0 - cs));
	if (mode == MODE_COLOR_BURN) return cb >= 1.0 ? 1.0 : cs <= 0.0 ? 0.0 : 1.0 - min(1.0, (1.0 - cb) / cs);
	if (mode == MODE_HARD_LIGHT) return hard_light(cb, cs);
	if (mode == MODE_SOFT_LIGHT) {
		if (cs <= 0.5) return cb - (1.0 - 2.0 * cs) * cb * (1.0 - cb);
		float d = cb <= 0.25 ? ((16.0 * cb - 12.0) * cb + 4.0) * cb : sqrt(cb);
		return cb + (2.0 * cs - 1.0) * (d - cb);
	}
	if (mode == MODE_DIFFERENCE) return abs(cb - cs);
	return cb + cs - 2.0 * cb * cs;
}
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
float low(vec3 c) { return min(c.r, min(c.g, c.b)); }
float high(vec3 c) { return max(c.r, max(c.g, c.b)); }
vec3 set_lum(vec3 c, float l) {
	c += l - lum(c);
	float n = low(c), x = high(c), m = lum(c);
	if (n < 0.0) c = m + (c - m) * m / (m - n);
	if (x > 1.0) c = m + (c - m) * (1.0 - m) / (x - m);
	return c;
}
vec3 set_sat(vec3 c, float s) {
	float n = low(c), x = high(c);
	return x <= n ? vec3(0.0) : (c - n) * s / (x - n);
}

vec4 blended(uint at, vec2 pixel, float k) {
	vec4 d = texel(behind, ivec2(pixel) - ivec2(records[at + 2u], records[at + 3u]));
	vec4 c = texel(picture, ivec2(pixel) - ivec2(records[at], records[at + 1u]));
	uint mode = records[at + 4u];
	if (mode == MODE_MIXED) return mix(d, c, k);
	if (c.a == 0.0 || k <= 0.0) return d;
	vec3 cs = c.rgb / c.a, cb = d.a > 0.0 ? d.rgb / d.a : vec3(0.0), both;
	if (mode == MODE_HUE) both = set_lum(set_sat(cs, high(cb) - low(cb)), lum(cb));
	else if (mode == MODE_SATURATION) both = set_lum(set_sat(cb, high(cs) - low(cs)), lum(cb));
	else if (mode == MODE_COLOR) both = set_lum(cs, lum(cb));
	else if (mode == MODE_LUMINOSITY) both = set_lum(cb, lum(cs));
	else both = vec3(separable(mode, cb.r, cs.r), separable(mode, cb.g, cs.g), separable(mode, cb.b, cs.b));
	float as = c.a * k;
	return vec4(as * (1.0 - d.a) * cs + d.a * (1.0 - as) * cb + as * d.a * clamp(both, 0.0, 1.0), as + d.a - as * d.a);
}

void main() {
	vec2 there = gl_FragCoord.xy + vec2(x, y);
	vec2 middle = vec2(back_a * there.x + back_c * there.y + back_e, back_b * there.x + back_d * there.y + back_f);
	// Free of rounding.
	if (unit == 0.0) middle = floor(middle) + 0.5;
	float k = cover(records[item + ITEM_COVER], records[item + ITEM_COVER_AT], middle);
	// The quad's own edges can lie within a pixel now.
	if (unit > 0.0) k *= overlap(reals(item + ITEM_QUAD), middle);
	uint hole = records[item + ITEM_HOLE];
	if (hole != COVER_NONE) {
		float left_out = cover(hole, records[item + ITEM_HOLE_AT], middle);
		k = records[item + ITEM_NESTED] != 0u ? max(0.0, k - left_out) : k * (1.0 - left_out);
	}
	k *= uintBitsToFloat(records[item + ITEM_SOLID]);
	uint kind = records[item + ITEM_PAINT], at = records[item + ITEM_PAINT_AT];
#ifndef PLAIN
	if (kind == PAINT_BLENDED) {
		result = blended(at, floor(middle), k);
		return;
	}
#endif
	result = painted(kind, at, middle) * k;
}
