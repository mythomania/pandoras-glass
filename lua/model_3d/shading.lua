-- How the surface of a model gets its color, as shader text that both ways to the pixels put into their fragment
-- shader: the GPU's (data/shaders/solid.frag, by lua/gpu/from_khronos/shaders.lua) and a browser's. It is written in what
-- GLSL 4.50 and GLSL ES 3.00 share.
--
--   shading.glsl: from_srgb(c), to_srgb(c): IEC 61966-2-1
--     surface(...) -> the color of a fragment as it's stored: encoded as sRGB and multiplied with its alpha
--       base: the material's color in linear light, not multiplied with alpha. normal: (0, 0, 0) for a part without
--       normals, which is then lit flat, as glTF asks for. place, eye, light: in the scene; light is toward the light
-- LIGHT: the usual light, as a model_3d.camera's Projection has one: toward it, its intensity, and the ambient light from above and below.
return { LIGHT = { -0.371, 0.743, 0.557, 0.8, 0.35, 0.15 }, glsl = [[
vec3 from_srgb(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }

vec4 surface(vec4 base, bool is_masked, float cutoff, bool is_blended, bool is_unlit, bool is_front, vec3 place, vec3 normal, vec3 eye, vec3 light, float light_much, float around_above, float around_below) {
	if (is_masked && base.a < cutoff) discard;
	if (!is_blended) base.a = 1.0;

	vec3 lit = base.rgb;
	if (!is_unlit) {
		vec3 to_eye = normalize(eye - place);
		vec3 flat_one = cross(dFdx(place), dFdy(place));
		vec3 n = normal == vec3(0.0) ? flat_one : normal;
		n = dot(n, n) > 0.0 ? normalize(n) : to_eye;
		if (normal == vec3(0.0) ? dot(n, to_eye) < 0.0 : !is_front) n = -n;
		float direct = max(dot(n, light), 0.0) * light_much;
		lit *= direct + mix(around_below, around_above, n.y * 0.5 + 0.5);
	}
	base.a = clamp(base.a, 0.0, 1.0);
	return vec4(to_srgb(clamp(lit, 0.0, 1.0)) * base.a, base.a);
}
]] }
