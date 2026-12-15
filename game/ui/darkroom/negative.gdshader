shader_type canvas_item;
// 教学案未显影区域。不读取场景贴图，暗部不会透出人物或陈设。
uniform vec2 threshold;
uniform float half_width;
uniform float wall_height;
uniform bool grain = true;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

float fleck(vec2 q) {
	vec3 p = fract(q.xyx * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float wash(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(fleck(a),fleck(a+vec2(1.,0.)),f.x),
		mix(fleck(a+vec2(0.,1.)),fleck(a+1.),f.x),f.y);
}

void fragment() {
	// 教学案两室镜像，以各自的门槛为原点。深处保留冷色，暖光只染近处。
	vec2 p = point-threshold;
	float x = abs(p.x);
	float y = p.y;
	float paper = .56*wash(point/vec2(69.,43.))+.29*wash(point/17.)+.15*wash(point/5.)-.5;
	float stipple = grain ? fleck(floor(point*2.))-.5 : 0.;
	float edge = min(min(x,380.-x),150.-abs(y));
	float arch = 1.-smoothstep(half_width-1.,half_width+2.,abs(y));
	float wall = exp(-max(0.,edge)/11.)*(1.-arch*(1.-step(30.,x)));
	float distance_to_door = length(vec2(x*.86,y*1.18));
	float penumbra = exp(-distance_to_door/162.);
	vec3 color = mix(vec3(.030,.046,.064),vec3(.132,.201,.222),penumbra);
	color += vec3(.043,.062,.061)*paper;
	color += vec3(.026,.044,.047)*exp(-abs(edge-12.)/18.);
	color *= 1.-.59*wall;
	// 窄门投下不对称的软边梯形；随距离散开，不做烟雾动画。
	float feather = 1.3+.116*x;
	float aperture = half_width+.218*x;
	float beam = 1.-smoothstep(aperture-feather,aperture+feather,abs(y-.19*x+paper*x*.042));
	float falloff = exp(-x/86.)*(1.-smoothstep(120.,310.,x));
	color += vec3(.31,.201,.092)*beam*falloff*(.9+paper*.32);
	color += vec3(.14,.081,.023)*exp(-distance_to_door/59.);
	// 后墙与窗口只有反光和轮廓。墙面高度随正交投影变化。
	float window_x = p.x>0. ? 203. : 295.;
	float window_width = p.x>0. ? 23. : 56.;
	float depth = y+150.;
	float glass = 1.-smoothstep(.5,1.25,abs(x-window_x+depth*.37)/(window_width+max(depth,0.)*.2));
	if (depth<0.) {
		color = vec3(.073,.112,.126)*(.9+.16*paper-.34*abs(2.*depth/wall_height+1.));
		color += vec3(.026,.032,.033)*glass;
	} else {
		color += vec3(.056,.081,.084)*glass*exp(-depth/48.);
	}
	COLOR = vec4(color+.032*stipple,COLOR.a);
}
