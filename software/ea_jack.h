// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <stdint.h>

/* Use an actual jack switch / detect GPIO, never DAC mute or an I2C ACK.
 * Poll at a fixed interval. Four consecutive equal readings are required.
 * Use a zero-initialized filter and normalized input (1 = inserted). */
typedef enum {
    EA_JACK_UNAVAILABLE = 0, EA_JACK_PENDING, EA_JACK_EMPTY, EA_JACK_INSERTED
} EaJackState;
typedef struct { uint8_t candidate, count; EaJackState stable; } EaJackFilter;
static inline EaJackState ea_jack_update(EaJackFilter *p, int present) {
    if (!p) return EA_JACK_UNAVAILABLE;
    if (present != 0 && present != 1) {
        p->stable = EA_JACK_UNAVAILABLE;
        p->count = 0;
        return p->stable;
    }
    if (!p->count || p->candidate != present) {
        p->candidate = (uint8_t)present;
        p->count = 1;
    } else if (p->count < 4) ++p->count;
    if (p->count == 4)
        p->stable = present ? EA_JACK_INSERTED : EA_JACK_EMPTY;
    return p->stable == EA_JACK_UNAVAILABLE ? EA_JACK_PENDING : p->stable;
}
