layout(location = 0) flat out uint item;

void main() {
	uint at = uint(items) + ITEM * uint(gl_InstanceIndex);
	vec4 quad = vec4(uintBitsToFloat(records[at + ITEM_QUAD]), uintBitsToFloat(records[at + ITEM_QUAD_Y0]),
		uintBitsToFloat(records[at + ITEM_QUAD_X1]), uintBitsToFloat(records[at + ITEM_QUAD_Y1]));
	vec2 corner = vec2(gl_VertexIndex & 1, gl_VertexIndex >> 1);
	// All pixels of the target that something of it may be in.
	quad += vec4(-unit, -unit, unit, unit);
	vec2 own = mix(quad.xy, quad.zw, corner);
	vec2 place = vec2(forth_a * own.x + forth_c * own.y + forth_e, forth_b * own.x + forth_d * own.y + forth_f) - vec2(x, y);
	gl_Position = vec4(place / vec2(width, height) * 2.0 - 1.0, 0.0, 1.0);
	item = at;
}
