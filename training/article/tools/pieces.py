"""The drawn chess men of the project's board diagrams: (kind, path) parts on a square of 100 units. White men are filled white with a dark edge."""
LIGHT, DARK, INK, WHITE = "#EFE8D8", "#A9BBA9", "#1C1B18", "#FFFFFF"
BASE = ('body', 'M22,90 L78,90 Q80,90 80,88 L80,85 Q80,82 77,82 L23,82 Q20,82 20,85 L20,88 Q20,90 22,90 Z')
PIECES = {
    "p": [BASE,
          ('body', 'M30,82 C31,70 38,62 42,57 L58,57 C62,62 69,70 70,82 Z'),
          ('body', 'M36,57 L64,57 Q66,57 66,55 L66,52 Q66,50 64,50 L36,50 Q34,50 34,52 L34,55 Q34,57 36,57 Z'),
          ('body', 'M50,24 A13,13 0 1 1 49.99,24 Z'),
          ],
    "n": [BASE,
          ('body', 'M30,82 L32,74 C34,66 41,61 46,57 C40,57 33,59 27,61 C20,63 15,59 17,52 C18,48 22,46 25,42 L31,34 C33,29 36,25 40,23 L42,11 L49,20 C63,21 75,33 77,50 C79,64 75,74 73,82 Z'),
          ('line', 'M49,22 C61,27 68,38 70,52 C71,62 69,72 68,80'),
          ('dot', 'M37,34 A2.8,2.8 0 1 1 36.99,34 Z'),
          ('dot', 'M22,53.5 A1.8,1.8 0 1 1 21.99,53.5 Z'),
          ],
    "b": [BASE,
          ('body', 'M28,82 Q50,74 72,82 L66,71 L34,71 Z'),
          ('body', 'M34,71 L66,71 L66,64 L34,64 Z'),
          ('body', 'M50,19 C65,31 69,46 62,64 L38,64 C31,46 35,31 50,19 Z'),
          ('body', 'M50,8 A5.5,5.5 0 1 1 49.99,8 Z'),
          ('line', 'M56,31 L45,45'),
          ('line', 'M37,64 L63,64'),
          ],
    "r": [BASE,
          ('body', 'M26,82 L74,82 L74,75 L26,75 Z'),
          ('body', 'M32,75 L35,41 L65,41 L68,75 Z'),
          ('body', 'M28,41 L72,41 L72,33 L28,33 Z'),
          ('body', 'M28,33 L28,15 L38,15 L38,22 L45,22 L45,15 L55,15 L55,22 L62,22 L62,15 L72,15 L72,33 Z'),
          ('line', 'M36,41 L64,41'),
          ('line', 'M33,75 L67,75'),
          ],
    "q": [BASE,
          ('body', 'M32,64 L27,82 L73,82 L68,64 Z'),
          ('body', 'M31,64 L69,64 L69,58 L31,58 Z'),
          ('body', 'M31,58 L20,30 L35,46 L37,23 L46,43 L50,18 L54,43 L63,23 L65,46 L80,30 L69,58 Z'),
          ('body', 'M20,25.5 A4.5,4.5 0 1 1 19.99,25.5 Z'),
          ('body', 'M37,18.5 A4.5,4.5 0 1 1 36.99,18.5 Z'),
          ('body', 'M50,13 A4.5,4.5 0 1 1 49.99,13 Z'),
          ('body', 'M63,18.5 A4.5,4.5 0 1 1 62.99,18.5 Z'),
          ('body', 'M80,25.5 A4.5,4.5 0 1 1 79.99,25.5 Z'),
          ('line', 'M33,64 L67,64'),
          ],
    "k": [BASE,
          ('body', 'M32,64 L27,82 L73,82 L68,64 Z'),
          ('body', 'M30,64 L70,64 L70,58 L30,58 Z'),
          ('body', 'M47,44 L47,30 L40,30 L40,23 L47,23 L47,9 L53,9 L53,23 L60,23 L60,30 L53,30 L53,44 Z'),
          ('body', 'M30,58 C21,47 26,33 39,35 C44,36 48,41 50,46 C52,41 56,36 61,35 C74,33 79,47 70,58 Z'),
          ('line', 'M32,64 L68,64'),
          ],
}

def piece(kind, white, x, y, size, edge=4.2):
    fill, inner = (WHITE, INK) if white else (INK, WHITE); o = [f'<g transform="translate({x:.2f},{y:.2f}) scale({size / 100:.4f})">']
    for part, d in PIECES[kind]:
        o.append(f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{edge}" stroke-linejoin="round"/>' if part == "body" else
                 f'<path d="{d}" fill="none" stroke="{inner}" stroke-width="{edge * .8:.2f}" stroke-linecap="round"/>' if part == "line" else f'<path d="{d}" fill="{inner}"/>')
    return "".join(o) + "</g>"
