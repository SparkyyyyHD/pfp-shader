void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 worldPos = fragCoord / BUFFER_SIZE * WORLD_SIZE; 
    fragColor = vec4(map(worldPos), 0.0, 0.0, 0.0);
}