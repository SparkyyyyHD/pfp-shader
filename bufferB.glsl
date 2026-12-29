vec3 worleyNoise(vec2 p){
    vec2 i = floor(p);
    float f2 = 8.0;
    float f1 = 8.0;
    float tone = 0.0;
    for (int x = -1; x <= 1; x++){
        for (int y = -1; y <= 1; y++){
            vec2 currCell = i + vec2(x,y);
            vec2 randomPoint = currCell+hash(currCell);
            float d = length(randomPoint - p);
            if (d < f1) {
                f2 = f1;
                f1 = d;
                 tone = hash(currCell).y * 0.5;
            } else if (d < f2) {
                f2 = d;
            }
        }
    }
    return vec3(f1, f2, tone);
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord / iResolution.xy;
    float strength = 1.0;
    vec2 warpFreq = vec2(6.0, 10.0);
    vec2 stoneFreq = vec2(5.0, 22.0);
    float stone = 0.0;
    vec2 warp = vec2(
            fbm(uv * warpFreq, 4, 1.0, 1.0, 2.0, 0.5).x,
            fbm(uv * warpFreq + vec2(5.2, 1.3), 4, 1.0, 1.0, 2.0, 0.5).x
    );
    vec2 p = uv + vec2(0.03, 0.01)*warp;
    for (int i = 0; i < 3; i++){
        vec3 w = worleyNoise(p*stoneFreq);
        float edge = w.y-w.x;
        float cracks = 1.0 - smoothstep(0.004, 0.079, edge);
        stone += strength*(0.29 * w.z - 0.1*cracks);
        strength *= 0.5;
        stoneFreq *= 2.0;
    }
    vec2 grainFreq = vec2(8.0, 20.0);
    float grain = fbm(uv * grainFreq, 4, 1.0, 1.0, 2.0, 0.5).x;
    vec3 palette = vec3(0.2, 0.25, 0.35);
    vec3 color = palette * (
        1.062
        + stone
        + 0.3 * grain
    );
    //color = palette;
    fragColor = vec4(color,1.0);
}