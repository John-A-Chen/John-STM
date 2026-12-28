/* Connects LVGL to the screen and touch chip. */
#include "display.h"
#include "cube.h"

/* One strip is 60 lines. That is 57,600 bytes, which fits in one DMA transfer. */
#define STRIP_LINES 60
#define STRIP_BYTES (CUBE_SCREEN * STRIP_LINES * 2)

static uint32_t strip_a[STRIP_BYTES / 4], strip_b[STRIP_BYTES / 4], turned[STRIP_BYTES / 4];
static lv_display_t *display;

void display_done(void)
{
    lv_display_flush_ready(display);
}

static void flush(lv_display_t *d, const lv_area_t *area, uint8_t *pixels)
{
    lv_display_rotation_t r = lv_display_get_rotation(d);
    lv_area_t out = *area;

    if(r != LV_DISPLAY_ROTATION_0) {
        int w = lv_area_get_width(area), h = lv_area_get_height(area);
        lv_display_rotate_area(d, &out);
        lv_draw_sw_rotate(pixels, turned, w, h, w * 2, lv_area_get_width(&out) * 2, r, LV_COLOR_FORMAT_RGB565);
        pixels = (uint8_t *)turned;
    }
    cube_draw(out.x1, out.y1, lv_area_get_width(&out), lv_area_get_height(&out), (uint16_t *)pixels);
}

/* The screen only accepts areas that start on an even pixel and have an even size. */
static void round_area(lv_event_t *e)
{
    lv_area_t *a = lv_event_get_invalidated_area(e);
    a->x1 &= ~1;
    a->y1 &= ~1;
    a->x2 |= 1;
    a->y2 |= 1;
}

static void read_touch(lv_indev_t *dev, lv_indev_data_t *data)
{
    static int x, y;
    (void)dev;
    data->state = cube_touch(&x, &y) ? LV_INDEV_STATE_PRESSED : LV_INDEV_STATE_RELEASED;
    data->point.x = x;
    data->point.y = y;
}

void display_init(void)
{
    display = lv_display_create(CUBE_SCREEN, CUBE_SCREEN);
    lv_display_set_color_format(display, LV_COLOR_FORMAT_RGB565);
    lv_display_set_buffers(display, strip_a, strip_b, STRIP_BYTES, LV_DISPLAY_RENDER_MODE_PARTIAL);
    lv_display_set_flush_cb(display, flush);
    lv_display_add_event_cb(display, round_area, LV_EVENT_INVALIDATE_AREA, NULL);

    lv_indev_t *touch = lv_indev_create();
    lv_indev_set_type(touch, LV_INDEV_TYPE_POINTER);
    lv_indev_set_read_cb(touch, read_touch);
    lv_indev_set_display(touch, display);
}

void display_turn(lv_display_rotation_t rotation)
{
    if(lv_display_get_rotation(display) != rotation) lv_display_set_rotation(display, rotation);
}
