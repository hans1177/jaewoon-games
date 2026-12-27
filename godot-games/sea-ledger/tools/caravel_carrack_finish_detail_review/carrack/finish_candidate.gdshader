// 배 표면: 원래 색(정점 색·그림)은 그대로 두고 재질을 입힌다. 갈색=널빤지(결·이음매·못), 밝은 무채색=돛천(천 결·솔기·얼룩·비치는 빛·펄럭임), 물에 닿는 곳=젖은 색과 물이끼
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap;
uniform bool vcol = false;
uniform bool srgb_v = true;
// 0 legacy fallback, 1 hull/deck, 2 sail or sailshade, 3 rope, 4 trim/tar, 5 flag, 6 fitting, 8 mast timber, 9 raised dry deck, 10 decor, 11 windows, 12 hull tar.
// 1 mixed square/lateen source components, 2 lateen-only. Exact carrack source only.
uniform int surface_role = 0;
uniform int sail_profile = 0;
uniform int sail_edge_mode=0; // exact main cloth=1, exact bright cloth=2; sailshade/other roles=0
uniform sampler2D edge_atlas : filter_linear, repeat_disable;
// Explicit source role supplies a projected texture when true UV color is absent.
uniform bool sample_source_skin = true;
uniform bool source_has_normals = true;
// Private fixture can hold a deterministic phase; live candidate default is TIME.
uniform float preview_flutter_time = -1.0;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cloth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform mat4 to_ship;
uniform float finish_detail = 0.0; // Optional 0..1, default preserves previous review.
uniform float worn = 0.0;      // 해적선처럼 낡은 정도
uniform vec3 sail_dye : source_color = vec3(1.0);   // 돛 물들이기(해적: 검붉음)
varying vec3 lp; varying vec3 ln; varying vec3 vc;
varying float source_x;
varying vec3 source_local;
float n1(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 k = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y); }
float is_sail(vec3 c, float y) { float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)); return smoothstep(0.40, 0.55, hi) * (1.0 - smoothstep(0.34, 0.52, (hi - lo) / max(hi, 0.01))) * smoothstep(1.5, 3.0, y); }
void vertex() {
	source_x = VERTEX.x;
 source_local=VERTEX;
	lp = (to_ship * vec4(VERTEX, 1.0)).xyz; ln = normalize((to_ship * vec4(NORMAL, 0.0)).xyz);
	vc = vcol ? (srgb_v ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb) : vec3(1.0);
	float s = surface_role == 2 ? 1.0 : ((surface_role == 0 && vcol) ? is_sail(vc * tint.rgb, lp.y) : 0.0);
	bool square = sail_profile == 1 && source_x < 1.24;
	vec3 sail_axis = square ? vec3(0.0,0.0,1.0) : vec3(1.0,0.0,0.0);
	vec3 flutter_direction = (surface_role == 2 && !source_has_normals) ? normalize((inverse(to_ship) * vec4(sail_axis,0.0)).xyz) : NORMAL;
	float t = preview_flutter_time >= 0.0 ? preview_flutter_time : TIME;
	// Static material-only candidate. No vertex displacement.
}
float cloth_edge(vec3 p, int mode, out float sun_height){
 sun_height=0.0;
 if(mode==0)return 0.0;
 int tile=5;
 if(mode==1){
  if(p.x< -5.0){tile=p.y<15.2?0:1;}
  else if(p.x<1.24){tile=p.y<19.3?2:3;}
  else {tile=4;}
 }
 vec4 bounds=vec4(3.71,4.18,20.8,15.28);
 if(tile==0)bounds=vec4(-7.30,7.953,7.30,14.909);
 if(tile==1)bounds=vec4(-5.9434,15.464,5.9434,21.643);
 if(tile==2)bounds=vec4(-6.586,10.032,6.586,18.836);
 if(tile==3)bounds=vec4(-5.3651,19.776,5.3651,27.572);
 if(tile==4)bounds=vec4(1.13,7.12,18.22,29.539);
 vec2 axis=vec2(tile<4?p.z:p.x,p.y);
 vec2 uv=(axis-bounds.xy)/(bounds.zw-bounds.xy);
 sun_height=clamp(uv.y,0.0,1.0);
 uv=clamp(uv,vec2(.001953125),vec2(.998046875));
 vec2 tile_xy=vec2(float(tile%3),float(tile/3));
 return texture(edge_atlas,(uv+tile_xy)/vec2(3.0,2.0)).r;
}
void fragment() {
	// Existing triplanar photo does NOT imply source UVs. Use source tint when there is none.
	vec3 c = (sample_source_skin ? texture(skin, UV).rgb : vec3(1.0)) * tint.rgb * vc;
	float sail = surface_role == 2 ? 1.0 : (surface_role == 0 ? is_sail(c, lp.y) : 0.0);
	// Flags use cloth but never sailor-specific dye or sail lighting. Rope and trim have no plank seams.
	float fabric = max(sail, surface_role == 5 ? 1.0 : 0.0);
	float plank = surface_role <= 1 || surface_role == 9 ? 1.0 : 0.0;
	float hull_wet = surface_role <= 1 || surface_role == 12 ? 1.0 : 0.0;
	// Exact caravel has no NORMAL accessor. Derive face direction from the same rendered vertices.
	vec3 face_local = cross(dFdx(lp), dFdy(lp));
	vec3 nlocal = source_has_normals ? ln : normalize(face_local + vec3(0.000001));
	vec3 a = abs(nlocal);
	// 널빤지: 옆면은 위아래로 쌓고, 갑판은 앞뒤로 깐다
	bool deck = a.y > 0.62;
	vec2 q = deck ? vec2(lp.x, lp.z) : (a.x > a.z ? vec2(lp.z, lp.y) : vec2(lp.x, lp.y));
	float w = deck ? 0.25 : 0.39; float row = floor(q.y / w); float off = fract(sin(row * 12.9) * 43758.5) * 5.0; float col = floor((q.x + off) / 4.2);
	float id = fract(sin(row * 78.2 + col * 37.7) * 43758.5);
	vec2 e = vec2(abs(fract((q.x + off) / 4.2) - 0.5) * 2.0, abs(fract(q.y / w) - 0.5) * 2.0);
	float fw = fwidth(q.y / w) * 2.0 + 0.001;
	float jitter=(n1(vec2(q.x*2.55,row*.67))-.5)*.022;
	float gap=max(smoothstep(.943-fw,.985,e.y+jitter),smoothstep(.991,.998,e.x))*clamp(1.0-fw*1.2,0.0,1.0);
	float edge_wear=smoothstep(.77,.91,e.y+jitter)*(1.0-gap)*smoothstep(.52,.79,n1(vec2(q.x*3.9,row*.73)));
	float grain_row=floor(id*16.0);
	float grain_v=(grain_row+.5)/16.0+(fract(q.y/w)-.5)*.020;
	vec2 wuv=vec2(q.x*.42+id*3.0,grain_v);
	vec3 wt = texture(wood, wuv).rgb; float wl = dot(wt, vec3(0.33)) * 2.3;
	float W=surface_role==1||surface_role==9?worn:0.0;
	float lum=dot(c,vec3(.30,.59,.11));
	vec3 oak=mix(c,vec3(lum)*vec3(1.10,.99,.86),.60*min(W+.24,1.0));
	oak*=mix(1.0,.81,smoothstep(.24,.68,lum));
	vec3 wd=oak*mix(.52,1.10,clamp(wl,0.0,1.0))*mix(.79,1.12,id)*mix(1.0,.62,gap);
	wd*=mix(.92,1.07,n1(vec2(q.x*.29,q.y*.55)));
	wd=mix(wd,oak*vec3(1.13,1.07,.94),edge_wear*W*.19);
	float nail = (1.0 - smoothstep(0.02, 0.035, length(vec2((e.x - 0.95) * 2.1, (abs(fract(q.y / w) - 0.5) - 0.22) * w)))) * clamp(1.0 - fw * 3.0, 0.0, 1.0);
	wd *= 1.0 - 0.6 * nail;
	wd=mix(wd,wd*vec3(.78,.73,.67),W*smoothstep(.45,.82,n1(vec2(q.x*.70,lp.y*.40))));
	// 젖은 띠와 물이끼
	float tide = lp.y + (n1(vec2(lp.z * 0.8, 1.0)) - 0.5) * 0.7;
	float wet = (1.0 - smoothstep(0.25, 0.95, tide)) * hull_wet;
	// Explicit hull only: lower damp grain, not an opaque black/moss stripe.
	if(surface_role==1){
		float damp=wet*(.37+.17*n1(vec2(lp.x*.45,lp.y*.70)));
		wd=mix(wd,wd*vec3(.67,.64,.59),damp);
		float algae=wet*W*.12*smoothstep(.63,.88,n1(vec2(lp.x*.85,lp.y*1.3)));
		wd=mix(wd,wd*vec3(.74,.82,.65),algae);
	}else if(surface_role==0){
		wd=mix(wd,wd*vec3(.42,.44,.44),wet);
		wd=mix(wd,vec3(.05,.08,.035),(1.0-smoothstep(-.25,.45,tide))*(.45+.35*n1(lp.zy*3.0))*hull_wet);
	}
	// 돛천
	bool square_sail = sail_profile == 1 && source_x < 1.24;
	vec2 sq = vec2(surface_role == 2 ? (square_sail ? lp.z : lp.x) : (a.z > a.x ? lp.x : lp.z), lp.y);
	float panel_width = square_sail ? 1.22 : 1.14;
	float seam_dist = abs(fract(sq.x / panel_width + 0.5) - 0.5) * panel_width;
	float seam = surface_role == 0 ? smoothstep(0.965, 0.99, abs(fract(sq.x / 0.85) - 0.5) * 2.0) * clamp(1.0 - fwidth(sq.x) * 3.0, 0.0, 1.0) : 1.0 - smoothstep(0.012, 0.012 + max(fwidth(sq.x), 0.008), seam_dist);
	float reef_dist = abs(fract(sq.y / 2.6 + 0.5) - 0.5) * 2.6;
	float reef = surface_role == 0 ? smoothstep(0.97, 0.995, abs(fract(sq.y / 2.6) - 0.5) * 2.0) : 0.0; // no invented regular reef grid on explicitly classified cloth
	float stain = n1(sq * 0.45) * 0.6 + n1(sq * 1.7 + 4.0) * 0.4;
	vec3 sail_base = surface_role == 2 ? mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))), 0.22) : c;
	vec3 sc = surface_role == 0 ? c * mix(0.70, 0.92, dot(texture(cloth, sq * 0.8).rgb, vec3(0.33)) * 1.6) * mix(vec3(0.80, 0.72, 0.58), vec3(1.02), smoothstep(0.22, 0.62, stain)) * (1.0 - 0.20 * seam - 0.12 * reef) : sail_base * mix(0.76, 0.91, dot(texture(cloth, sq * 0.8).rgb, vec3(0.33)) * 1.6) * mix(vec3(0.94, 0.92, 0.89), vec3(1.0), smoothstep(0.22, 0.62, stain)) * (1.0 - 0.10 * seam - 0.03 * reef);
	float panel_seed=n1(vec2(floor(sq.x/panel_width+.5),7.0));
	float age=surface_role==2?worn:0.0;
	sc=mix(sc,sc*vec3(.79,.75,.65),age*.40*smoothstep(.49,.83,stain));
	sc=mix(sc,sc*vec3(1.04,1.03,.98),age*.24*panel_seed)*sail_dye;
 // Exact source-projected boundary wear and sun fade, no alpha or vertex changes.
 float sun_height=0.0;
 float cloth_boundary=cloth_edge(source_local,surface_role==2?sail_edge_mode:0,sun_height);
 float fade=smoothstep(.25,.90,sun_height)*(.58+.42*n1(sq*.18+vec2(2.0,6.0)));
 float fibres=0.5+0.5*sin(sq.x*79.0+sq.y*91.0+n1(sq*2.1)*2.0);
 float stitch=(sail_edge_mode==0?0.0:seam)*(1.0-smoothstep(.21,.41,abs(fract(sq.y*18.0)-.5)));
 sc=mix(sc,sc*vec3(1.065,1.045,1.015),age*.35*fade);
 sc=mix(sc,sc*vec3(.89,.86,.81),age*cloth_boundary*(.16+.10*fibres));
 sc=mix(sc,sc*vec3(1.06,1.04,1.00),age*cloth_boundary*fibres*.10);
 sc*=1.0-age*stitch*.045;

	// Supplemental weathering only on source-pinned timber and cloth roles.
	// Existing licensed photo maps supply physical grain; no new raster or artificial dirt overlay.
	float finish_amount = clamp(finish_detail,0.0,1.0);
	float timber_finish = 0.0;
	float linen_finish = 0.0;
	if (finish_amount > 0.0) {
		if (surface_role == 1 || surface_role == 9) {
			timber_finish=finish_amount*clamp(W,0.0,1.0);
			// Long grain from existing photo strip, contrast bounded in daylight.
			float grain_detail=clamp(dot(texture(wood,wuv+vec2(.071,.0012)).rgb,vec3(.30,.59,.11))*2.0-0.62,-.30,.30);
			float grain_visibility=1.0-smoothstep(.12,.65,length(fwidth(wuv)));
			wd*=1.0+timber_finish*grain_detail*grain_visibility*.24;
			// Soft sun-bleached abrasion on rubbed plank edge; breaks coherently along grain.
			float scuffed=smoothstep(.48,.82,n1(vec2(q.x*.73,row*.43)+vec2(19.0,11.0)));
			float rub=edge_wear*scuffed*(1.0-wet*.65);
			wd=mix(wd,wd*vec3(1.15,1.12,1.07),timber_finish*rub*.50);
			// Sparse light salt streaks only where lower boat is damp, no black stripe.
			float salt=smoothstep(.60,.86,n1(vec2(lp.x*1.8,lp.y*.18)));
			float residue=wet*(1.0-wet*.58)*salt;
			wd=mix(wd,wd*vec3(1.16,1.14,1.08),timber_finish*residue*.35);
		}
		if (surface_role == 2 && (sail_edge_mode != 0)) {
			linen_finish=finish_amount*clamp(age,0.0,1.0);
			float yarn_visibility=1.0-smoothstep(.2,1.5,length(fwidth(sq*12.0)));
			float warp=sin(sq.x*75.3982237);
			float weft=sin(sq.y*81.681409);
			float weave=warp*weft*yarn_visibility;
			sc*=1.0+linen_finish*weave*.035; // optical yarn only, no opacity/geometry changes.
			float worn_edge=clamp(cloth_boundary,0.0,1.0);
			float edge_irregular=smoothstep(.22,.81,n1(sq*2.5+vec2(7.0,3.0)));
			sc=mix(sc,sc*vec3(1.09,1.075,1.045),linen_finish*worn_edge*edge_irregular*.38);
			sc=mix(sc,sc*vec3(.91,.90,.875),linen_finish*worn_edge*(1.0-edge_irregular)*.32);
			// Gentle panel fading differs between square and lateen using exact earlier source projection.
			sc=mix(sc,sc*vec3(1.11,1.08,1.045),linen_finish*fade*.44);
		}
	}
	// Distinct coarse hemp, tarred timber, and small fittings.
	float hemp_fibre = 0.78 + 0.28 * texture(cloth, vec2(q.x * 3.8, q.y * 8.0)).r;
	float trim_grain = 0.72 + 0.39 * texture(wood, vec2(q.x * 0.5, q.y * 0.28)).r;
	vec2 mast_uv = vec2(lp.y * 0.30, (lp.x + lp.z) * 0.45);
	float mast_grain = 0.68 + 0.44 * texture(wood, mast_uv).r;
	vec3 timber=mix(c,vec3(dot(c,vec3(.30,.59,.11)))*vec3(1.08,1.0,.90),.44*worn);
	vec3 non_plank=surface_role==3?mix(c,vec3(dot(c,vec3(.30,.59,.11))),.22*worn)*hemp_fibre:(surface_role==4?timber*trim_grain*.88:(surface_role==8?timber*mast_grain:c));
	vec3 flag_cloth = c * mix(0.82, 1.07, texture(cloth, sq * 1.05).r);
	vec3 dry_deck = wd * vec3(1.03,0.98,0.90);
	vec3 tar=timber*mix(.65,.91,texture(wood,vec2(q.x*.42,q.y*.24)).r)*mix(1.0,.85,wet);
	ALBEDO = surface_role == 9 ? dry_deck : (surface_role == 12 ? tar : (surface_role == 11 ? c * vec3(0.83,0.78,0.63) : (surface_role == 10 ? c : (surface_role == 5 ? flag_cloth : (surface_role >= 3 ? non_plank : mix(wd, sc, sail))))));
	if (source_has_normals) {
		NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	} else {
		vec3 face_view = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)) + vec3(0.000001));
		NORMAL = face_view.z >= 0.0 ? face_view : -face_view;
	}
	vec3 nt = mix(texture(wood_n, wuv).xyz, texture(cloth_n, sq * 0.8).xyz, fabric) * 2.0 - 1.0;
	if (surface_role == 3) { nt = texture(cloth_n, vec2(q.x * 3.8, q.y * 8.0)).xyz * 2.0 - 1.0; }
	if (surface_role == 4) { nt = texture(wood_n, vec2(q.x * 0.5, q.y * 0.28)).xyz * 2.0 - 1.0; }
	if (surface_role == 6) { nt = vec3(0.0, 0.0, 1.0); }
	if (surface_role == 8) { nt = texture(wood_n, mast_uv).xyz * 2.0 - 1.0; }
	if (surface_role == 10 || surface_role == 11) { nt = vec3(0.0,0.0,1.0); }
	if (surface_role == 12) { nt = texture(wood_n, vec2(q.x * 0.4, q.y * 0.22)).xyz * 2.0 - 1.0; }
	vec3 up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4((inverse(to_ship) * vec4(deck ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), 0.0)).xyz, 0.0)).xyz);
	vec3 si = normalize(cross(up, NORMAL) + vec3(0.0001));
	NORMAL = normalize(NORMAL + si * nt.x * (0.30+0.025*W) + up * (nt.y * (0.30+0.025*W) - sign(fract(q.y / w) - 0.5) * gap * 0.19 * (1.0 - fabric) * plank));
	ROUGHNESS = mix(mix(.88+W*.10,.62,wet*.55), 0.96, fabric);
	if (surface_role == 3) { ROUGHNESS = 0.92; }
	if (surface_role == 4 || surface_role == 12) { ROUGHNESS = 0.88; }
	if (surface_role == 11) { ROUGHNESS = 0.52; }
	if (finish_amount > 0.0) {
		// Preserve role-specific gloss; only the source-pinned wood/linen is roughened.
		ROUGHNESS=clamp(ROUGHNESS+timber_finish*(.045+.018*edge_wear*(1.0-wet)),0.0,1.0);
		ROUGHNESS=clamp(ROUGHNESS+linen_finish*.025,0.0,1.0);
	}
	SPECULAR = mix(0.35, 0.15, fabric);
	BACKLIGHT = (surface_role == 0 ? vec3(0.42, 0.36, 0.26) : vec3(0.20, 0.18, 0.13)) * sail;
}

