layout(location = 0) out vec3 place;
layout(location = 1) out vec3 normal;
layout(location = 2) out vec2 uv;
layout(location = 3) out vec4 color;
layout(location = 4) flat out uint draw;

// One number of a View: `at` is its byte in the records.
float number(uint at, uint kind, uint normalized) {
	uint word = records[at >> 2];
	if (kind == KIND_FLOAT) return uintBitsToFloat(word);
	if (kind == KIND_U32) return float(word);
	uint bits = kind == KIND_U16 || kind == KIND_I16 ? 16u : 8u;
	uint value = (word >> ((at & 3u) * 8u)) & ((1u << bits) - 1u);
	if (kind == KIND_U8 || kind == KIND_U16) return normalized != 0u ? float(value) / float((1u << bits) - 1u) : float(value);
	int whole = int(value << (32u - bits)) >> int(32u - bits);
	// As glTF says for normalized signed numbers.
	return normalized != 0u ? max(float(whole) / float((1u << (bits - 1u)) - 1u), -1.0) : float(whole);
}

// The element `index` of the View at word `view` of the draw's table; what it lacks of four numbers is `rest`.
vec4 element(uint view, uint index, vec4 rest) {
	uint kind = records[view + 2u], parts = records[view + 3u], normalized = records[view + 4u];
	if (kind == KIND_NONE) return rest;
	uint size = kind == KIND_FLOAT || kind == KIND_U32 ? 4u : kind == KIND_U16 || kind == KIND_I16 ? 2u : 1u;
	uint at = records[view] + index * records[view + 1u];
	vec4 result = rest;
	result.x = number(at, kind, normalized);
	if (parts > 1u) result.y = number(at + size, kind, normalized);
	if (parts > 2u) result.z = number(at + 2u * size, kind, normalized);
	if (parts > 3u) result.w = number(at + 3u * size, kind, normalized);
	return result;
}

void main() {
	draw = uint(at);
	if (clears != 0) {
		// One triangle over everything, as far away as can be, which is 0.
		gl_Position = vec4(float((gl_VertexIndex << 1) & 2) * 2.0 - 1.0, float(gl_VertexIndex & 2) * 2.0 - 1.0, 0.0, 1.0);
		place = vec3(0.0);
		normal = vec3(0.0);
		uv = vec2(0.0);
		color = vec4(0.0);
		return;
	}
	uint vertex = uint(first) + uint(gl_VertexIndex);
	uint triangle = vertex / 3u, corner = vertex % 3u;
	uint mode = records[draw + DRAW_MODE];
	uint index = vertex;
	// Every second triangle of a strip has its first two corners in the other order.
	if (mode == MODE_STRIP) index = triangle + ((triangle & 1u) == 1u && corner < 2u ? 1u - corner : corner);
	if (mode == MODE_FAN) index = corner == 0u ? 0u : triangle + corner;
	if (indexed != 0) index = uint(gl_VertexIndex);
	else if (records[draw + DRAW_INDICES_KIND] != KIND_NONE) index = uint(element(draw + DRAW_INDICES, index, vec4(0.0)).x);

	uint m = records[draw + DRAW_MATRIX] >> 2;
	mat4 matrix = mat4(
		uintBitsToFloat(records[m]), uintBitsToFloat(records[m + 1u]), uintBitsToFloat(records[m + 2u]), uintBitsToFloat(records[m + 3u]),
		uintBitsToFloat(records[m + 4u]), uintBitsToFloat(records[m + 5u]), uintBitsToFloat(records[m + 6u]), uintBitsToFloat(records[m + 7u]),
		uintBitsToFloat(records[m + 8u]), uintBitsToFloat(records[m + 9u]), uintBitsToFloat(records[m + 10u]), uintBitsToFloat(records[m + 11u]),
		uintBitsToFloat(records[m + 12u]), uintBitsToFloat(records[m + 13u]), uintBitsToFloat(records[m + 14u]), uintBitsToFloat(records[m + 15u]));
	mat4 to_screen = mat4(to_screen_0, to_screen_1, to_screen_2, to_screen_3, to_screen_4, to_screen_5, to_screen_6, to_screen_7,
		to_screen_8, to_screen_9, to_screen_10, to_screen_11, to_screen_12, to_screen_13, to_screen_14, to_screen_15);

	vec4 in_scene = matrix * vec4(element(draw + DRAW_POSITION, index, vec4(0.0)).xyz, 1.0);
	place = in_scene.xyz;
	vec3 given = element(draw + DRAW_NORMAL, index, vec4(0.0)).xyz;
	// The cofactors turn a normal as the matrix turns the surface, also where it stretches unevenly.
	mat3 linear = mat3(matrix);
	normal = given == vec3(0.0) ? given : mat3(cross(linear[1], linear[2]), cross(linear[2], linear[0]), cross(linear[0], linear[1])) * given;
	uv = element(draw + DRAW_UV, index, vec4(0.0)).xy;
	color = element(draw + DRAW_COLOR, index, vec4(1.0));
	gl_Position = to_screen * in_scene;
}
