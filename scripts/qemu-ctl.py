#!/usr/bin/env python3
"""Minimal QMP client for the QEMU test VM.

Usage: qemu-ctl.py SOCKET COMMAND [ARGS...]
  screendump OUT.ppm        save a screenshot of the graphic console (PPM)
  key KEY [KEY...]          tap keys in order (QEMU QKeyCode names); use
                            "ctrl-alt-f2" (hyphen) for a chord
  click X Y                 move the usb-tablet pointer to X,Y and left click
  move X Y                  move the usb-tablet pointer to X,Y
  button NAME               press mouse button once (left/right/middle)
  type TEXT                 type an ASCII string (letters, digits, punctuation)
  hmp "monitor command"     run a HMP monitor command
  status                    print VM status
  quit                      power down the VM
"""
import json
import socket
import sys
import time

SCREEN_W, SCREEN_H = 1280, 800


class QMP:
    def __init__(self, path):
        self.s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.s.settimeout(20)
        self.s.connect(path)
        self.f = self.s.makefile("rwb")
        self._read()  # greeting
        self.cmd("qmp_capabilities")

    def _read(self):
        while True:
            line = self.f.readline()
            if not line:
                raise RuntimeError("QMP connection closed")
            msg = json.loads(line)
            if "event" in msg:
                continue
            return msg

    def cmd(self, execute, arguments=None):
        req = {"execute": execute}
        if arguments:
            req["arguments"] = arguments
        self.f.write(json.dumps(req).encode() + b"\n")
        self.f.flush()
        resp = self._read()
        if "error" in resp:
            raise RuntimeError(f"QMP {execute} error: {resp['error']}")
        return resp.get("return")

    def key_tap(self, name, hold=0):
        args = {"keys": [{"type": "qcode", "data": name}]}
        if hold:
            args["hold-time"] = hold
        self.cmd("send-key", args)

    def key_chord(self, names):
        self.cmd("send-key", {"keys": [{"type": "qcode", "data": n} for n in names]})

    def move(self, x, y):
        ax = int(x * 32767 / (SCREEN_W - 1))
        ay = int(y * 32767 / (SCREEN_H - 1))
        events = [
            {"type": "abs", "data": {"axis": "x", "value": ax}},
            {"type": "abs", "data": {"axis": "y", "value": ay}},
        ]
        self.cmd("input-send-event", {"events": events})

    def button(self, name="left"):
        self.cmd("input-send-event", {"events": [
            {"type": "btn", "data": {"down": True, "button": name}},
        ]})
        time.sleep(0.08)
        self.cmd("input-send-event", {"events": [
            {"type": "btn", "data": {"down": False, "button": name}},
        ]})

    def click(self, x, y, name="left"):
        self.move(x, y)
        time.sleep(0.15)
        self.button(name)


QCODES = {" ": "spc", "=": "equal", ",": "comma", ".": "period", "-": "minus",
          "/": "slash", ";": "semicolon", "'": "apostrophe", "\n": "ret",
          "!": "shift-1", "@": "shift-2", "#": "shift-3", "$": "shift-4",
          "%": "shift-5", "^": "shift-6", "&": "shift-7", "*": "shift-8",
          "(": "shift-9", ")": "shift-0", "_": "shift-minus", "+": "shift-equal",
          ":": "shift-semicolon", '"': "shift-apostrophe", "?": "shift-slash"}


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    q = QMP(sys.argv[1])
    c = sys.argv[2]
    if c == "screendump":
        q.cmd("screendump", {"filename": sys.argv[3]})
        print("screendump", sys.argv[3])
    elif c == "key":
        for k in sys.argv[3:]:
            parts = k.split("-")
            if len(parts) > 1:
                q.key_chord(parts)
            else:
                q.key_tap(k)
            time.sleep(0.08)
        print("sent", sys.argv[3:])
    elif c == "click":
        q.click(int(sys.argv[3]), int(sys.argv[4]))
        print("click", sys.argv[3], sys.argv[4])
    elif c == "move":
        q.move(int(sys.argv[3]), int(sys.argv[4]))
        print("move", sys.argv[3], sys.argv[4])
    elif c == "button":
        q.button(sys.argv[3] if len(sys.argv) > 3 else "left")
        print("button")
    elif c == "type":
        for ch in sys.argv[3]:
            code = QCODES.get(ch, ch)
            if "-" in code:
                q.key_chord(code.split("-"))
            elif ch.isupper():
                q.key_chord(["shift", ch.lower()])
            else:
                q.key_tap(code)
            time.sleep(0.03)
        print("typed", repr(sys.argv[3]))
    elif c == "hmp":
        print(q.cmd("human-monitor-command", {"command-line": sys.argv[3]}))
    elif c == "status":
        print(q.cmd("query-status"))
    elif c == "quit":
        q.cmd("quit")
        print("quit")
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
