#ifndef UI_H
#define UI_H

#include "lvgl.h"
#include <stdbool.h>

typedef enum { SCREEN_CLOCK, SCREEN_TIMER, SCREEN_SETTINGS, SCREEN_PICTURE, SCREEN_COUNT } screen_t;

void ui_init(void);
void ui_show(screen_t screen);
void ui_update(void);                   /* copies the app's state to whichever screen is showing */
void ui_pause(bool paused);             /* stops drawing while the screen is off */

/* These cover whatever screen is showing. */
void ui_start_check(void);
void ui_charging(bool show);
void ui_alarm(bool show);
void ui_empty(bool show);
void ui_toast_brightness(void);

/* One file per screen. */
lv_obj_t *clock_create(void);
void clock_update(void);
lv_obj_t *timer_create(void);
void timer_update(void);
lv_obj_t *settings_create(void);
void settings_update(void);
lv_obj_t *picture_create(void);

/* Shared look, taken from the case: ivory shell, coral keys, stepped corners and the pixel heart.
 * Everything else stays black, because black pixels are off on this screen.
 * The lit area is 38.8 mm wide, so 12 pixels are about 1 mm. The smallest letters are 2.3 mm tall
 * and nothing you tap is under 6.8 mm. */
#define COLOR_TEXT lv_color_hex(0xF4EFE2)
#define COLOR_MUTED lv_color_hex(0xA39C90)
#define COLOR_FAINT lv_color_hex(0x4A443E)
#define COLOR_PANEL lv_color_hex(0x292421)
#define COLOR_ACCENT lv_color_hex(0xEB6640)
#define COLOR_ACCENT_DARK lv_color_hex(0xA8442A)
#define COLOR_BAD lv_color_hex(0xE23B3F)

LV_FONT_DECLARE(font_small);            /* 28 px tall */
LV_FONT_DECLARE(font_medium);           /* 42 px */
LV_FONT_DECLARE(font_number);           /* 80 px, digits only */
LV_FONT_DECLARE(font_clock);            /* 128 px, digits only */
LV_IMAGE_DECLARE(picture);

#define ICON_CHECK "\xEF\x80\x8C"
#define ICON_CROSS "\xEF\x80\x8D"
#define ICON_SOUND "\xEF\x80\xA8"
#define ICON_UP "\xEF\x81\xB7"
#define ICON_DOWN "\xEF\x81\xB8"
#define ICON_BOLT "\xEF\x83\xA7"
#define ICON_VIBRATION "\xEF\x83\xB3"
#define ICON_BRIGHTNESS "\xEF\x86\x85"

lv_obj_t *ui_screen(void);
lv_obj_t *ui_label(lv_obj_t *parent, const lv_font_t *font, lv_color_t color, const char *text);
/* Text centred on x, with its top at y. It stays centred when the text changes. */
lv_obj_t *ui_text(lv_obj_t *parent, const lv_font_t *font, lv_color_t color, int x, int y, const char *text);
void ui_set_text(lv_obj_t *label, const char *text);    /* only redraws if the text changed */

/* A box with the case's stepped corners. Its colour is the object's background colour. */
lv_obj_t *ui_box(lv_obj_t *parent, int x, int y, int w, int h, int step, lv_color_t color);
lv_obj_t *ui_button(lv_obj_t *parent, int x, int y, int w, int h, const char *text, lv_event_cb_t on_click, void *data);
void ui_button_color(lv_obj_t *button, lv_color_t color, lv_color_t pressed, lv_color_t text);

/* 60 blocks around the edge, following the outline of the case. The first "lit" of them are on. */
lv_obj_t *ui_ring(lv_obj_t *parent);
void ui_ring_set(lv_obj_t *ring, int lit);

/* Five blocks for the brightness. */
lv_obj_t *ui_level(lv_obj_t *parent, int x, int y, int w, int h);

void ui_fill(lv_layer_t *layer, int x, int y, int w, int h, lv_color_t color);
extern const uint8_t ui_heart[6];       /* the heart on the side of the case, 7 blocks wide, one byte per row */

#endif
