# Poly-88 Speaks: from the 1976 rules to the 2026 voice (build notes)

## The fixed limits (the real hardware)
- **The SC-01** has 64 phonemes, each with a fixed length and its formants built in; the only
  per-phoneme controls are the two inflection bits (4 pitch levels). There is no per-phoneme duration:
  timing comes from choosing among the variants (EH 185 ms, EH1 121, EH2 71, EH3 59 ...).
- **The SS-100** sets the chip's master clock from its parameter port (16 settings). The clock moves
  pitch and rate together; it cannot raise the pitch without speeding up.
- **The 8080** at 1.8432 MHz turns a line into phonemes before the line is spoken (measured 0.15 to
  0.52 s for the test lines), then only feeds the chip on its interrupt. The program is about 10 KB with
  its tables; the Poly-88 needs 32 KB with the buffers.

## Iteration 1 (the first 2026 voice)
What changed against the 1976 voice, step by step:
1. **The exception dictionary** (139 words): the function words unstressed; words the rules get wrong
   (HI, POLY, WAS, WANT, COMPUTER, CHRISTMAS, MUSEUM, LISTEN, TODAY, ...) with their stress.
2. **Numbers in words** up to 65535 (the 1976 rules read digit by digit).
3. **One sound for a doubled consonant** inside a word (the rules give LITTLE "L IH T T AX L").
4. **Vowels by stress and place**: a stressed vowel long, an unstressed one short, the last vowel before
   a pause lengthened, from the SC-01's own timing variants.
5. **Inflection**: 1 for the voice, 2 on a stressed vowel, falling to 0 after the last stress of a
   statement, 3 through a question's last word; that word also one clock step faster/higher.
6. **Pauses**: no PA0 between words unless a vowel meets a vowel; a comma PA1; a sentence end PA1 PA1;
   ! . and ; : treated as stop and comma.

Measured on the five test lines:

| Line | 1976 phonemes / PA0 | 2026 phonemes / PA0 | 1976 s | 2026 s |
| --- | --- | --- | --- | --- |
| Hi, my name is Poly. How can I help? | 44 / 12 | 33 / 0 | 7.4 | 5.2 |
| I have 12 computers, and 1976 was a good year. | 65 / 12 | 67 / 0 | 9.6* | 8.8* |
| The juice of lemons makes fine punch. | 42 / 8 | 32 / 0 | 6.4* | 5.2* |
| Do you want to play a game? | 33 / 8 | 22 / 1 | 5.0* | 3.9* |
| Merry Christmas from the museum! | 33 / 6 | 26 / 0 | 5.5* | 4.5* |

\* each render includes about 1 s of silence after the line.

Intelligibility, measured with a local speech recognizer (whisper.cpp v1.9.5 with the small.en model,
offline, non-speech tokens suppressed),
over the five lines, 43 words:

