#define BUFFER_SIZE min(iResolution.x, iResolution.y)
#define WORLD_SIZE (float(MAX_STEPS)*STEP_SIZE*max(iResolution.x/iResolution.y, 1.0))
const vec3 camOffset = vec3(536.0, 0.0, -324.0);
const vec3 ta = vec3( 0.0, 5.0, 50.0 );

const int EROSION_OCTAVES = 5;
const float BASE_AMP = 100.0f; 
const float BASE_FREQ = 0.006f; 
const float BASE_LACUNARITY = 2.0f;
const float BASE_GAIN = 0.1f;
const int BASE_OCTAVES = 3;

const float AMP = 10.0f; 
const float EROSION_FREQ = 0.01f; 
const float EROSION_LACUNARITY = 2.0;
const float EROSION_GAIN = 0.5;
const float NORMALIZATION = 0.5;
const float GULLY_WEIGHT = 0.5;
const float CELL_SCALE = 0.7;
const float DETAIL = 1.5;
const int MAX_STEPS = 500;
const float STEP_SIZE = 3.0;
const float PI = 3.1415;

const int MAX_ATTEMPTS = 32;
vec2 hash( in vec2 x ) 
{
    const vec2 k = vec2( 0.3183099, 0.3678794 );
    x = x*k + k.yx;
    return -1.0 + 2.0*fract( 16.0 * k*fract( x.x*x.y*(x.x+x.y)) );
}

// from https://www.shadertoy.com/view/XdXBRH
//name:Noise - Gradient - 2D - Deriv
//Author: iq
//License: MIT
// return gradient noise (in x) and its derivatives (in yz)
vec3 noised( in vec2 p )
{
    vec2 i = floor( p );
    vec2 f = fract( p );

    vec2 u = f*f*f*(f*(f*6.0-15.0)+10.0);
    vec2 du = 30.0*f*f*(f*(f-2.0)+1.0); 
    
    vec2 ga = hash( i + vec2(0.0,0.0) );
    vec2 gb = hash( i + vec2(1.0,0.0) );
    vec2 gc = hash( i + vec2(0.0,1.0) );
    vec2 gd = hash( i + vec2(1.0,1.0) );
    
    float va = dot( ga, f - vec2(0.0,0.0) );
    float vb = dot( gb, f - vec2(1.0,0.0) );
    float vc = dot( gc, f - vec2(0.0,1.0) );
    float vd = dot( gd, f - vec2(1.0,1.0) );

    return vec3( va + u.x*(vb-va) + u.y*(vc-va) + u.x*u.y*(va-vb-vc+vd),   // value
                 ga + u.x*(gb-ga) + u.y*(gc-ga) + u.x*u.y*(ga-gb-gc+gd) +  // derivatives
                 du * (u.yx*(va-vb-vc+vd) + vec2(vb,vc) - va));
}

float smoothStep(float t){
    float n = clamp(t, 0.0, 1.0);
    return 3.0*n*n-2.0*n*n*n;
}

vec3 fbm(vec2 p, int octaves, float frequency, float amplitude, float lacunarity, float gain){
    float freq = frequency;
    float amp = amplitude;
    vec3 res = vec3(0.0);
    for(int o = 0; o < octaves;o++){
        res+=noised(p*freq)*amp*vec3(1.0, freq, freq);
        freq*=lacunarity;
        amp*=gain;
    }
    return res;
}

float inverse_lerp(float a, float b, float v) {
    return (v - a) / (b - a);
}

float ease_out(float t) {
    // Flip by subtracting from one.
    // The saturate function clamps between 0 and 1.
    float v = 1.0 - clamp(t,0.0,1.0);
    // Raise to a power of two and flip back.
    return 1.0 - v * v;
}

float pow_inv(float t, float power) {
    // Flip, raise to the power, and flip back.
    // The saturate function clamps between 0 and 1.
    return 1.0 - pow(1.0 - clamp(t,0.0,1.0), power);
}

mat3 setCamera( in vec3 ro, in vec3 ta, float cr )
{
	vec3 cw = normalize(ta-ro);
	vec3 cp = vec3(sin(cr), cos(cr),0.0);
	vec3 cu = normalize( cross(cw,cp) );
	vec3 cv = normalize( cross(cu,cw) );
    return mat3( cu, cv, cw );
}

