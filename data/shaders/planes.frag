// Converts a picture of a film from its planes (draw/video_frame_planes.lua) into a picture of its own, resampled as draw/resampling.lua's `linear` does.
layout(location = 0) out vec4 result;

// Whole samples, and the parts of two at the ends. gpu/shader_termination.lua only accepts constant bounds.
const int MOST = int(MOST_REDUCTION) + 2;

// The part of an axis that is averaged, in samples, and those that it touches.
struct Span { float from; float to; int first; int count; };

// middle: in samples; ratio: how many of them one pixel of the result covers; whole: how many there are
Span span(float middle, float ratio, int whole) {
	// With less than 1, this interpolates between two: their shares are those of the width of one sample.
	float half_way = max(ratio, 1.0) / 2.0;
	Span s;
	s.from = max(0.0, middle - half_way);
	s.to = min(float(whole), middle + half_way);
	s.first = int(floor(s.from));
	s.count = clamp(int(ceil(s.to)) - s.first, 1, MOST);
	return s;
}

float weight(Span s, int i) {
	float at = float(s.first + i);
	return min(at + 1.0, s.to) - max(at, s.from);
}

// Of the four samples from the first one.
vec4 weights(Span s) {
	vec4 at = float(s.first) + vec4(0.0, 1.0, 2.0, 3.0);
	return max(vec4(0.0), min(at + 1.0, s.to) - max(at, s.from));
}

float sampled(uint at, uint bytes) {
	uint word = records[at >> 2] >> ((at & 3u) * 8u);
	return float(bytes == 1u ? word & 255u : word & 65535u);
}

// Four samples beside each other.
vec4 four(uint at, uint bytes) {
	uint word = at >> 2, shift = (at & 3u) * 8u;
	uint a = records[word], b = records[word + 1u];
	if (shift != 0u) a = a >> shift | b << (32u - shift);
	if (bytes == 1u) return unpackUnorm4x8(a) * 255.0;
	if (shift != 0u) b = b >> shift | records[word + 2u] << (32u - shift);
	return vec4(unpackUnorm2x16(a), unpackUnorm2x16(b)) * 65535.0;
}

// The average of a plane that begins at this byte. size: from one sample to the next, in bytes
float average(uint at, uint pitch, uint bytes, uint size, Span across, Span down) {
	float all = 0.0;
	for (int j = 0; j < MOST; j++) {
		if (j >= down.count) break;
		uint row = at + uint(down.first + j) * pitch + uint(across.first) * size;
		float sum = 0.0;
		for (int i = 0; i < MOST; i++) {
			if (i >= across.count) break;
			sum += weight(across, i) * sampled(row + uint(i) * size, bytes);
		}
		all += weight(down, j) * sum;
	}
	return all / ((across.to - across.from) * (down.to - down.from));
}

// The same for spans of at most four samples that lie next to each other, which the card calculates faster.
float few(uint at, uint pitch, uint bytes, Span across, Span down) {
	vec4 shares = weights(across), rows = weights(down);
	float all = 0.0;
	for (int j = 0; j < 4; j++) {
		if (j >= down.count) break;
		all += rows[j] * dot(four(at + uint(down.first + j) * pitch + uint(across.first) * bytes, bytes), shares);
	}
	return all / ((across.to - across.from) * (down.to - down.from));
}

// Of two planes at once.
vec2 few(uvec2 at, uint pitch, uint bytes, Span across, Span down) {
	vec4 shares = weights(across), rows = weights(down);
	vec2 all = vec2(0.0);
	for (int j = 0; j < 4; j++) {
		if (j >= down.count) break;
		uint row = uint(down.first + j) * pitch + uint(across.first) * bytes;
		all += rows[j] * vec2(dot(four(at.x + row, bytes), shares), dot(four(at.y + row, bytes), shares));
	}
	return all / ((across.to - across.from) * (down.to - down.from));
}

// A span of so many samples touches at most four.
const float FEW = 3.0;

void main() {
	// There is only one, so it isn't taken from the vertices: then the card reads what is the same for all pixels only once.
	uint item = uint(items);
	uint at = records[item + ITEM_PAINT_AT];
	uint data = records[at + PLANES_AT], pitch_color = records[at + PLANES_PITCH_COLOR], bytes = records[at + PLANES_BYTES], size = bytes * records[at + PLANES_STEP];
	ivec2 whole = ivec2(records[at + PLANES_W], records[at + PLANES_H]), color = ivec2(records[at + PLANES_COLOR_W], records[at + PLANES_COLOR_H]);
	ivec2 to = ivec2(records[at + PLANES_TO_W], records[at + PLANES_TO_H]);
	uint turned = records[at + PLANES_TURNED];

	ivec2 place = ivec2(gl_FragCoord.xy), last = to - 1;
	if (turned == 1u) place = ivec2(place.y, last.y - place.x);
	else if (turned == 2u) place = last - place;
	else if (turned == 3u) place = ivec2(last.x - place.y, place.x);
	vec2 ratio = vec2(whole) / vec2(to), middle = (vec2(place) + 0.5) * ratio;
	Span across = span(middle.x, ratio.x, whole.x), down = span(middle.y, ratio.y, whole.y);
	uint pitch = records[at + PLANES_PITCH];
	float y = max(ratio.x, ratio.y) <= FEW ? few(data, pitch, bytes, across, down) : average(data, pitch, bytes, bytes, across, down);

	// A chroma sample lies at the first of its pixels, or in the middle of them.
	vec2 pixels = vec2(ivec2(1) << ivec2(records[at + PLANES_SHIFT_X], records[at + PLANES_SHIFT_Y]));
	vec2 siting = vec2(float(records[at + PLANES_SITING_X]), float(records[at + PLANES_SITING_Y]));
	middle = (middle + (1.0 - siting) * (pixels - 1.0) / 2.0) / pixels;
	ratio /= pixels;
	across = span(middle.x, ratio.x, color.x);
	down = span(middle.y, ratio.y, color.y);
	uvec2 planes = data + uvec2(records[at + PLANES_AT_U], records[at + PLANES_AT_V]);
	vec2 uv = max(ratio.x, ratio.y) <= FEW && size == bytes ? few(planes, pitch_color, bytes, across, down)
		: vec2(average(planes.x, pitch_color, bytes, size, across, down), average(planes.y, pitch_color, bytes, size, across, down));

	vec3 c;
	for (int k = 0; k < 3; k++) {
		uint row = at + PLANES_MATRIX + 4u * uint(k);
		c[k] = uintBitsToFloat(records[row]) * y + uintBitsToFloat(records[row + 1u]) * uv.x + uintBitsToFloat(records[row + 2u]) * uv.y + uintBitsToFloat(records[row + 3u]);
	}
	result = vec4(clamp(c, 0.0, 1.0), 1.0);
}
