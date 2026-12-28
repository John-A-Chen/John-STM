/* Lying on its back: the drawing. */
#include "ui.h"

lv_obj_t *picture_create(void)
{
    lv_obj_t *s = ui_screen();
    lv_obj_t *i = lv_image_create(s);
    lv_image_set_src(i, &picture);
    lv_obj_set_style_image_recolor(i, COLOR_TEXT, 0);
    lv_obj_set_style_image_recolor_opa(i, LV_OPA_COVER, 0);
    lv_obj_center(i);
    return s;
}
