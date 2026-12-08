# NeXT

Programs for the NeXT computers under OPENSTEP 4.2.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| Messiah.app (Handel's *Messiah* on the DSP56001 with light on the NeXTdimension; Georg, 2026), work in progress | `messiah/` | none yet: held back until the guest build is shown to be reproducible (README) | [Run it](messiah/README.md#run-it) | [Build it](messiah/README.md#build-it) |

NeXT programs are built inside OPENSTEP with its own Developer tools, which are not free software. What can be
checked without them is checked on the host: `sh messiah/gen.sh` makes the generated sources and compares them with
`messiah/GENERATED.sha256`, byte for byte.