vec3 erosion(vec2 p, vec2 grad, float a, float f, float normalization){
    vec2 across = normalize(vec2(grad.y, -grad.x));
    vec2 stripes = vec2(0.0f,0.0f);
    vec2 erosionGrad = vec2(0.0);
    float cellSize = CELL_SCALE/f;
    vec2 pos = p;
    vec2 pCell = floor(p/cellSize);
    float weightSum = 0.0;
    for(int x=-1;x<=2;x++){
        for(int y=-1;y<=2;y++){
            vec2 currCell = pCell + vec2(x,y);
            vec2 randomPoint = (currCell+hash(currCell)*0.5)*cellSize;
            float dist = distance(randomPoint,p);
            float t = dot(p-randomPoint, across);
            vec2 currStripes = vec2(sin(t * f * 2.0 * PI), cos(t * f * 2.0 * PI));
            vec2 currErosionGrad = a*f*2.0*PI*cos(f*t*2.0*PI)*across;
            float weight = exp(-2.0*dist*dist/(cellSize*cellSize));
            weight = max(0.0, weight - 0.01111);
            weightSum += weight;
            stripes+=currStripes*weight;
            erosionGrad+=currErosionGrad*weight;
        }
    }
    stripes/=weightSum;
    erosionGrad/=weightSum;
    float magnitude = length(stripes);
    magnitude = max(1.0 - normalization, magnitude);
    return vec3(a*stripes.x/magnitude,erosionGrad/magnitude);
}

float applyValley(vec2 p, float h){
    float valley = -50.0;
    vec2 forward = ta.xz-camOffset.xz;
    float sideComponent = abs(dot(p-camOffset.xz, normalize(vec2(-forward.y, forward.x))));
    float forwardComponent = dot(p-camOffset.xz, normalize(forward));
    return mix(mix(valley,h,smoothStep(sideComponent/300.0)),h,smoothstep(500.0,600.0, forwardComponent));
}

float map(vec2 p){
    vec3 noiseD = fbm(p, BASE_OCTAVES, BASE_FREQ, BASE_AMP, BASE_LACUNARITY, BASE_GAIN);
    vec2 grad = noiseD.yz;
    float height = noiseD.x;
    float amp = AMP;
    float freq = EROSION_FREQ;
    float baseSlope = length(grad);
    float fadeTarget = inverse_lerp(-0.6*BASE_AMP, 0.6*BASE_AMP, height)* 2.0 - 1.0;
    fadeTarget = clamp(fadeTarget, -1.0, 1.0);
    float mask = ease_out(baseSlope);

    // Make initial slope V-shaped
    vec2 assumedSlope = vec2(0.7,1.0);
    grad = mix(grad, grad / baseSlope * assumedSlope.x, assumedSlope.y);
    
    for(int o = 0;o < EROSION_OCTAVES;o++){
        vec3 erosionRes = erosion(p,grad,amp,freq, NORMALIZATION);
        float fadedStripes = mix(fadeTarget*amp, GULLY_WEIGHT*erosionRes.x, mask);

        // Recover cos component a*f*2.0*PI*cos(f*t*2.0*PI)*across
        vec2 cosTimesAcross = erosionRes.yz/(2.0*PI*freq*amp);

        // Normalizing the cosTimesAcross makes it sign(cos)*Across
        // Unmasked V-shaped gradient to determine next branches
        grad += normalize(cosTimesAcross)*2.0*PI*freq*amp*GULLY_WEIGHT;
        
        height += fadedStripes;
        fadeTarget = fadedStripes/amp;
        
        // Indicates amount of slope from 0-1 (sloping in runevisions code)
        float newMask = ease_out(length(cosTimesAcross));
        mask  = pow_inv(mask,DETAIL)*newMask;
        amp*=EROSION_GAIN;
        freq*=EROSION_LACUNARITY;
    }
    return applyValley(p,height);
}

float binarySearch(vec3 rayOrigin, vec3 rayDir, float t, float step, float e){
    float lowT = t-step;
    float highT = t+step;
    float result;
    for(int attempt = 0;attempt<MAX_ATTEMPTS;attempt++){
        float attemptT = (lowT+highT)/2.0;
        vec3 rayPos = rayOrigin+rayDir*attemptT;
        result = map(rayPos.xz);
        if(result>rayPos.y){
            highT = attemptT;
        }
        else{
            lowT=attemptT;
        }
        if(abs(highT-lowT)<e){
            break;
        }
    }
    return highT;
}

