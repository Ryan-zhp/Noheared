shader_type canvas_item;
// 在真实房间多边形内绘制不透明的冷色底片，不采样现场内容。
uniform vec2 origin;
uniform vec2 span;
uniform vec2 mouth;
uniform vec2 axis;
uniform float half_width;
uniform bool grain;
varying vec2 point;
void vertex(){point=VERTEX;}
float hash(vec2 q){
	vec3 p=fract(q.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float wash(vec2 p){
	vec2 v=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(v),hash(v+vec2(1.,0.)),f.x),mix(hash(v+vec2(0.,1.)),hash(v+1.),f.x),f.y);
}
void fragment(){
	vec2 uv=(point-origin)/max(span,vec2(1.));
	float tone=.65*wash(point/45.)+.35*wash(point/14.);
	vec3 c=mix(vec3(.038,.061,.078),vec3(.102,.154,.168),tone*.72+uv.y*.15);
	if(length(axis)>.1){
		vec2 p=point-mouth;
		float x=max(0.,dot(p,axis));
		float y=abs(dot(p,vec2(-axis.y,axis.x))-.12*x);
		float beam=1.-smoothstep(half_width+x*.09,half_width+2.+x*.37,y);
		c+=vec3(.30,.207,.115)*beam*exp(-length(p)/70.)*step(0.,dot(p,axis));
		c+=vec3(.07,.087,.09)*exp(-length(p)/99.);
	}
	COLOR=vec4(c+(grain?.029*(hash(floor(point*2.))-.5):0.),COLOR.a);
}
