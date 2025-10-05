shader_type sky;

// Performance option - comment out to disable star twinkling
#define USE_TWINKLE

// ===== SKY =====
group_uniforms sky;
uniform vec3 sky_color: source_color = vec3(0.0, 0.0, 0.0); // Pure black (no atmosphere on moon)

// ===== STARS =====
group_uniforms stars;
uniform vec3 star_base_color: source_color = vec3(1.0, 1.0, 1.0);
uniform float star_hue_offset: hint_range(0., 1.) = 0.3;
uniform float star_intensity: hint_range(0., 0.2) = 0.05;
uniform float star_brightness: hint_range(0., 5.) = 2.0;
#ifdef USE_TWINKLE
uniform float star_twinkle_speed: hint_range(0.0, 2.0) = 0.3;
uniform float star_twinkle_intensity: hint_range(0.0, 1.0) = 0.15;
#endif

group_uniforms star_layers;
uniform float layer_scale: hint_range(0., 60.) = 25.;
uniform float layer_scale_step: hint_range(0., 40.) = 12.;
uniform int layers_count: hint_range(0, 12) = 4;

// ===== SUN =====
group_uniforms sun;
uniform bool sun_enabled = true;
uniform vec3 sun_direction = vec3(0.5, 0.3, -0.8);
uniform vec3 sun_color: source_color = vec3(1.0, 0.95, 0.8);
uniform float sun_size: hint_range(0.01, 0.5) = 0.04;
uniform float sun_corona_size: hint_range(0.0, 0.3) = 0.08;
uniform float sun_corona_intensity: hint_range(0.0, 1.0) = 0.3;
uniform float sun_intensity: hint_range(0., 10.) = 5.0;

// ===== EARTH =====
group_uniforms earth;
uniform bool earth_enabled = true;
uniform vec3 earth_direction = vec3(-0.3, 0.8, 0.5);
uniform vec3 earth_color: source_color = vec3(0.2, 0.5, 0.9);
uniform vec3 earth_cloud_color: source_color = vec3(0.9, 0.95, 1.0);
uniform vec3 earth_land_color: source_color = vec3(0.15, 0.4, 0.2);
uniform float earth_size: hint_range(0.05, 0.5) = 0.15;
uniform float earth_glow_size: hint_range(0.0, 0.2) = 0.03;
uniform float earth_glow_intensity: hint_range(0.0, 2.0) = 0.8;
uniform float earth_rotation_speed: hint_range(0.0, 1.0) = 0.02;
uniform float earth_cloud_density: hint_range(0.0, 1.0) = 0.5;

// ===== UTILITY FUNCTIONS =====

