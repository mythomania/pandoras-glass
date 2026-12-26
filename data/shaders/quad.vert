layout(location = 0) flat out uint item;

void main() {
	uint at = uint(items) + ITEM * uint(gl_InstanceIndex);
	vec4 quad = vec4(uintBitsToFloat(records[at + ITEM_QUAD]), uintBitsToFloat(records[at + ITEM_QUAD_Y0]),
		uintBitsToFloat(records[at + ITEM_QUAD_X1]), uintBitsToFloat(records[at + ITEM_QUAD_Y1]));
	vec2 corner = vec2(gl_VertexIndex & 1, gl_VertexIndex >> 1);
	vec2 place = mix(quad.xy, quad.zw, corner) - vec2(x, y);
	gl_Position = vec4(place / vec2(width, height) * 2.0 - 1.0, 0.0, 1.0);
	item = at;
}
