// SPDX-License-Identifier: Apache-2.0
#include <assert.h>
#include "ssm2603_zybo.h"
int main(void) {
    EaJackFilter j={0};
    assert(ssm_zybo_jack_state()==EA_JACK_UNAVAILABLE);
    assert(ea_jack_update(0,1)==EA_JACK_UNAVAILABLE);
    for (int i=0;i<100;i++) assert(ea_jack_update(&j,i&1)==EA_JACK_PENDING);
    for (int i=0;i<3;i++) assert(ea_jack_update(&j,0)==EA_JACK_PENDING);
    assert(ea_jack_update(&j,0)==EA_JACK_EMPTY);
    for (int i=0;i<3;i++) assert(ea_jack_update(&j,1)==EA_JACK_EMPTY);
    assert(ea_jack_update(&j,1)==EA_JACK_INSERTED);
    assert(ea_jack_update(&j,0)==EA_JACK_INSERTED);
    assert(ea_jack_update(&j,-1)==EA_JACK_UNAVAILABLE);
    assert(ea_jack_update(&j,1)==EA_JACK_PENDING);
    return 0;
}
