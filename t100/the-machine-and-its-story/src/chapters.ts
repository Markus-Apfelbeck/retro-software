// The history chapters, in English and in Japanese.
//
// Every statement is taken from three documents of the collection and from nothing else:
//   - documentation/t100/RESEARCH-2026-11-14.md (the research note; branch library/t100-research),
//   - the README of the pack t100.collection.press-and-brochures (the same branch),
//   - t100/README.md.
// Prices, dates, names and figures are written as those documents give them. Each page names its
// sources at its foot.
//
// THE JAPANESE TEXT IS MACHINE-WRITTEN AND HAS NOT BEEN REVIEWED BY A JAPANESE READER (project
// decision of 14 Nov 2026). It was written from the same facts, then translated back into English
// from the Japanese alone and compared; the disk's language page says so in both languages.
// Product names, American company names and persons' names stay in Latin letters, as the
// documents give them.

export interface Chapter {
  /** English: the heading and the paragraphs, in the machine's own type (characters both machines share). */
  heading: string;
  body: string[];
  /** The sources, two lines at the page's foot. */
  sources: string[];
}

export interface JaChapter {
  heading: string;
  /** Paragraphs; an array is a list, set line by line as written (a line holds 26 cells). */
  body: (string | string[])[];
  /** The sources, one line of the machine's own type (Latin letters: both machines have them). */
  sources: string;
}

export const CHAPTERS: Chapter[] = [
  {
    heading: "1981: TOSHIBA BUILDS A PERSONAL COMPUTER",
    body: [
      "In the autumn of 1981 Toshiba announced the Pasopia PA7010 in Japan: a Z80A at 4 MHz, 64 KB of memory, and T-BASIC by Microsoft in 32 KB of ROM.",
      "In January 1982 the same machine was shown at the Winter Consumer Electronics Show as the Toshiba T100, with Greek letters and mathematical signs where the Pasopia has katakana.",
      "Its screen memory is not in the Z80's address space. Every byte goes through two ports and waits for the end of a scan line: 15,700 bytes a second at most. That is why it was slow, and why this disk draws the way it does.",
    ],
    sources: ["Sources: ASCII, Pasopia no naibu kouzou (1983), preface; Creative Computing,", "November 1983, p.10; Toshiba T100 Technical Reference, pp.6-8, 39-43."],
  },
  {
    heading: "THE MACHINE: A SCREEN BEHIND PORTS",
    body: [
      "A Z80A at 3.9936 MHz and 64 KB of RAM. One OUT to port 3Ch switches the 32 KB ROM away, so that a program can own all 64 KB.",
      "Text is 36 x 24 or 80 x 25. BASIC draws 160 x 100 dots in eight colours, or 640 x 200 dots, where the byte that sets a colour takes a character cell. A third mode, 160 x 200 dots in eight colours, is reached by no BASIC statement.",
      "Sound is one square-wave voice. The pack slot takes a ROM PACK of 32 KB in place of the internal ROM, or a battery-backed RAM pack of 16K or 32K, which serves as \"disk drive 5\".",
    ],
    sources: ["Sources: Toshiba T100 Technical Reference, pp.6-17, 38-43; Programmer's", "Reference Manual; ASCII book (1983), 3-5-1; Creative Computing, November 1983."],
  },
  {
    heading: "1982: THE T100 IN AMERICA",
    body: [
      "The PA7010 was sold abroad: in the United States as the Toshiba T100 (PA7010U). T-BASIC 1.1 in ROM, 29,066 bytes free; on disk T-DISK BASIC, 24,820 free, and CP/M 2.2.",
      "A bundle came with it: Word Right, NAD and Magic Worksheet from Structured Systems Group, MatheMagic and GraphMagic from International Software Marketing, Analyst, Q-Sort and Prism.",
      "In November 1983 David H. Ahl evaluated the machine in Creative Computing. A photograph there shows two boys at a T100 in Toshiba's display centre in Tokyo: \"the games that had them entranced are not available in the US\".",
    ],
    sources: ["Sources: Creative Computing, November 1983, p.10 ff. (D. H. Ahl, \"Toshiba", "T100\"); the project's notes on the machine (t100/README.md)."],
  },
  {
    heading: "THE SOFTWARE: BASIC, WITH MACHINE CODE INSIDE",
    body: [
      "The programs of 1982 are BASIC; those that needed speed carry machine-code routines that BASIC loads and calls. No title in machine code throughout could be documented.",
      "Toshiba's Game Highlight tape opens with GPUTG: 1,536 bytes of graphics code that Draw Poker and Blackjack call. Hudson Soft's Pasopia Derby pokes 448 bytes from DATA lines and fits them to the ROM it finds. Micro Cabin's The Golf is pure T-BASIC.",
      "Prism: a Storydisk (International Software Marketing, 1982), 270 lines of T-DISK BASIC, plays one note at a time while a page of text waits for a key.",
    ],
    sources: ["Sources: the tapes and disks themselves, read and run on the project's", "emulator (research note of 14 November 2026, sections 3.1 to 3.5)."],
  },
  {
    heading: "1983: A LIQUID CRYSTAL DISPLAY, AND A FAMILY",
    body: [
      "An option gave the T100 a liquid crystal display of 320 x 64 dots: 8 lines of 40 characters. With it came the Portability Kit and its software: Memopad, Smalterm, Expense/Accounter, LCD and LCD3D.",
      "The reviewer took the panel for that of the TRS-80 Model 100, which has 240 x 64 dots: it cannot be the same.",
      "In Japan the family grew: BYTE's report on personal computing in Japan (September 1983) presents the Pasopia 5 and 7 and names the Pasopia 16. The Pasopia 5, PA7005, took over the Pasopia's hardware and software: 64 KB RAM, 32 KB BASIC ROM, 16 KB video RAM, 99,800 yen.",
    ],
    sources: ["Sources: Creative Computing, November 1983; Toshiba, Pasopia 5 pamphlet (about", "1984); BYTE, September 1983, p.254; Toshiba's documents of the display option."],
  },
  {
    heading: "WHY IT STAYED SMALL, AND WHAT IS LEFT",
    body: [
      "Sales were weak. The video memory lay behind an unusual window of I/O ports, and its details were not published at first: the book that explains them, ASCII's Pasopia no naibu kouzou, came in February 1983, over a year after the launch. Few real-time games appeared.",
      "A Japanese writer in 2023: drawing was slow, and porting games was too hard.",
      "What is left: the manuals, six cassettes, some disks, the ROMs. And this disk of 2026, which does what the old programs did not: music under moving pictures, the third graphics mode, a scroll by the CRT controller, all 64 KB.",
    ],
    sources: ["Sources: ja.wikipedia, \"Pasopia\" (read 14 November 2026); kzn, note.com,", "30 November 2023; research note of 14 November 2026, sections 3.4 and 3.5."],
  },
];