// Hue shift function
vec3 hue(vec3 input, float offset) {
	vec4 k = vec4(0., -1./3., 2./3., -1.);
	vec4 p = mix(vec4(input.bg, k.wz), vec4(input.gb, k.xy), step(input.b, input.g));
	vec4 q = mix(vec4(p.xyw, input.r), vec4(input.r, p.yzx), step(p.x, input.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.e-10;
	vec3 hsv = vec3(abs(q.z + (q.w - q.y) / (6. * d + e)), d / (q.x + e), q.x);

	float hue_val = hsv.x + offset;
	hsv.x = fract(hue_val);

	vec4 k2 = vec4(1., 2./3., 1./3., 3.);
	vec3 p2 = abs(fract(hsv.xxx + k2.xyz) * 6. - k2.www);
	return hsv.z * mix(k2.xxx, clamp(p2 - k2.xxx, 0., 1.), hsv.y);
}

// Hash function
vec3 hash(vec3 x) {
	x = vec3(dot(x, vec3(127.1, 311.7, 74.7)),
			 dot(x, vec3(269.5, 183.3, 246.1)),
			 dot(x, vec3(113.5, 271.9, 124.6)));
	return fract(sin(x) * 43758.5453123);
}

// Voronoi for stars
vec2 voronoi(in vec3 x) {
	vec3 p = floor(x);
	vec3 f = fract(x);
	
	float res = 100.;
	float id = 0.;
	
	for (float k = -1.; k <= 1.; k += 1.) {
		for (float j = -1.; j <= 1.; j += 1.) {
			for (float i = -1.; i <= 1.; i += 1.) {
				vec3 b = vec3(i, j, k);
				vec3 r = vec3(b) - f + hash(p + b);
				float d = dot(r, r);
				if (d < res) {
					res = d;
					id = dot(p + b, vec3(0., 57., 113.));
				}
			}
		}
	}
	
	return vec2(sqrt(res), id);
}

// Simple noise for Earth clouds
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	
	float a = hash(vec3(i, 0.0)).x;
	float b = hash(vec3(i + vec2(1.0, 0.0), 0.0)).x;
	float c = hash(vec3(i + vec2(0.0, 1.0), 0.0)).x;
	float d = hash(vec3(i + vec2(1.0, 1.0), 0.0)).x;
	
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Rotate vector
vec3 rotate_y(vec3 v, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

void sky() {
	// Start with black lunar sky
	COLOR = sky_color;
	vec3 view_dir = normalize(EYEDIR);
	
	// ===== RENDER STARS =====
	for (int i = 0; i < layers_count; i++) {
		vec3 pos = view_dir * (layer_scale + float(i) * layer_scale_step);
		vec2 layer = voronoi(pos);
		
		vec3 rand = hash(vec3(layer.y));
		
		#ifdef USE_TWINKLE
			float twinkle = sin(TIME * PI * star_twinkle_speed + rand.x * TAU);
			twinkle *= star_twinkle_intensity;
			float star = smoothstep(star_intensity + star_intensity * twinkle, 0., layer.x);
		#else
			float star = smoothstep(star_intensity, 0., layer.x);
		#endif
		
		vec3 star_color = star * hue(star_base_color, rand.y * star_hue_offset) * star_brightness;
		COLOR += star_color;
	}
	
	// ===== RENDER SUN =====
	if (sun_enabled) {
		vec3 sun_dir = normalize(sun_direction);
		float sun_dot = dot(view_dir, sun_dir);
		
		// Sun disk
		float sun_disk = smoothstep(sun_size, sun_size * 0.95, acos(sun_dot));
		
		// Sun corona/glow
		float corona = smoothstep(sun_size + sun_corona_size, sun_size, acos(sun_dot));
		corona *= sun_corona_intensity;
		
		vec3 sun_contribution = sun_color * (sun_disk * sun_intensity + corona);
		COLOR += sun_contribution;
	}
	
	// ===== RENDER EARTH =====
	if (earth_enabled) {
		vec3 earth_dir = normalize(earth_direction);
		float earth_dot = dot(view_dir, earth_dir);
		float earth_angle = acos(earth_dot);
		
		// Earth disk
		float earth_disk = smoothstep(earth_size, earth_size * 0.99, earth_angle);
		
		if (earth_disk > 0.01) {
			// Calculate UV coordinates on Earth sphere
			vec3 up = vec3(0., 1., 0.);
			vec3 right = normalize(cross(up, earth_dir));
			up = cross(earth_dir, right);
			
			vec3 relative_pos = view_dir - earth_dir * earth_dot;
			float u = dot(relative_pos, right) / earth_size;
			float v = dot(relative_pos, up) / earth_size;
			
			// Rotate for Earth rotation effect
			float rotation = TIME * earth_rotation_speed;
			vec2 uv = vec2(u, v);
			float angle = rotation + atan(uv.y, uv.x);
			float radius = length(uv);
			uv = vec2(cos(angle), sin(angle)) * radius;
			
			// Generate continents and oceans
			float land_pattern = noise(uv * 8.0 + vec2(TIME * 0.01, 0.0));
			land_pattern += noise(uv * 16.0) * 0.5;
			land_pattern /= 1.5;
			
			// Cloud layer
			float clouds = noise(uv * 12.0 + vec2(TIME * earth_rotation_speed * 1.5, 0.0));
			clouds += noise(uv * 24.0) * 0.5;
			clouds = smoothstep(1.0 - earth_cloud_density, 1.0, clouds);
			
			// Mix land and ocean colors
			vec3 earth_surface = mix(earth_color, earth_land_color, smoothstep(0.45, 0.55, land_pattern));
			
			// Add clouds
			vec3 earth_final = mix(earth_surface, earth_cloud_color, clouds * 0.7);
			
			// Add atmospheric glow at edges
			float edge_fade = smoothstep(earth_size * 0.9, earth_size * 0.6, earth_angle);
			earth_final *= edge_fade;
			
			COLOR += earth_final * earth_disk;
			
			// Earth atmospheric glow
			float glow = smoothstep(earth_size + earth_glow_size, earth_size, earth_angle);
			glow *= earth_glow_intensity;
			glow *= (1.0 - earth_disk); // Only glow outside the disk
			COLOR += earth_color * glow * 0.5;
		}
	}
}