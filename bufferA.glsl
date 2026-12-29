void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    // flatCameraSpace (-WORLD_SIZE/2, 0), (WORLD_SIZE / 2, WORLD_SIZE) to worldSpace
    // UV - (0.5,0.0) * WORLD_SIZE
    mat3 ca = setCamera(camOffset, vec3(ta.x, camOffset.y, ta.z), 0.0);
    vec2 flatCamSpace = (fragCoord / BUFFER_SIZE - vec2(0.5,0.0))*WORLD_SIZE;
    vec2 worldPos = (ca*vec3(flatCamSpace.x, 0, flatCamSpace.y)).xz+camOffset.xz;     
    fragColor = vec4(map(worldPos), 0.0, 0.0, 0.0);
}