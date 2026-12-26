// Converts a picture of a film from its planes (draw/planes.lua) into a picture of its own. After that it's drawn like any other picture.
layout(location = 0) flat in uint item;
layout(location = 0) out vec4 result;

// gpu/loops.lua only accepts constant bounds.
const int MOST = int(MOST_REDUCTION);

float sampled(uint at, uint bytes) {
	uint word = records[at >> 2] >> ((at & 3u) * 8u);
	return float(bytes == 1u ? word & 255u : word & 65535u);
}

// Which chroma samples to use along one axis: the first one, and how many. from: the first pixel; n: how many pixels are averaged. With 1, it's interpolated between that
// one and the next, whose share is `part`; otherwise they are averaged.
int chroma(int from, int n, uint shift, uint siting, out int first, out float part) {
	int count = (n + (1 << shift) - 1) >> shift;
	first = from >> shift;
	part = 0.0;
	if (count > 1) return count;
	float middle = float(from) + float(n - 1) / 2.0 - float(siting) * float((1 << shift) - 1) / 2.0;
	float at = middle / float(1 << shift);
	first = int(floor(at));
	part = at - floor(at);
	return 1;
}

void main() {
	uint at = records[item + ITEM_PAINT_AT];
	uint data = records[at + PLANES_AT], pitch = records[at + PLANES_PITCH], at_u = data + records[at + PLANES_AT_U], at_v = data + records[at + PLANES_AT_V];
	uint pitch_color = records[at + PLANES_PITCH_COLOR], bytes = records[at + PLANES_BYTES], size = bytes * records[at + PLANES_STEP];
	ivec2 whole = ivec2(records[at + PLANES_W], records[at + PLANES_H]), color = ivec2(records[at + PLANES_COLOR_W], records[at + PLANES_COLOR_H]);
	int n = int(records[at + PLANES_REDUCTION]);
	uint turned = records[at + PLANES_TURNED];

	ivec2 place = ivec2(gl_FragCoord.xy), last = (whole + n - 1) / n - 1;
	if (turned == 1u) place = ivec2(place.y, last.y - place.x);
	else if (turned == 2u) place = last - place;
	else if (turned == 3u) place = ivec2(last.x - place.y, place.x);
	place = clamp(place, ivec2(0), last) * n;

	float bright = 0.0;
	for (int j = 0; j < MOST; j++) {
		if (j >= n) break;
		uint row = data + uint(min(place.y + j, whole.y - 1)) * pitch;
		for (int i = 0; i < MOST; i++) {
			if (i >= n) break;
			bright += sampled(row + uint(min(place.x + i, whole.x - 1)) * bytes, bytes);
		}
	}
	bright /= float(n * n);

	ivec2 first;
	vec2 part;
	int across = chroma(place.x, n, records[at + PLANES_SHIFT_X], records[at + PLANES_SITING_X], first.x, part.x);
	int down = chroma(place.y, n, records[at + PLANES_SHIFT_Y], records[at + PLANES_SITING_Y], first.y, part.y);
	vec2 both = vec2(0.0);
	for (int j = 0; j < MOST; j++) {
		if (j >= max(down, 2)) break;
		float weight_down = down > 1 ? 1.0 / float(down) : j == 0 ? 1.0 - part.y : part.y;
		uint row = uint(clamp(first.y + j, 0, color.y - 1)) * pitch_color;
		for (int i = 0; i < MOST; i++) {
			if (i >= max(across, 2)) break;
			float weight = weight_down * (across > 1 ? 1.0 / float(across) : i == 0 ? 1.0 - part.x : part.x);
			uint offset = row + uint(clamp(first.x + i, 0, color.x - 1)) * size;
			if (weight > 0.0) both += weight * vec2(sampled(at_u + offset, bytes), sampled(at_v + offset, bytes));
		}
	}

	vec3 c;
	for (int k = 0; k < 3; k++) {
		uint row = at + PLANES_MATRIX + 4u * uint(k);
		c[k] = uintBitsToFloat(records[row]) * bright + uintBitsToFloat(records[row + 1u]) * both.x + uintBitsToFloat(records[row + 2u]) * both.y + uintBitsToFloat(records[row + 3u]);
	}
	result = vec4(clamp(c, 0.0, 1.0), 1.0);
}
