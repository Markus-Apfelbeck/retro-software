// The public pack's carols: melodies in the public domain, each with the source of its tune. The
// scores are the project's own transcriptions of the tunes as they are sung (melody only, no words),
// set in the player's three octaves (C3 to C6). The arrangements (tempo, articulation) are the
// project's own work of 2026, under the MIT licence like the program.

export interface Carol {
  /** A short id (file names, tests). */
  id: string;
  /** As the screen shows it (capitals; at most 30 characters). */
  title: string;
  /** Composer and year (at most 40 characters). */
  credit: string;
  /** The source line at the foot of the screen (at most 64 characters). */
  source: string;
  /** The same, in full, for the README. */
  citation: string;
  score: string;
}

export const CAROLS: Carol[] = [
  {
    id: "jingle-bells",
    title: "JINGLE BELLS",
    credit: "James Lord Pierpont, 1857",
    source: "Source: J. L. Pierpont, One Horse Open Sleigh, Boston 1857",
    citation:
      "James Lord Pierpont, \"The One Horse Open Sleigh\" (Boston: Oliver Ditson & Co., 1857); the chorus as it has been sung since the 1890s. Public domain.",
    score: `T168
      D4q B4q A4q G4q | D4h. D4e D4e | D4q B4q A4q G4q | E4w |
      E4q C5q B4q A4q | F#4w | D5q D5q C5q A4q | B4w |
      D4q B4q A4q G4q | D4w | D4q B4q A4q G4q | E4h. E4q |
      E4q C5q B4q A4q | D5q D5q D5q D5q | E5q D5q C5q A4q | G4h D5h |
      B4q' B4q' B4h | B4q' B4q' B4h | B4q D5q G4q. A4e | B4w |
      C5q C5q C5q. C5e | C5q B4q B4q B4e B4e | B4q A4q A4q B4q | A4h D5h |
      B4q' B4q' B4h | B4q' B4q' B4h | B4q D5q G4q. A4e | B4w |
      C5q C5q C5q C5q | C5q B4q B4q B4e B4e | D5q D5q C5q A4q | G4w`,
  },
  {
    id: "silent-night",
    title: "SILENT NIGHT",
    credit: "Franz Xaver Gruber, 1818",
    source: "Source: F. X. Gruber, Stille Nacht, Oberndorf 1818",
    citation: "Franz Xaver Gruber, \"Stille Nacht, heilige Nacht\" (Oberndorf bei Salzburg, 1818), words by Joseph Mohr. Public domain.",
    score: `T72 L+
      G4q. A4e G4q | E4h. , | G4q. A4e G4q | E4h. , |
      D5h D5q | B4h. , | C5h C5q | G4h. , |
      A4h A4q | C5q. B4e A4q | G4q. A4e G4q | E4h. , |
      A4h A4q | C5q. B4e A4q | G4q. A4e G4q | E4h. , |
      D5h D5q | F5q. D5e B4q | C5h. | E5h. , |
      C5q G4q E4q | G4q. F4e D4q | C4h.~ | C4h.`,
  },
  {
    id: "o-tannenbaum",
    title: "O TANNENBAUM",
    credit: "E. Anschuetz 1824, folk tune",
    source: "Source: E. Anschuetz, O Tannenbaum, Leipzig 1824 (folk tune)",
    citation: "Ernst Anschütz, \"O Tannenbaum\" (Leipzig, 1824), words to a traditional German folk tune. Public domain.",
    score: `T96
      D4q |
      G4e. G4s G4q. A4e | B4e. B4s B4q. B4e | A4e B4e C5q F#4q | A4q G4q , D5q |
      D5e B4e E5q. D5e | D5e C5e C5q. C5e | C5e A4e D5q. C5e | C5e B4e B4q , D4q |
      G4e. G4s G4q. A4e | B4e. B4s B4q. B4e | A4e B4e C5q F#4q | A4q G4h`,
  },
  {
    id: "deck-the-halls",
    title: "DECK THE HALLS",
    credit: "Welsh tune, Nos Galan",
    source: "Source: Nos Galan, in E. Jones, Relicks of the Welsh Bards, 1794",
    citation: "\"Nos Galan\", Welsh New Year tune, in Edward Jones, Musical and Poetical Relicks of the Welsh Bards (London, 1794); English words by Thomas Oliphant, 1862. Public domain.",
    score: `T120
      G4q. F4e E4q D4q | C4q D4q E4q C4q | D4e' E4e' F4e' D4e' E4q. D4e | C4q B3q C4h |
      G4q. F4e E4q D4q | C4q D4q E4q C4q | D4e' E4e' F4e' D4e' E4q. D4e | C4q B3q C4h |
      D4q. E4e F4q D4q | E4q. F4e G4q D4q | E4e F#4e G4q A4e B4e C5q | B4q A4q G4h |
      G4q. F4e E4q D4q | C4q D4q E4q C4q | A4e' A4e' A4e' A4e' G4q. F4e | E4q D4q C4h`,
  },
  {
    id: "joy-to-the-world",
    title: "JOY TO THE WORLD",
    credit: "Lowell Mason, 1839",
    source: "Source: L. Mason, Antioch, The Modern Psalmist, Boston 1839",
    citation: "Lowell Mason, \"Antioch\", in The Modern Psalmist (Boston, 1839), to Isaac Watts's words of 1719. Public domain.",
    score: `T88
      D5q C#5e. B4s | A4q. G4e | F#4q E4q | D4q. , A4e | B4q. B4e | C#5q. C#5e | D5q. , D5e |
      D5e C#5e B4e A4e | A4e. G4s F#4e , D5e | D5e C#5e B4e A4e | A4e. G4s F#4e , F#4e |
      F#4e F#4e F#4e F#4s G4s | A4q. G4s F#4s | E4e E4e E4e E4s F#4s | G4q. F#4s E4s |
      D4e D5q B4e | A4e. G4s F#4e G4e | F#4q E4q | D4h`,
  },
  {
    id: "for-unto-us",
    title: "FOR UNTO US",
    credit: "G. F. Handel, 1741",
    source: "After the edition by Nicolas Sceaux (CC BY-SA 4.0)",
    citation:
      "George Frideric Handel, Messiah, HWV 56 (1741), the chorus \"For unto us a child is born\", complete (public domain). The notes are taken from Nicolas Sceaux's LilyPond edition (github.com/nsceaux/nenuvar, Haendel/Oratorio/Messiah/AMchorus, commit 4a3ac1ba1992), licensed CC BY-SA 4.0; this carol's score is derived from it and is licensed CC BY-SA 4.0. The reduction (the highest sounding voice as the melody, the continuo as the arpeggio partner) is the project's own work of 2026 (tools/messiah-arrange.py, tools/messiah-score.py).",
    score: `T96 /G3 D5e~ /A3 D5e /B3 G4e /B2 G4e /A2 C5e /G3 C5e /F#3 C5e /D3 C5e | /G3 C5e /A3 B4e /- B3e B3e A3e /G3 E4e /F#3 A4e /D3 F#4e | /G3 D4e /G2 D4e /B2 G4e /G2 F#4e /C3 E4s D4s E4s F#4s /- E4s G4s F#4s G4s | /A2 A4s G4s A4s B4s /- A4s B4s G4s A4s /D3 F#4s E4s F#4s G4s /- F#4s A4s G4s A4s |
      /B2 B4s A4s B4s C5s /- B4s C5s A4s B4s /E3 G4e E4e~ /C3 E4e /A2 A4e | /D3 F#4e /B2 D4e /E3 G4e~ /C3 G4e /D3 G4e /C3 A4e /D3 F#4e~ /D2 F#4s G4s | /G3 D5e~ /A3 D5e /B3 G4e /B2 G4e /A2 C5e /G3 C5e /F#3 C5e /D3 C5e | /G3 C5e B4e /- G5e D5e B4e~ /G3 B4e /B3 G4e /G3 F#4e |
      /C4 E4q /- G5e E5e A5e /A2 E4e /C3 A4e /A2 G4e | /D3 F#4e F#4e /- A4e F#4e B4e~ /B2 B4e /D3 B4e /B2 A4e | /E3 G4q /- B4e G4e C5e /E3 G4e /A3 C5e /G3 B4e | /F#3 A4e /D3 A4e /D4 F#5e /C4 D5e /B3 D4q /B2 G3e /E3 G3e |
      /A2 C4e /G3 C4e /F#3 C4e /D3 C4e /G3 D5e~ /G2 D5e /B2 G4e /G2 G4e | /A2 C5e /G3 C5e /F#3 C5e /D3 C5e /G3 B4s A4s B4s C5s /G2 B4s C5s /B2 A4s B4s | /C3 G4s F#4s G4s A4s /- G4s B4s A4s B4s /A2 C5s B4s C5s D5s /- C5s D5s B4s C5s | /D3 A4s G4s A4s B4s /- A4s C5s B4s C5s /B2 D5s C5s D5s E5s /- D5s E5s C5s D5s |
      /E3 B4s A4s B4s C5s /- B4s D5s C5s D5s /C3 E5s D5s E5s F#5s /- E5s F#5s G5s A5s | /D3 F#5q /- A4e~ /E3 A4e /F#3 A4e~ /E3 A4e /F#3 D4e /B3 D4e | /E3 G4e G4e /- G4e /E3 G4e /D3 G4e F#4e /F#2 D3e /B2 D3e | /E2 G3e /D3 G3e /C#3 G3e /A2 G3e /D3 F#3s E3s F#3s G3s /- D4e C#4e |
      /G2 B3q /- D3s F#3s E3s F#3s /E2 G3s F#3s B3e /- E4e D4e | /A2 C#4e C#4e /- E3s G3s F#3s G3s /F#2 A3s G3s A3s B3s /- F#4e E4e | /B2 D4q /- F#3s A3s G3s A3s /G2 B3s A3s D4e /- G4e F#4e | /A2 E4e /E3 E4e /A3 E4e /G3 C#4e /F#3 A3e~ /E3 A3e /F#3 A4e /D3 F#4e |
      /G3 D4e~ /B2 D4e /D3 B3e /B2 G3e /G2 E3e /G3 B4e /E3 G4e /G3 E4e | /A3 C#4e C#4e /F#3 A3e. C#4s /G3 B3e. D4s /E3 C#4e. E4s | /F#3 D4e. F#4s /C#3 E4e. G4s /D3 F#4e E4s D4s /E3 C#4e B3e | /F#3 A3e~ /D3 A3e /A3 A4e. C#5s B4e. D5s /G3 C#5e. E5s |
      /F#3 D5e. F#5s /C#3 E5e. G5s /D3 F#5e E5s D5s /E3 C#5e B4e | /C#3 A4q~ /A2 A4e.~ /C#3 A4s~ /B2 A4e.~ /D3 A4s~ /C#3 A4e.~ /E3 A4s | /D3 A4e. /F#3 D5s /E3 C#5e. /G3 E5s /F#3 D5e. /A3 F#5s /G3 E5e. /B3 D5s | /A3 C#5q /F#3 D5e /D3 D5e /A3 C#5e /A2 C#5e /- F#5s E5s F#5s G5s |
      /D4 D5e. /D3 A4s A4q /- A5s G5s A5s G5s F#5s G5s F#5s G5s | /D4 D5e. /D3 A4s A4q /- A5s G5s A5s G5s F#5s G5s F#5s G5s | A5s G5s /D3 A4e A4e A4e /D4 D5q /- F#5s A5s /D4 D5e | /B3 D5e D5e /G3 G5e G5e /D4 F#5e /D3 F#5e /- D5e /F#3 D5e |
      /G3 D5q /A3 C#5q /D3 D5q /- D4e /F#3 D4e | /E3 G4e /D4 G4e /C#4 G4e /A3 G4e /D3 G4e F#4e /B2 G3e /G2 G3e | /A2 C4e /G3 C4e /F#3 C4e /D3 C4e /G3 B3s A3s B3s C4s /G2 G4e F#4e | /C3 E4q /- G3s B3s A3s B3s /A2 C4s B3s E4e /- A4e G4e |
      /D3 F#4e F#4e /B2 D5e B4e /E3 G4e /C3 E5e /A2 C5e /C3 A4e | /D3 F#4q /G2 B3e G3e /C3 E3e C4e A3e /A2 F#3e | /B2 D3e /G2 D3e /D3 D4e. F#4s E4e. G4s /C3 F#4e. A4s | /B2 G4e. B4s /F#3 A4e. C5s /G3 B4e /G2 A4s G4s /A2 F#4e E4e |
      /B2 D4e~ /G2 D4e~ /D3 D4h~ /C3 D4q | /B2 D4q~ /F#2 D4q /G2 D4e E4s D4s /C3 C4e B3e | /D3 A3q /D2 A4e D5e /G2 B4q /B3 D4e /G3 G4e | /D4 F#4q /B3 D5e /G3 G5e /D4 F#5e /D3 D5e /- G5s A5s B5s C6s |
      /G3 D5e. /G2 C5s B4q /- D5s C6s D5s C6s B5s C6s B5s C6s | /G3 D5e. /G2 C5s B4q /- D5s C6s D5s C6s B5s C6s B5s C6s | D5s C6s /G3 D5e D5e D5e /B3 G5q /- B5s C6s /G3 D5e | D5e D5e G5e G5e /C4 E5e /C3 E5e /- B5s A5s /B3 G5e |
      /A3 C5q. C5e /G3 B4q /B2 G3e /E3 G3e | /A2 C4e /G3 C4e /F#3 C4e /D3 C4e /G3 D5e~ /A3 D5e /B3 G4e /B2 G4e | /A2 C5e /G3 C5e /F#3 C5e /D3 C5e /G3 C5e B4e /- C3e C3e | F3e F3e F3e F3e /F3 G4e~ /E3 G4e C4e C4e |
      /D3 F4e F4e /- F4e /G3 F4e /C3 E4s D4s E4s F4s /- E4s F4s D4s E4s | /F3 C4s B3s C4s D4s /- C4s E4s D4s E4s /D3 F4s E4s F4s G4s /- F4s G4s E4s F4s | /G3 D4s C4s D4s E4s /- D4s F4s E4s F4s /E3 G4s F4s G4s A4s /- B4e B4e | /A3 C5q /- E4s G4s F#4s G4s /A2 A4s G4s D5e /- C5e~ /C3 C5s B4s |
      /D3 A4e A4e /B2 G3e. B3s /F#2 A3e. C4s /G2 B3e. D4s | /E3 C4e. E4s /B2 D4e. F4s /C3 E4s D4s C4e /A2 E4e F#4e | /G2 G4q /G3 G4e. B4s /F3 A4e. C5s /D3 B4e. D5s | /E3 C5e. E5s /B2 D5e. F5s /C3 E5s D5s C5e /A2 E5e F#5e |
      /B2 G5q /G2 G4q /A2 C4e. E4s /B2 D4e. F4s | /C3 E4e. G4s /F3 F4e. E4s /G3 D4e D4e /B3 D5e G5e | /C4 E5e~ /C3 E5e /E3 G5e /G3 D5e /C4 E5e /C3 C5e /- A5s G5s A5s F5s | /C4 C5e. /C3 G4s G4q /- G5s F5s G5s F5s E5s F5s E5s F5s |
      /C4 C5e. /C3 G4s G4q /- G5s F5s G5s F5s E5s F5s E5s F5s | G5s F5s /C3 G4e G4e G4e /C4 C5q /- E5s F5s /C4 C5e | C5e C5e C5e C5e /D3 C5q /G2 B4q | /D3 A4q. A4e /G2 B4q /- G3e G3e |
      C4e C4e C4e C4e /C4 D5e~ /B3 D5e G4e G4e | /A3 C5e C5e /D3 C5e C5e /G3 B4s A4s B4s C5s B4s C5s A4s B4s | /C4 G4s F#4s G4s A4s /- G4s B4s A4s B4s C5s B4s /A3 C5s D5s C5s D5s B4s C5s | /D4 A4s G4s /D3 A4s B4s /- A4s C5s B4s C5s D5s C5s D5s E5s /B3 D5s E5s /D3 C5s D5s |
      /E3 B4s A4s B4s C5s /- B4s C5s /E3 A4s B4s /A3 C5s B4s C5s D5s C5s D5s /G3 B4s C5s | /D4 A4e~ /D3 A4e /F#3 D5e /D3 C5e /G3 B4e~ /G2 B4e /B2 G5e /G2 F5e | /C3 E5s F5s D5e C5e B4e /D3 A4e A4e /B2 G4e~ /G2 G4s B4s | /F#3 A4e~ /D3 A4s C5s /G3 B4e. D5s /C3 C5e. E5s /D3 A4e. C5s |
      /G2 B4e. D5s /C3 C5e. E5s /D3 D5q.~ D5s~ /F#3 D5s | /E3 D5e.~ /G3 D5s /F#3 C5e. /A3 A4s /G3 B4e. /B3 G4s /A3 C5e. /C4 A4s | /B3 D5e. /G3 D5s /C4 C5e. /A3 B4s /D4 A4e /D3 A4e /B2 D5e /G2 D5e | /D3 D5e~ /D4 D5e /B3 D5e /G3 D5e /D4 D5e /D3 D5e /- G5s A5s B5s C6s |
      /G3 D5e. /G2 C5s B4q /- D5s C6s D5s C6s B5s C6s B5s C6s | /G3 D5e. /G2 C5s B4q /- D5s C6s D5s C6s B5s C6s B5s C6s | D5s C6s /G3 D5e D5e D5e /B3 G5q /- E5s D5s /B2 G5e | /C3 E5e D5e C5e B4e /D3 A4e A4e /- G5e /C3 C5e |
      /D3 A4q. A4e /G3 B4q /- G5e /G3 B4e | /C4 E5e /B3 D5e /A3 C5e /G3 C5e /F#3 C5e /G3 B4q /C3 A4e | /D3 A4q~ /D2 A4e A4e /G2 G4h | /G3 D5e~ /A3 D5e~ /B3 D5e /B2 G4e /A2 C5e /A3 C5e /D4 C5e /D3 C5e |
      /G3 C5e /G2 B4e /B2 G5e~ /E3 G5e /A2 G5e /A3 F#5s E5s /D4 F#5s G5s /D3 E5s F#5s | /G3 G5e /G2 D5e /B2 G5e /G2 F#5e /C3 E5s D5s /B2 E5s F#5s /C3 E5s G5s /E3 F#5s G5s | /A2 A5s G5s /A3 A5s B5s /B3 A5s B5s /C4 G5s A5s /D4 F#5s E5s F#5s G5s /D3 F#5s A5s G5s A5s | /- B5s A5s /B3 B5s C6s /C4 B5s C6s /D4 A5s B5s /E4 G5s F#5s G5s A5s /E3 G5s A5s /G3 F#5s G5s |
      /A3 E5s F#5s /B3 D5s E5s /C4 C5s D5s /C3 B4s C5s /D3 A4e /C3 D4e /D3 D5e~ /B2 D5e | /E3 D5e /D3 G4e /E3 C5e~ /A2 C5e /D3 C5e D5e /G3 B4e /C3 A4e | /D3 A4q~ /D2 A4e G4e /G2 G4h`,
  },
];