| Voice | Words wrong | Word error rate |
| --- | --- | --- |
| 1976 | 16 / 43 | 37.2 % |
| 2026, iteration 1 | 10 / 43 | 23.3 % |
| a real SC-01 (a Votrax Type 'N Talk, two Harvard sentences; control) | 10 / 15 | 66.7 % |

The 2026 voice gains on the opening, the line with numbers (the 1976 rules read "12" as "one two") and
"Merry Christmas from the museum!" (0 of 5 words wrong against 3). On the Harvard sentence the 1976 voice
does better (2 of 7 against 4). The recognizer was made for human speech. It finds the real chip harder
than either of the program's voices, so the rate compares the two voices; it does not measure closeness to the
chip. A listening table for the project, with the same lines in both voices, goes with each iteration.
Without suppressing non-speech tokens, the recognizer tagged the real chip as music and gave no words.

## Iteration 2 (Poly-88 Speaks 1.1.0)

### A bigger measurement
Five sentences were too few, and iteration 1 had been tuned on them. Iteration 2 measures on the
Harvard sentences (IEEE 297-1969, Appendix C: phonetically balanced sentences made for testing speech
systems), in three parts:
- lists 1-5 (50 sentences, 389 words): the candidates are tuned on them;
- lists 6-10 (50 sentences, 389 words): validation, used for one choice (the dictionary);
- lists 11-20 (100 sentences): the reported numbers; no choice looked at them.

To try a voice before writing it in 8080 code, a small program (`../poly-88-speaks/asm/replay.a80`) plays prepared cue
lists through the SS-100 with Poly Speaks' own interrupt handler, one sentence after another,
in the emulator's test harness. The candidates are written in TypeScript (`../poly-88-speaks/tools/variants.ts`). The voice chosen
was then written in 8080 code. The tests hold the program to the reference byte for byte, so the
program sends what was measured.

On the 50 tuning sentences, iteration 1 was **worse** than 1976: 54.2 % of the words wrong against
49.9 %. It was 22 % faster (172 s of speech against 220 s), and its words ran together:
"The hogs were fed chopped corn and garbage." came back as "The hot is worth it, stop, don't end your
will."

### The candidates (lists 1-5, 389 words)

| Candidate | Words wrong | Word error rate |
| --- | --- | --- |
| iteration 1 | 211 | 54.2 % |
| 1976 | 194 | 49.9 % |
| the clock at 9 / 10 / 12 / 15 (slower and lower) | 206 / 216 / 202 / 199 | 53.0 / 55.5 / 51.9 / 51.2 % |
| stressed vowels long | 202 | 51.9 % |
| a PA0 only before a word that starts with a stop | 203 | 52.2 % |
| the report's vowels with the 2026 inflection | 202 | 51.9 % |
| unstressed EH before N, L, S, M as the schwa | 190 | 48.8 % |
| 168 more dictionary words | 198 | 50.9 % |
| **a PA0 between two words** | **166** | **42.7 %** |
| a PA0 between two words, and: two PA0s / clock 15 / long vowels / report vowels | 165 / 167 / 188 / 190 | 42.4 / 42.9 / 48.3 / 48.8 % |
| a PA0 between two words, and the schwa | 177 | 45.5 % |
| a PA0 between two words, and the dictionary | 155 | 39.8 % |

A difference of about ten words is within what the choice of sentences alone can do; the pause
between words is far beyond it.

### Validation (lists 6-10, 389 words)

| Candidate | Words wrong | Word error rate |
| --- | --- | --- |
| iteration 1 | 214 | 55.0 % |
| 1976 | 176 | 45.2 % |
| a PA0 between two words | 147 | 37.8 % |
| a PA0 between two words, and the schwa | 139 | 35.7 % |
| a PA0 between two words, and the dictionary | 176 | 45.2 % |

The dictionary of 168 common words was written after reading what the rules make of lists 1-5, and
some of its words come from there. It helped on those sentences and hurt on new ones, so it is left
out. The schwa rule was 11 words worse on lists 1-5 and 8 better on lists 6-10: no clear gain, so it
is left out too.

### Iteration 2: a short pause between words
A PA0, the SC-01's shortest pause, goes between two words unless a pause is there already. On the
100 sentences no choice looked at (lists 11-20):

| Voice | Words wrong | Word error rate | Sentences without an error |
| --- | --- | --- | --- |
| 1976 | 414 / 784 | 52.8 % | 7 |
| 2026, iteration 1 | 372 / 784 | 47.4 % | 6 |
| **2026, iteration 2** | **342 / 784** | **43.6 %** | **9** |

The gain over iteration 1 is smaller here (30 words) than on the sets above (45 and 67 words). On these
sentences iteration 1 already does better than 1976, which it did not on lists 1-10; over all 200
sentences the two older voices are about level. The dictionary, left out on the validation, would
have helped here (326 words wrong, 41.6 %). It has gained, lost and gained on the three sets, and
finding out why is the first task for iteration 3.

The slower clocks, longer vowels and the other candidates stay in
`../poly-88-speaks/tools/variants.ts`.

### After iteration 2: what the dictionary did, and a rule for the test sentences
Split by whether the dictionary changes the bytes the chip gets, it wins wherever it changes them,
on all three sets (16, 4 and 3 fewer words wrong over 29, 13 and 28 sentences). Its loss on lists
6-10 came from sentences it does not change at all (33 more words wrong over 37 sentences). On
those, both candidates send the same bytes and the audio differs only slightly with what played
before it. The recognizer still swung, once to "L-L-L-L ..." for a whole sentence. So the
measurement itself moves by about one word per sentence, about ten words over 50 sentences. The
pause between words gained far more than that; the dictionary gained less.

Looking at lists 11-20 for this has made them part of a decision, so they are no longer a clean
test. The rule from here on: **lists 41-72 (320 sentences) are the test set, fixed on 21 November
2026 before iteration 3, and nothing is scored on them until iteration 3's choices are final.** The
sentences and their SHA-256 (e818bd3a…) are kept with the measuring tools. Iteration 3 scores two
candidates on the sentences where their bytes differ (where the bytes are the same, they count as
equal). It renders every sentence after the same silence from a reset card, and it runs the
recognizer without its temperature fallback.

## Iteration 3 (Poly-88 Speaks 1.2.0)

### What changed
- **A dictionary by frequency.** The New General Service List 1.2 (Browne, Culligan, Phillips) ranks
  English words by how often they are used. Its first 1,000 words were put through the rules, and the
  382 whose sound the rules get wrong got a pronunciation of the project's own: stress on a later syllable
  (*begin*, *provide*, *important*), vowels that are not said in full (*system*, *problem*,
  *government*), and letters that do not say their sound (*country*, *money*, *food*, *police*,
  *foreign*, *knowledge*). The list of those words is in the pack as its own file under the NGSL's
  licence, CC BY-SA 4.0 (`extra/ngsl-words-1.2.0.txt`); the pronunciations and the program are ours
  (MIT).
- **Word endings.** A word that is not in the dictionary is tried without its ending: -s, -es, -ies,
  -ed, -ied and -ing on a dictionary word of at least three letters, also on the word in -e or -y
  (*decided* from *decide*, *companies* from *company*). The ending sounds by the word's last sound:
  -s as S, Z or IH Z, -ed as T, D or IH D.
- **The schwa.** An unstressed EH after the word's stress and before N, L, S or M is said as the
  schwa (*chicken*, *seven*, *kittens*).

### How it was measured
Each part was scored against iteration 2 on lists 1-20 (200 sentences), counting only the sentences
where it changes the bytes the chip gets:

| Part | Sentences it changes | Words wrong there, before and after |
| --- | --- | --- |
| the NGSL dictionary | 24 | 85 to 70 |
| the dictionary with the word endings | 37 | 126 to 97 |
| the schwa, on top of the dictionary | 16 | 68 to 60 |
| all of iteration 3 | 51 | 186 to 151 |

The Harvard sentences use concrete words (*canoe*, *planks*, *hogs*) that a frequency list's first
thousand rarely holds, so they show less of the dictionary than everyday text would.

For this iteration the sentences are 2.5 s apart and cut within a millisecond of the same point, and
the recognizer runs without its temperature fallback (`-nf`). That brings its swing on the same bytes
from about 1.4 to about 0.8 words a sentence.

### The result on the test sentences
Lists 41-72 (320 sentences, 2,604 words) were fixed as the test set before iteration 3 and scored
once, after its code was frozen. All four voices were scored in full,
with the same settings:

| Voice | Words wrong | Word error rate | Sentences without an error |
| --- | --- | --- | --- |
| 1976 | 1,805 / 2,604 | 69.3 % | 22 |
| 2026, iteration 1 (Poly-88 Speaks 1.0) | 1,500 / 2,604 | 57.6 % | 21 |
| 2026, iteration 2 (Poly-88 Speaks 1.1) | 1,153 / 2,604 | 44.3 % | 31 |
| **2026, iteration 3 (Poly-88 Speaks 1.2)** | **1,109 / 2,604** | **42.6 %** | 26 |

Iteration 3 changes the bytes of 89 of the 320 sentences; there the words wrong go from 311 to 274.
On the 231 sentences it does not change, the count moves from 842 to 835, which is the recognizer's
swing and no difference of the voice. (That swing also moves single sentences in and out of "without
an error".)

These sentences are harder for the older voices than lists 1-20 were (1976: 69 % here, 50 % there).
Two checks say it is the sentences and not the method: the 1976 voice on lists 1-5 gives the same
194 words wrong with and without `-nf`, and 209 with the new spacing. A real SC-01 (a Votrax
Type 'N Talk saying two of the Harvard sentences; a reference recording, used for the metric only) gets 7 of 15
words wrong with these settings. The rate compares the program's voices with each other; the recognizer was
made for human speech.


## The rules' transcription against the report
Kennedy's `eng_to_ipa.json` (329 rules) against the report's own table, read by OCR
(102 pages): 285 rules equal letter for letter (spaces aside). The other 44 are:
- 11 punctuation and 10 digit rules that the table does not list (Kennedy's PUNCT and NUMBER groups; their source in the report is still to find);
- the other 23 look like OCR damage (`:` read as `*` or lost, `#` read as `=#`, UW read as UH). The five that
  looked like real differences, and `[IE]T`, were read on the scanned pages (Tables 6 and 7, pp. 15, 16, 21
  and 29). All six agree with Kennedy: `[A]^+:#=/AE/`, `[ANG]+=/EY N JH/`, ` [CH]^=/K/`, `[OUP]=/UW P/`,
  `[OO]=/UW/` and `[IE]T=/AY EH/`. No difference found between Kennedy's transcription and the report.

*This document is licensed CC BY 4.0. The program is in `../poly-88-speaks/`.*
