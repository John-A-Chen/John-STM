/* LVGL settings shared by the simulator and the STM32. Anything not listed keeps LVGL's default. */
#ifndef LV_CONF_H
#define LV_CONF_H

#define LV_COLOR_FORMAT_DEFAULT LV_COLOR_FORMAT_RGB565
#define LV_USE_STDLIB_MALLOC LV_STDLIB_BUILTIN
#define LV_USE_STDLIB_STRING LV_STDLIB_CLIB
#define LV_USE_STDLIB_SPRINTF LV_STDLIB_BUILTIN
#ifndef LV_MEM_SIZE
#define LV_MEM_SIZE (96 * 1024U)
#endif

#define LV_DEF_REFR_PERIOD 16
#define LV_DPI_DEF 130
#define LV_USE_OS LV_OS_NONE
#define LV_DRAW_BUF_ALIGN 4

#define LV_USE_DRAW_SW 1
#define LV_DRAW_SW_COMPLEX 1
#define LV_USE_DRAW_SW_ASM LV_DRAW_SW_ASM_NONE

#ifdef CUBE_SIM
#define LV_USE_LOG 1
#define LV_LOG_LEVEL LV_LOG_LEVEL_WARN
#define LV_LOG_PRINTF 1
#else
#define LV_USE_LOG 0
#endif

#define LV_FONT_MONTSERRAT_14 0
#define LV_FONT_CUSTOM_DECLARE extern const lv_font_t font_small;
#define LV_FONT_DEFAULT &font_small

#define LV_BUILD_EXAMPLES 0
#define LV_BUILD_DEMOS 0

#endif