export const JA_CHAPTERS: JaChapter[] = [
  {
    heading: "第1章　1981年：東芝がパソコンを作る",
    body: [
      "1981年の秋、東芝は日本でパソピアPA7010を発表しました。CPUは4MHzのZ80A、メモリは64KBで、32KBのROMにマイクロソフト製のT-BASICを備えていました。",
      "1982年1月、同機が冬のコンシューマー・エレクトロニクス・ショーで東芝T100として公開されました。パソピアのカタカナの位置に、T100はギリシャ文字と数学記号を持っています。",
      "画面のメモリはZ80のアドレス空間にありません。1バイトごとに二つのポートを通り、走査線の終わりを待ちます。毎秒最大15700バイトです。そのため描画は遅く、このディスクもそれに合わせて描いています。",
    ],
    sources: "Sources: ASCII book (1983), preface; Creative Computing 11/1983; Tech. Ref.",
  },
  {
    heading: "第2章　機械：ポートの向こうの画面",
    body: [
      "CPUは3.9936MHzのZ80A、RAMは64KBです。32KBのROMはポート3Chへの出力ひとつで切り離せるので、プログラムは64KBすべてを使えます。",
      "文字の画面は36桁24行または80桁25行です。BASICは160×100ドットを8色で、または640×200ドットを描きます。640×200ドットでは、色を決めるバイトが1文字分の場所を取ります。三つ目のモードは160×200ドットの8色ですが、BASICのどの命令もこのモードを選べません。",
      "音は矩形波が1声だけです。パックのスロットには、内蔵ROMの代わりになる32KBのROMパックか、電池で内容を保つ16Kまたは32KのRAMパックが入ります。これは「ディスクドライブ5」として働きます。",
    ],
    sources: "Sources: Tech. Ref.; Programmer's Ref.; ASCII book; Creative Computing 11/1983",
  },
  {
    heading: "第3章　1982年：アメリカのT100",
    body: [
      "PA7010は海外でも販売されました。アメリカでは東芝T100（型番PA7010U）という名前でした。",
      "Creative Computing誌の1983年11月号で、David H. Ahlがこの機械を評価しました。記事には、東京の東芝のショールームでT100に向かう二人の少年の写真があります。説明文は、二人を夢中にさせたゲームは「アメリカでは手に入らない」と書いています。",
      [
        "ROM：T-BASIC 1.1",
        "ディスク：T-DISK BASIC、CP/M 2.2",
        "付属のソフトウェア：",
        "・Structured Systems Group",
        "　　Word Right、NAD、",
        "　　Magic Worksheet",
        "・International Software",
        "　Marketing",
        "　　MatheMagic、GraphMagic",
        "・ほかに　Analyst、Q-Sort、Prism",
      ],
    ],
    sources: "Sources: Creative Computing 11/1983 p.10 ff. (D. H. Ahl); t100/README.md",
  },
  {
    heading: "第4章　ソフトウェア：BASICと機械語",
    body: [
      "1982年のプログラムはBASICです。速さが必要なものは、BASICが呼び出す機械語のルーチンを持っていました。機械語だけの作品は確認できませんでした。",
      ["・Game Highlight（東芝、テープ）", "　1536バイトの描画ルーチンGPUTGで始まり、", "　Draw PokerとBlackjackが", "　それを呼び出します。"],
      ["・Pasopia Derby（ハドソンソフト）", "　DATA文の448バイトをPOKEし、", "　見つけたROMに合わせて直します。"],
      ["・The Golf（マイクロキャビン）", "　T-BASICだけで書かれています。"],
      ["・Prism: a Storydisk（1982年）", "　270行のT-DISK BASICと絵のファイルで", "　できています。音を一つずつ鳴らし、そのあいだ", "　文章のページはキーを待っています。"],
    ],
    sources: "Sources: the tapes and disks, read and run (research note 14 Nov 2026, 3.1-5)",
  },
  {
    heading: "第5章　1983年：液晶ディスプレイと兄弟機",
    body: [
      "オプションでT100に液晶ディスプレイが付きました。320×64ドット、40文字8行です。あわせてPortability Kitが用意されました。",
      ["　Portability Kitのソフトウェア：", "　　Memopad、Smalterm、LCD、", "　　LCD3D、Expense/Accounter"],
      "評者はこのパネルをTRS-80 Model 100のものと同じだと書きました。しかしModel 100のパネルは240×64ドットです。同じパネルではありえません。",
      "日本では兄弟機が増えました。BYTE誌1983年9月号の、日本のパソコン事情の記事は、パソピア5とパソピア7を紹介し、パソピア16の名前を挙げています。パソピア5（PA7005）は、パソピアのハードウェアとソフトウェアの資産を受け継ぐ機械でした。RAMは64KB、BASICのROMは32KB、ビデオRAMは16KBで、価格は99,800円でした。",
    ],
    sources: "Sources: Creative Computing 11/1983; Pasopia 5 pamphlet; BYTE 9/1983 p.254",
  },
  {
    heading: "第6章　なぜ小さく終わったか、何が残ったか",
    body: [
      "売れ行きは振るいませんでした。ビデオメモリは、普通とは違うI/Oポートの窓の向こうにあり、その仕様は最初は公開されませんでした。それを説明した本、アスキーの『パソピアの内部構造』が出たのは1983年2月で、発売から1年以上あとです。リアルタイムのゲームはほとんど現れませんでした。",
      "2023年、日本の書き手は「描画は遅い、ゲームの移植が大変過ぎ」と書いています。",
      "残ったのは、マニュアル、6本のカセット、何枚かのディスク、そしてROMです。それに、2026年に書かれたこのディスクがあります。昔のプログラムがしなかったことをします。動く絵の下で鳴り続ける音楽、三つ目のグラフィックモード、CRTコントローラによるスクロール、64KBすべての利用です。",
    ],
    sources: "Sources: ja.wikipedia \"Pasopia\"; kzn, note.com, 30 Nov 2023; research note 3.4",
  },
];

