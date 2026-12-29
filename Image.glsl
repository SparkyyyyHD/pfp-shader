bool isInSphere(vec3 spherePos, vec3 pos, float r){
    return length(spherePos-pos) < r;
}

vec2 worldToUV(vec2 p){
    mat3 ca = setCamera(camOffset, vec3(ta.x, camOffset.y, ta.z), 0.0);
    vec2 delta = p-camOffset.xz;
    vec2 flatCameraSpace = (inverse(ca)*vec3(delta.x, 0.0, delta.y)).xz;
    vec2 pixel = BUFFER_SIZE * (flatCameraSpace / WORLD_SIZE + vec2(0.5,0.0));
    return clamp(pixel / iResolution.xy, 0.0, 1.0);
}

float smoothStep(float t){
    float n = clamp(t, 0.0, 1.0);
    return 3.0*n*n-2.0*n*n*n;
}

float height(vec2 p){
    float h = texture(iChannel0,worldToUV(p)).x;
    return h;
}


vec2 rotate(vec2 p, float theta){
    theta *= PI/180.0;
    return vec2(p.x*cos(theta)-p.y*sin(theta), p.x*sin(theta) + p.y*cos(theta));
}

float sdBox( vec2 p, vec2 b )
{
    vec2 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(d.x,d.y),0.0);
}

vec3 backgroundColor(vec2 uv){
    
    vec3 glowColor = vec3(27.0/255.0, 1.0, 45.0/255.0);
    vec2 transformedUV = rotate(uv-vec2(0.8,0.5), 110.0);
    float dist = max(sdBox(transformedUV, vec2(0.7,0.01))-0.1,0.0);
    
    vec3 backlight = glowColor * 0.1 / (0.1+length(uv-vec2(-0.5, 0.2)));
    float n = fbm(uv, 8, 0.8, 1.0, 2.0, 0.75).x;
    float power = pow(n*0.5+0.5,4.0);
    vec3 galaxy = glowColor * power * 0.03 / (0.05+dist);
    return backlight + galaxy;
}

vec3 terrainNormal(vec2 p, float e){
    float h = map(p);
    float hx = map(p + vec2(e, 0.0));
    float hz = map(p + vec2(0.0, e));    
    return normalize(vec3(h - hx, e, h - hz));
}

vec4 triplanarMap(sampler2D channel, vec3 p, vec3 normal, float scale){
    p *= scale;
    vec4 x = texture(channel, p.zy);
    vec4 y = texture(channel, p.xz);
    vec4 z = texture(channel, p.xy);

    vec3 w = pow(abs(normal),vec3(4.0)); 
    w /= (w.x + w.y + w.z);

    return x*w.x + y*w.y + z*w.z;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
   vec2 uv = (fragCoord * 2.0 - iResolution.xy) / iResolution.y;
   vec3 rayOrigin = camOffset;
   rayOrigin.y = height(rayOrigin.xz) + 20.0; 
   vec3 rayPos;
   vec3 lightDir = normalize(vec3(-0.5,1.0,-0.5));
    mat3 ca = setCamera(camOffset, ta, 0.0);
   vec2  sphereScreen = vec2(-0.5, 0.31); 
   float sphereSize   = 0.44;             
   float sphereDist   = 16.0;            

   vec3  spherePos    = rayOrigin + ca * (vec3(sphereScreen, 1.0) * sphereDist);
   float sphereRadius = sphereSize * sphereDist;
    
   vec3 rayDir = ca*normalize(vec3(uv.xy, 1.0));
   bool inSphere = false;
   bool mountain = false;
   vec4 mountainColor;

   float t = 0.0;
   for (int i = 0; i < MAX_STEPS; i++){
       rayPos = rayOrigin+rayDir*t; 
       float h = height(rayPos.xz);
       if (abs(h-rayPos.y) < 5.0){
           if (map(rayPos.xz) > rayPos.y){
               t = binarySearch(rayOrigin, rayDir, t, max(WORLD_SIZE / BUFFER_SIZE, STEP_SIZE), 0.1);
               rayPos = rayOrigin+rayDir*t;
               float scale = 0.05;
               vec3 n = terrainNormal(rayPos.xz, 0.001);
               float ndotl = dot(n,lightDir);
               mountainColor = triplanarMap(iChannel1, rayPos, n, scale)*(max(ndotl,0.0)+0.2);
               mountain = true;
               break;
           }
       }
       if (isInSphere(spherePos, rayPos, sphereRadius)){
           inSphere = true;
       }
       t += max(0.1,min(STEP_SIZE,rayPos.y-h));
   }
   if (mountain){
       fragColor = mountainColor;
   }
   else if (inSphere){
       fragColor = vec4(0.0,0.0,0.0,1.0);
   }
   else{
       fragColor = vec4(backgroundColor(uv),1.0);
   }
}