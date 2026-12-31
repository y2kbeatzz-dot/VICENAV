#include <stddef.h>
#include <stdint.h>
size_t vicenav_visible_pins(const float *xy,const uint8_t *mask,size_t n,float min_x,float min_y,float max_x,float max_y,float zoom,int32_t selected,int32_t *out,size_t capacity);

size_t vicenav_road_path(const float *segments,size_t len,float ax,float ay,float bx,float by,float *out,size_t capacity);
