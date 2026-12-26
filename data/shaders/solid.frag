layout(location = 0) in vec3 place;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec4 color;
layout(location = 4) flat in uint draw;
layout(location = 0) out vec4 result;

float real(uint name) { return uintBitsToFloat(records[draw + name]); }

// IEC 61966-2-1
vec3 from_srgb(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }

int wrapped(int at, int size, uint how) {
	if (how == WRAP_CLAMP) return clamp(at, 0, size - 1);
	int twice = 2 * size;
	int within = how == WRAP_MIRROR ? ((at % twice) + twice) % twice : ((at % size) + size) % size;
	return within < size ? within : twice - 1 - within;
}

// The picture between its four nearest texels, stored as B, G, R, A in sRGB and not premultiplied.
vec4 texel(vec2 at) {
	ivec2 size = ivec2(int(records[draw + DRAW_TEXTURE_W]), int(records[draw + DRAW_TEXTURE_H]));
	uint across = records[draw + DRAW_WRAP_ACROSS], down = records[draw + DRAW_WRAP_DOWN];
	vec2 lies = at * vec2(size) - 0.5;
	ivec2 first = ivec2(floor(lies));
	vec2 part = lies - vec2(first);
	int x0 = wrapped(first.x, size.x, across), x1 = wrapped(first.x + 1, size.x, across);
	int y0 = wrapped(first.y, size.y, down), y1 = wrapped(first.y + 1, size.y, down);
	vec4 a = texelFetch(picture, ivec2(x0, y0), 0), b = texelFetch(picture, ivec2(x1, y0), 0);
	vec4 c = texelFetch(picture, ivec2(x0, y1), 0), d = texelFetch(picture, ivec2(x1, y1), 0);
	a.rgb = from_srgb(a.rgb); b.rgb = from_srgb(b.rgb); c.rgb = from_srgb(c.rgb); d.rgb = from_srgb(d.rgb);
	return mix(mix(a, b, part.x), mix(c, d, part.x), part.y);
}

void main() {
	if (clears != 0) {
		result = vec4(0.0);
		return;
	}
	// Clip space has y downwards, so what Vulkan takes for the back is the front, unless the matrix mirrors.
	bool is_front = gl_FrontFacing == (records[draw + DRAW_TURNED] != 0u);
	if (!is_front && records[draw + DRAW_SIDES] != 2u) discard;

	vec4 base = vec4(real(DRAW_BASE), real(DRAW_BASE_G), real(DRAW_BASE_B), real(DRAW_BASE_A)) * color;
	if (records[draw + DRAW_TEXTURE] != 0u) {
		vec2 at = vec2(real(DRAW_UV_A) * uv.x + real(DRAW_UV_C) * uv.y + real(DRAW_UV_E), real(DRAW_UV_B) * uv.x + real(DRAW_UV_D) * uv.y + real(DRAW_UV_F));
		base *= texel(at);
	}
	uint alpha = records[draw + DRAW_ALPHA];
	if (alpha == ALPHA_MASK && base.a < real(DRAW_CUTOFF)) discard;
	if (alpha != ALPHA_BLEND) base.a = 1.0;

	vec3 lit = base.rgb;
	if (records[draw + DRAW_UNLIT] == 0u) {
		vec3 to_eye = normalize(vec3(eye_x, eye_y, eye_z) - place);
		vec3 flat_one = cross(dFdx(place), dFdy(place));
		// Without normals each face is flat, as glTF asks for.
		vec3 n = normal == vec3(0.0) ? flat_one : normal;
		n = dot(n, n) > 0.0 ? normalize(n) : to_eye;
		if (normal == vec3(0.0) ? dot(n, to_eye) < 0.0 : !is_front) n = -n;
		float direct = max(dot(n, vec3(light_x, light_y, light_z)), 0.0) * light_much;
		lit *= direct + mix(around_below, around_above, n.y * 0.5 + 0.5);
	}
	base.a = clamp(base.a, 0.0, 1.0);
	result = vec4(to_srgb(clamp(lit, 0.0, 1.0)) * base.a, base.a);
}
