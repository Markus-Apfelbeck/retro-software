#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# faults.sh - errors planted into the chess clocks, see tests/plant.sh.
cd "$(dirname "$0")/../.."
source=src/simon_clock.c build=build/clock-faults with=tests/clock/clock.c run=2000
. tests/plant.sh

plant 'time between two looks lost'      's/c->counted_us += ms \* 1000;/c->counted_us = now_us;/'
plant 'counter taken as signed'          's/(now_us - c->counted_us) \/ 1000/(uint32_t)((int32_t)(now_us - c->counted_us) \/ 1000)/'
plant 'old reading taken for 71 minutes' 's/if (!c->running || is_old(c, now_us)) return;/if (!c->running) return;/'
plant 'other side pays for an old reading' 's/if (!is_old(clock, now_us)) clock->/clock->/'
plant 'flag only below zero'             's/off >= c->left_ms/off > c->left_ms/'
plant 'flag falls when seen'             's/^ *c->used_ms -= off - .*$//'
plant 'clock runs on after the flag'     '/c->fallen = c->side/{n;s/c->running = 0;//;}'
plant 'late move accepted'               's/if (clock->fallen) return 0;$//'
plant 'delay not free of charge'         's/== SIMON_TIME_DELAY ? beyond_bonus(c)/== SIMON_TIME_DELAY ? c->used_ms/'
plant 'Bronstein waits like a delay'     's/->kind == SIMON_TIME_DELAY ? bey/->kind >= SIMON_TIME_DELAY ? bey/'
plant 'increment forgotten'              's/add(\*left - c->used_ms, place.now->bonus_ms)/*left - c->used_ms/'
plant 'increment of the next period'     's/c->used_ms, place.now->bonus_ms/c->used_ms, place.next->bonus_ms/'
plant 'time per move carried over'       '/case SIMON_TIME_PER_MOVE:/{n;s/\*left = /*left += /;}'
plant 'period one move late'             's/made >= p->moves/made > p->moves/'
plant 'last period does not repeat'      's/p->moves - made % p->moves/(made < p->moves ? p->moves - made : 0)/'
plant 'new period replaces the old time' 's/if (place.to_go == 1) \*left = .*/if (place.to_go == 1) *left = place.next->time_ms;/'
plant 'takeback keeps the time used'     '/before_ms\[half_moves(clock) % SIMON_CLOCK_TAKEBACK\];/{n;s/clock->used_ms = 0;//;}'
plant 'takeback keeps the flag down'     '/clock->running = 0;/{n;s/clock->fallen = SIMON_FLAG_NONE;//;}'
plant 'takeback forgets the move count'  's/clock->moves\[side\]--;//'
plant 'takeback runs on'                 '/clock->used_ms = 0;/{n;s/clock->running = 0;//;}'
plant 'one move too many remembered'     's/if (clock->kept < SIMON_CLOCK_TAKEBACK)/if (clock->kept <= SIMON_CLOCK_TAKEBACK)/'
plant 'pause drops the time before it'   '/^int simon_clock_pause/,/^}/s/count(clock, now_us);//'
plant 'resume restarts a running clock'  's/if (!clock->running) {/if (1) {/'
plant 'resume counts the pause'          '/clock->running = 1;/{n;s/clock->counted_us = now_us;//;}'
plant 'given time lost on takeback'      's/\*before = add(\*before, ms);//'
plant 'given time to the wrong side'     's/side == clock->side ? 2 : 1/side == clock->side ? 1 : 2/'
plant 'sum starts again at zero'         's/return sum < a || .*/return sum;/'
plant 'delay not told to the engine'     's/add(left, simon_clock_delay(clock, now_us))/left/'
plant 'no reserve for a move'            's/left = left > left \/ 16 + 2 ? left - left \/ 16 - 2 : 1;//'
plant 'moves to go from the other side'  's/place_t place = whose_turn(clock);/place_t place = find_place(clock->control[side], clock->moves[side ^ 1]);/'
echo "clock faults: all $n noticed"
