/* skill.h -- Karl plays weaker (skill.c). Our own code, MIT licence. */
#ifndef KARL_SKILL_H
#define KARL_SKILL_H
#include "board.h"

#define SKILLS 5                        /* 1 the weakest; 0: Karl at full strength */
u32 skill_move(Board *b, int skill, u32 chance);        /* a legal move; there must be one */

#endif