/** The closing page: what this disk is, its tools, and how it gets onto a real disk. */
export const CLOSING: Chapter = {
  heading: "NEW SOFTWARE FOR AN OLD MACHINE",
  body: [
    "A disk in Z80 machine code for the Toshiba T100 and the Pasopia PA7010, written in 2026. It uses only documented hardware behaviour and has not yet run on a real machine.",
    "Tools: the ASM80 assembler by Martin Maly and the project's emulator with Toshiba's ROM. Japanese type: k8x12 by Num Kadoma. The Japanese text is machine-written and has not been reviewed.",
    "To a real disk: a Greaseweazle writes the pack's ImageDisk file (.imd) to a double-density 5.25-inch disk: 35 cylinders, 2 sides, 16 records of 256 bytes a track, cylinder 0 side 0 in single density.",
  ],
  sources: ["Sources of the chapters: the research note of 14 November 2026; the README of", "the pack t100.collection.press-and-brochures; t100/README.md."],
};

export const JA_CLOSING: JaChapter = {
  heading: "このディスクについて",
  body: [
    "これは古い機械のための新しいソフトウェアです。東芝T100とパソピアPA7010のために、2026年にZ80の機械語で書かれた、自分で起動するディスクです。文書に書かれているハードウェアの動作だけを使っています。本物の機械ではまだ動かしていません。",
    [
      "・アセンブラ　ASM80（Martin Maly）",
      "・エミュレータ　このプロジェクトのもの",
      "・日本語の文字　k8x12（Num Kadoma）",
    ],
    "日本語の文章は機械が書いたもので、日本語を読む人の確認を受けていません。",
    "本物のディスクに書くには、パックにあるImageDisk形式のファイル（.imd）を、Greaseweazleで5.25インチの倍密度ディスクに書き込みます。35シリンダ、両面、1トラックに256バイトのレコードが16個で、シリンダ0のサイド0だけは単密度です。",
  ],
  sources: "Sources: research note 14 Nov 2026; t100.collection.press-and-brochures",
};

/** The text pages in their order: the six chapters, then the closing page (number 7). */
export const TEXT_PAGES: Chapter[] = [...CHAPTERS, CLOSING];
export const JA_TEXT_PAGES: JaChapter[] = [...JA_CHAPTERS, JA_CLOSING];
