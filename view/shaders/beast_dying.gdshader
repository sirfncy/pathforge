// A monster that falls and burns away to ash (see beast.gdshaderinc). A shader of its own, since
// the holes in it make it slower to draw than the living ones.
shader_type spatial;
render_mode diffuse_lambert;

#define DYING
#include "beast.gdshaderinc"
