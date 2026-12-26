layout(location = 0) out vec4 result;

// Each pixel is the mean of a block of the picture, for smooth edges: of the stored values, which are premultiplied, so that an edge
// against nothing doesn't get darker. `clears` is how many pixels a block is wide and high: the triangle over everything is drawn with it.
void main() {
	ivec2 corner = ivec2(gl_FragCoord.xy) * clears;
	vec4 sum = vec4(0.0);
	for (int y = 0; y < int(MOST_SHRINK); y++) {
		if (y >= clears) break;
		for (int x = 0; x < int(MOST_SHRINK); x++) {
			if (x >= clears) break;
			sum += texelFetch(picture, corner + ivec2(x, y), 0);
		}
	}
	result = sum / float(clears * clears);
}
