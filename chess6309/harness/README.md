# run6809, the bare machine for the machine code

Runs the code of `../asm/` on the CalcSim project's MC6809E and HD6309E models, cycle for cycle: 64 KB of RAM, the table's 8 KB window with
its bank register, a clock counter; no interrupts, no video, no ROM. The head of `src/main.rs` lists the commands.

The processor models (`chip-mc6809`) belong to the project's emulators and are not in this repository. `../core` must be a
link to a checkout of `calcsim-native` that has it:

```
ln -s /path/to/calcsim-native chess6309/core
cargo build --release --offline --manifest-path chess6309/harness/Cargo.toml
```

`../build.sh` runs these tests when `../core` is there and says so when it is not.
