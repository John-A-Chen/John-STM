/* Upright: the time. The blocks around the edge count the seconds and the hearts show the battery. */
#include "ui.h"
#include "../app.h"
#include <stdio.h>

#define HEART 6                         /* pixels per block of a small heart */
#define HEART_PITCH 56

static lv_obj_t *all, *ring, *time_text, *half_text, *date_text, *hearts, *bolt;
static int shown_half_hearts = -1;

/* Day of the week, 0 = Sunday (Sakamoto's method) */
static int weekday(int y, int m, int d)
{
    static const int t[] = {0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4};
    if(m < 3) y--;
    return (y + y / 4 - y / 100 + y / 400 + t[m - 1] + d) % 7;
}

/* Each heart is 20 % of the battery, and half a heart is 10 %. */
static void draw_hearts(lv_event_t *e)
{
    lv_layer_t *layer = lv_event_get_layer(e);
    lv_area_t a;
    lv_obj_get_coords(hearts, &a);
    lv_color_t on = shown_half_hearts <= 2 && !app.in.external_power ? COLOR_BAD : COLOR_ACCENT;
    for(int i = 0; i < 5; i++) {
        int lit = LV_CLAMP(0, shown_half_hearts - i * 2, 2) * 4;    /* columns: 0, 4 or all 7 */
        for(int r = 0; r < 6; r++)
            for(int c = 0; c < 7; c++)
                if(ui_heart[r] & (0x40 >> c))
                    ui_fill(layer, a.x1 + i * HEART_PITCH + c * HEART, a.y1 + r * HEART, HEART, HEART, c < lit ? on : COLOR_FAINT);
    }
}

lv_obj_t *clock_create(void)
{
    lv_obj_t *s = ui_screen();
    all = lv_obj_create(s);
    lv_obj_remove_style_all(all);
    lv_obj_set_size(all, CUBE_SCREEN, CUBE_SCREEN);
    lv_obj_set_scrollable(all, false);
    ring = ui_ring(all);

    date_text = ui_text(all, &font_medium, COLOR_MUTED, 240, 84, "");
    time_text = ui_text(all, &font_clock, COLOR_TEXT, 240, 168, "");
    half_text = ui_text(all, &font_small, COLOR_MUTED, 240, 314, "");

    hearts = lv_obj_create(all);
    lv_obj_remove_style_all(hearts);
    lv_obj_set_size(hearts, 4 * HEART_PITCH + 7 * HEART, 6 * HEART);
    lv_obj_align(hearts, LV_ALIGN_TOP_MID, 0, 364);
    lv_obj_add_event_cb(hearts, draw_hearts, LV_EVENT_DRAW_MAIN, NULL);
    bolt = ui_label(all, &font_medium, COLOR_ACCENT, ICON_BOLT);
    lv_obj_set_pos(bolt, 58, 361);
    return s;
}

void clock_update(void)
{
    static const char *days[] = {"SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"};
    static const char *months[] = {"JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"};
    /* The picture moves a little every minute, so the same pixels aren't lit all day. */
    static const int8_t move[4][2] = {{-2, -2}, {4, -2}, {4, 4}, {-2, 4}};
    static bool shown_power;
    char s[40];
    int h = app.now.hour;
    if(!app.clock_24h) h = h % 12 ? h % 12 : 12;
    snprintf(s, sizeof s, app.clock_24h ? "%02d:%02d" : "%d:%02d", h, app.now.minute);
    ui_set_text(time_text, s);
    ui_set_text(half_text, app.clock_24h ? "" : app.now.hour < 12 ? "AM" : "PM");
    snprintf(s, sizeof s, "%s %d %s", days[weekday(app.now.year, app.now.month, app.now.day)], app.now.day,
             months[app.now.month - 1]);
    ui_set_text(date_text, s);
    lv_obj_set_pos(all, move[app.now.minute % 4][0], move[app.now.minute % 4][1]);
    ui_ring_set(ring, app.now.second + 1);

    int p = app.in.battery_percent, half = p ? LV_MAX(1, (p + 5) / 10) : 0;
    if(half != shown_half_hearts || app.in.external_power != shown_power) {
        shown_half_hearts = half;
        shown_power = app.in.external_power;
        lv_obj_invalidate(hearts);
    }
    if(lv_obj_is_hidden(hearts) == app.parts.battery) lv_obj_set_hidden(hearts, !app.parts.battery);
    if(lv_obj_is_hidden(bolt) == app.in.external_power) lv_obj_set_hidden(bolt, !app.in.external_power);
}
