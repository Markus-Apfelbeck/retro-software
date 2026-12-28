"""uci_options: set an engine's UCI options from python-chess so that every one of them reaches the engine.

python-chess's configure() keeps back an option whose value equals the default the engine announced. Willi's and Karl's
option Profile (and any option like it) changes many others behind it, so after

    engine.configure({"Profile": "light", "Razoring": True})

Razoring is off: its announced default was true, and it was never sent. set_options() writes one setoption line for each
option, in the order given, reads them back from the library's log of the lines sent, and stops the script if one is missing:

    engine = chess.engine.SimpleEngine.popen_uci("build/willi")
    set_options(engine, WILLI_A500)
    ... games ...
    check_options(engine)           # no option was sent since

    python3 tools/uci_options.py PROGRAM [NAME=VALUE ...]    shows the lines; without options those of WILLI_A500

An engine does not answer a setoption line. That the options do what is meant shows in the bench signature under the same
options (`willi bench 4 NAME=VALUE ...` against tests/signatures.json).

Our own code, MIT licence.
"""
import logging
import re
import sys

# CalcSim Chess Amiga 500, 2026.10, 2026.11 and, with BarePawns=true, 2027 RC1 (amiga/a500.c); Profile first, because it sets the others.
WILLI_A500 = ["Profile=light", "HashKB=256", "QSearchTT=true", "TTEval=true", "GradedThreats=true", "SecondFit=true",
              "Razoring=true", "Net=true", "NetMargins=true"]


class _Sent(logging.Handler):
    """The setoption lines in python-chess's log, by engine."""
    def __init__(self):
        super().__init__(logging.DEBUG)
        self.lines = {}

    def emit(self, record):
        found = re.search(r"\(pid=(\d+)\)>: << (setoption .*)", record.getMessage())
        if found:
            self.lines.setdefault(int(found.group(1)), []).append(found.group(2))


_sent = _Sent()


def _pid(engine):
    return engine.transport.get_pid()


def set_options(engine, options):
    """options: NAME=VALUE strings, or a dictionary (true and false for bool). Returns the lines sent."""
    import chess.engine
    if _sent not in chess.engine.LOGGER.handlers:
        chess.engine.LOGGER.addHandler(_sent)
        chess.engine.LOGGER.setLevel(logging.DEBUG)
        chess.engine.LOGGER.propagate = False           # otherwise every line would go to the root logger as well
    if isinstance(options, dict):
        options = ["%s=%s" % (k, str(v).lower() if isinstance(v, bool) else v) for k, v in options.items()]
    wanted = []
    for option in options:
        name, value = option.split("=", 1)
        if name not in engine.options:
            raise ValueError("the engine has no option " + name)
        wanted.append("setoption name %s value %s" % (name, value))
    before = len(_sent.lines.get(_pid(engine), []))
    for line in wanted:
        engine.protocol.loop.call_soon_threadsafe(engine.protocol.send_line, line)
    engine.ping()                                       # the engine has read them all when it answers isready
    if _sent.lines.get(_pid(engine), [])[before:] != wanted:
        raise RuntimeError("options sent: %s, wanted: %s" % (_sent.lines.get(_pid(engine), [])[before:], wanted))
    engine.willi_options = getattr(engine, "willi_options", []) + wanted
    return wanted


def check_options(engine):
    """Stops the script if any setoption line went out beside those of set_options()."""
    if _sent.lines.get(_pid(engine), []) != engine.willi_options:
        raise RuntimeError("options sent behind set_options(): %s" % _sent.lines.get(_pid(engine)))


def main():
    import chess.engine
    engine = chess.engine.SimpleEngine.popen_uci(sys.argv[1])
    print("\n".join(set_options(engine, sys.argv[2:] or WILLI_A500)))
    engine.quit()


if __name__ == "__main__":
    main()
