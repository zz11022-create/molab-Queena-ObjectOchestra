// Original shaders ported from the approved Object Orchestra prototype.
// Inferno's existing whiteNoise/shimmer remain in their own licensed files.
#include <metal_stdlib>
using namespace metal;

// SwiftUI color effects output linear sRGB; the WebGL prototype outputs sRGB bytes.
static float3 ooLinear(float3 c) {
    c=clamp(c,0.0,1.0);
    return select(c/12.92,pow((c+.055)/1.055,float3(2.4)),c>float3(.04045));
}
static float ooHash(float2 p) { return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453); }
static float ooNoise(float2 p) {
    float2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(ooHash(i),ooHash(i+float2(1,0)),f.x),mix(ooHash(i+float2(0,1)),ooHash(i+1),f.x),f.y);
}
[[ stitchable ]] half4 orchestraMist(float2 position, half4 color, float2 size, float time, float mode, float ripple) {
    float2 p=(float2(position.x,size.y-position.y)/max(size,float2(1))-.5)*float2(.85,2.2),q=p;
    float r=length((p-float2(-.1,.2))*float2(1,.7));
    float wave=sin(r*25-time*4+sin(p.y*5+time)*1.3);
    p+=ripple*.025*float2(wave,sin(r*22-time*3));
    float a=ooNoise(p+float2(time*.07,-time*.03));
    float b=ooNoise(p*1.4+float2(-time*.05,a));
    float f=ooNoise(p+2.5*float2(a,b));
    float3 c=mix(float3(.49,.65,.85),float3(.74,.68,.85),smoothstep(.2,.65,f));
    c=mix(c,float3(.97,.74,.71),smoothstep(.52,.79,f));
    c=mix(c,float3(.94,.89,.68),smoothstep(.66,.86,f));
    c=mix(c,float3(.65,.84,.82),.35*smoothstep(.35,.72,b));
    float bands=.5+.5*sin(r*25-time*4+sin(q.y*5+time)*1.3);
    c=mix(c,c*float3(.79,.85,.97),ripple*.35*pow(bands,3.0));
    c+=ripple*.025*sin(r*25-time*4+1.2);
    float3 pink=mix(float3(.88,.66,.77),float3(.94,.79,.82),smoothstep(.2,.8,f));
    float pearl=ooNoise(q*1.8+float2(a,b));
    pink=mix(pink,float3(.77,.75,.88),.42*smoothstep(.36,.72,pearl));
    float sheen=.5+.5*sin(q.y*12+q.x*5+a*4+time*.12);
    float glint=pow(sheen,5.0)*smoothstep(.28,.7,pearl);
    pink=mix(pink,mix(float3(.68,.82,.91),float3(.79,.89,.78),smoothstep(.3,.7,b)),glint*.43);
    float3 blue=mix(float3(.61,.72,.87),float3(.79,.76,.9),f);
    float3 mint=mix(float3(.73,.84,.8),float3(.88,.89,.81),f);
    float3 page=mix(pink,blue,clamp(mode,0.0,1.0));
    page=mix(page,mint,clamp(mode-1,0.0,1.0));
    c=mix(c,page,mix(.94,.65,clamp(mode,0.0,1.0)));
    c+=(ooHash(floor(position*1.5))-.5)*.065;
    return half4(half3(mix(ooLinear(c),c,.75)),1)*color.a;
}

[[ stitchable ]] half4 orchestraCover(float2 position, half4 color, float2 size, float seed) {
    float2 uv=position/max(size,float2(1));
    float phase=fmod(seed,997.0)/997*6.28;
    int style=int(seed)%4;
    float a=uv.x+.13*sin(uv.y*7+phase)+.04*sin(uv.y*19+phase);
    float b=uv.y+.09*sin(uv.x*8+phase);
    float f;
    float3 c0,c1,c2,c3;
    if(style==0) {
        f=.5+.29*sin(b*17+sin(a*8)*1.6)+.13*sin(a*10+b*12);
        c0=float3(.35,.49,.64);c1=float3(.69,.76,.84);c2=float3(.90,.73,.71);c3=float3(.92,.87,.69);
    } else if(style==1) {
        float r=length(float2((a-.32)*.9,(b-.38)*1.2));
        f=.5+.32*sin(r*32+sin(a*9)*1.1)+.08*sin(b*8);
        c0=float3(.45,.46,.68);c1=float3(.7,.73,.87);c2=float3(.91,.75,.79);c3=float3(.93,.87,.7);
    } else if(style==2) {
        f=.5+.27*sin(a*13+b*5+sin(b*9)*1.4)+.13*cos(b*12-a*7);
        c0=float3(.29,.53,.57);c1=float3(.63,.77,.75);c2=float3(.85,.88,.74);c3=float3(.82,.71,.8);
    } else {
        float r=length(float2((a-.18)*.8,b-.72));
        f=.5+.31*sin(r*29+sin(b*8))+.1*cos(a*10);
        c0=float3(.53,.44,.60);c1=float3(.84,.63,.7);c2=float3(.94,.78,.7);c3=float3(.64,.73,.83);
    }
    float t=clamp(f,0.0,.999)*3;
    float3 c=t<1 ? mix(c0,c1,t) : t<2 ? mix(c1,c2,t-1) : mix(c2,c3,t-2);
    c+=(ooHash(position+seed)-.5)*.09;
    return half4(half3(ooLinear(c)),1)*color.a;
}
