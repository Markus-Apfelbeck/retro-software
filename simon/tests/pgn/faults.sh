#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# faults.sh - errors planted into the written game, see tests/plant.sh.
cd "$(dirname "$0")/../.."
source=src/simon_pgn.c build=build/pgn-faults run=40
with="tests/pgn/pgn.c $(ls build/*.o | grep -v simon_pgn)"
. tests/plant.sh

plant 'castling sides exchanged'         's/to > from ? "O-O" : "O-O-O"/to < from ? "O-O" : "O-O-O"/'
plant 'capture en passant without x'     's/s->board\[to\] || (TYPE.*$/s->board[to] != 0;/'
plant 'file where the rank is needed'    's/others \&\& (!on_file || on_rank)/others/'
plant 'both needed, only the rank given' 's/(!on_file || on_rank)/!on_file/'
plant 'pinned pieces count'              's/int n = simon_legal_list(s, list_of(s));/int n = (int)(simon_quiets(s, simon_captures(s, list_of(s))) - list_of(s));/'
plant 'moves to other squares count'     's/|| TO(ENTRY_MOVE(list\[i\])) != to/|| 0/'
plant 'promotion always to a queen'      's/LETTERS\[PROMO_TYPE(m)\]/LETTERS[QUEEN]/'
plant 'mate written as check'            "s/? '+' : '#'/? '+' : '+'/"
plant 'search not shown again'           '/^int simon_move_text/,/^}/s/simon_show_search(s);//'
plant 'first of several moves taken'     's/if (fitting == 1) simon/if (fitting) simon/;s/return fitting == 1 ?/return fitting ?/'
plant 'rank from which is ignored'       's/&& (w->rank < 0 || RANK_OF(from) == w->rank)//'
plant 'promotion without letter refused' 's/w->promotion < 0 ? QUEEN : w->promotion/w->promotion/'
plant 'times rounded down'               's/ + (left_ms % 1000 != 0)//'
plant 'times one move off'               's/times->left_s\[number_of(s) % times->room\]/times->left_s[(number_of(s) + 1) % times->room]/'
plant 'times older than the array'       's/if (times \&\& last - number_of(s) < times->room)/if (times)/'
plant 'line one too long'                's/length > 79/length > 80/'
plant 'quotation mark not marked'        "s/\*value == '\"' || //"
plant 'line break in a name'             "s/if ((unsigned char)\*value < ' ') continue;//"
plant 'winner exchanged'                 's/side == WHITE ? SIMON_RESULT_BLACK/side != WHITE ? SIMON_RESULT_BLACK/'
plant 'no number after a comment'        's/number_due = 1;  .*$//'
plant 'set-up start not told'            's/if (!is_usual_start(\&s->start))/if (0)/'
plant 'usual start told'                 's/if (!is_usual_start(\&s->start))/if (1)/'
plant 'moves of variations made'         's/if (r->depth) return 0;  .*$//'
plant 'old times stay'                   's/if (r->times) simon_pgn_times_clear(r->times);//'
plant 'times of variations taken'        's/r->times \&\& r->moves \&\& !r->depth/r->times \&\& r->moves/'
plant 'mark of a clock across a miss'    's/r->clock = c == CLOCK_MARK\[0\];/;/'
plant 'end of the text loses a word'     's/if (reader->state == WORD) result = read_word(reader);//'
plant 'next game not noticed'            's/if (r->moves) return 2;  .*$//'
plant 'its first character lost'         's/if (result == 1 || result == 0) reader->used/reader->used/'
plant 'game before gone too soon'        's/^    reader->line_start = 1;$/    reader->line_start = 1; op_engine_new_game();/'
plant 'line with % read'                 "s/|| (c == '%' \&\& line_start)//"
plant 'long word beyond its room'        's/r->length < sizeof r->name - 1/r->length < sizeof r->name + 3/'
echo "pgn faults: all $n noticed"
