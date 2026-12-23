/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * tables.c - prints what the documents say about settings, presets and sizes,
 * from the code itself, for check_docs.py to compare.
 */
#include <stdio.h>
#include "simon_clock.h"

int main(void)
{
    for (int i = 0; i < simon_setting_count(); i++) {
        const simon_setting_t *s = simon_setting(i);
        printf("setting %s %ld %ld %ld\n", s->name, (long)s->min, (long)s->max, (long)s->preset);
        for (int32_t v = s->min; s->choices && v <= s->max; v++)
            printf("choice %s %ld = %s\n", s->name, (long)v, s->choices[v - s->min]);
    }
    for (int i = 0; i < simon_time_preset_count(); i++) {
        const simon_time_preset_t *p = simon_time_preset(i);
        printf("preset | `%s` | %s |\n", p->name, p->title);
    }
    return 0;
}
