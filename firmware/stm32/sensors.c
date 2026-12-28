/* The four parts on the main I2C bus: AXP2101 charger, LIS2DW12 motion sensor, DRV2605L vibration driver, RV-3028-C7 clock. */
#include "board.h"

/* ---- AXP2101 ---- */

#define CHARGER 0x34

bool charger_init(void)
{
    uint8_t v;
    if(!bus_read(&bus_main, CHARGER, 0x00, &v, 1) || !bus_read(&bus_main, CHARGER, 0x03, &v, 1)) return false;
    if(v != 0x4A) return false;

    /* Stop charging at 45 C instead of the chip's own 55 C. */
    bus_write(&bus_main, CHARGER, 0x55, 0x7A);
    /* Only call us for a short press of the power button. */
    bus_write(&bus_main, CHARGER, 0x40, 0x00);
    bus_write(&bus_main, CHARGER, 0x41, 0x08);
    bus_write(&bus_main, CHARGER, 0x42, 0x00);
    bus_write(&bus_main, CHARGER, 0x49, 0xFF);
    return true;
}

void charger_read(uint8_t *percent, uint16_t *mv, bool *external, bool *charging)
{
    uint8_t s[2], v[2], p;
    if(bus_read(&bus_main, CHARGER, 0x00, s, 2)) {
        *external = s[0] & 0x20;
        *charging = (s[1] >> 5 & 3) == 1;
    }
    if(bus_read(&bus_main, CHARGER, 0x34, v, 2)) *mv = (v[0] & 0x3F) << 8 | v[1];
    if(bus_read(&bus_main, CHARGER, 0xA4, &p, 1) && p <= 100) *percent = p;
}

bool charger_button(void)
{
    uint8_t v;
    if(HAL_GPIO_ReadPin(PMU_IRQ) == GPIO_PIN_SET || !bus_read(&bus_main, CHARGER, 0x49, &v, 1)) return false;
    bus_write(&bus_main, CHARGER, 0x49, v);     /* writing the ones back clears them */
    return v & 0x08;
}

void charger_power_off(void)
{
    uint8_t v = 0;
    bus_read(&bus_main, CHARGER, 0x10, &v, 1);
    bus_write(&bus_main, CHARGER, 0x10, v | 1);
}

/* ---- LIS2DW12 ---- */

#define MOTION 0x18

bool motion_init(void)
{
    uint8_t id;
    if(!bus_read(&bus_main, MOTION, 0x0F, &id, 1) || id != 0x44) return false;
    bus_write(&bus_main, MOTION, 0x21, 0x0C);   /* keep both halves of a reading together */
    bus_write(&bus_main, MOTION, 0x25, 0x04);   /* +/- 2 g, low noise */
    bus_write(&bus_main, MOTION, 0x20, 0x44);   /* 50 readings a second */
    return true;
}

/* TODO on the bench: stand the cube upright and check that y reads about +1000.
 * If it doesn't, swap or flip the axes here to match how U4 sits on the board. */
bool motion_read(int16_t *x, int16_t *y, int16_t *z)
{
    uint8_t d[6];
    if(!bus_read(&bus_main, MOTION, 0x28, d, 6)) return false;
    *x = (int16_t)(d[1] << 8 | d[0]) * 61 / 1000;       /* 0.061 mg per step, as a 16-bit number */
    *y = (int16_t)(d[3] << 8 | d[2]) * 61 / 1000;
    *z = (int16_t)(d[5] << 8 | d[4]) * 61 / 1000;
    return true;
}

/* ---- DRV2605L ---- */

#define VIBRATION 0x5A

bool vibration_init(void)
{
    uint8_t s;
    HAL_GPIO_WritePin(HAPTIC_EN, GPIO_PIN_SET);
    HAL_Delay(2);
    if(!bus_read(&bus_main, VIBRATION, 0x00, &s, 1)) return false;
    s >>= 5;
    if(s != 3 && s != 7) return false;          /* DRV2605 or DRV2605L */
    bus_write(&bus_main, VIBRATION, 0x01, 0x00);        /* awake, play when told to */
    bus_write(&bus_main, VIBRATION, 0x03, 0x01);        /* built-in effects for a spinning motor */
    bus_write(&bus_main, VIBRATION, 0x05, 0x00);
    return true;
}

void vibration_play(uint8_t effect)
{
    bus_write(&bus_main, VIBRATION, 0x04, effect);
    bus_write(&bus_main, VIBRATION, 0x0C, 0x01);
}

/* ---- RV-3028-C7 ----
 * Has its own crystal and counts in BCD. It keeps going while the processor restarts, but not when 3.3 V goes away. */

#define CLOCK 0x52
#define CLOCK_STATUS 0x0E
#define CLOCK_LOST_POWER 0x01           /* stays set until the time has been written again */

static uint8_t from_bcd(uint8_t v) { return (v >> 4) * 10 + (v & 0x0F); }
static uint8_t to_bcd(uint8_t v) { return v / 10 << 4 | v % 10; }

bool clock_init(void)
{
    uint8_t v;
    if(!bus_read(&bus_main, CLOCK, 0x28, &v, 1) || !v) return false;       /* chip and version number, never 0 */
    return bus_write(&bus_main, CLOCK, 0x10, 0x00);     /* 24-hour time, no interrupts */
}

bool clock_read(cube_time_t *t)
{
    uint8_t d[7], status;
    if(!bus_read(&bus_main, CLOCK, CLOCK_STATUS, &status, 1) || status & CLOCK_LOST_POWER) return false;
    if(!bus_read(&bus_main, CLOCK, 0x00, d, 7)) return false;   /* one read, so the digits belong together */
    *t = (cube_time_t){.year = 2000 + from_bcd(d[6]), .month = from_bcd(d[5]), .day = from_bcd(d[4]),
                       .hour = from_bcd(d[2]), .minute = from_bcd(d[1]), .second = from_bcd(d[0])};
    return true;
}

void clock_write(const cube_time_t *t)
{
    /* Seconds go first. Writing them starts a new second, so nothing rolls over before the rest arrive. */
    const uint8_t v[] = {t->second, t->minute, t->hour, 0, t->day, t->month, t->year % 100};
    for(int i = 0; i < 7; i++)
        if(i != 3) bus_write(&bus_main, CLOCK, i, to_bcd(v[i]));        /* the day of the week isn't used */
    bus_write(&bus_main, CLOCK, CLOCK_STATUS, 0x00);
}
