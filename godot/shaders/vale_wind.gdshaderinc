// A gust travels east across the valley. Larger eddies set the bend of a
// whole tree. Shorter ripples catch leaf tips, seed heads, cloth and water.
float breeze(vec2 p, float t) {
    float wave = dot(p,vec2(.31,.14)) - t*1.63;
    float front = sin(wave + .61*sin(p.y*.38-t*.73));
    float gust = smoothstep(-.8,.93,.61*front+.39*sin(wave*.34-t*.38));
    return .17+.76*gust+.092*sin(p.x*1.73-p.y*.57-t*5.7);
}
