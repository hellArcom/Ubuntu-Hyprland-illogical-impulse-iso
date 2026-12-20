#!/usr/bin/env python3
"""Send a command to the QEMU serial console (ttyS0) and print its output.

Usage: serial-run.py LOGFILE SOCKET_PATH "command" [timeout_seconds]
The live session's shell on ttyS0 must already be logged in (ubuntu, empty password).
The QEMU serial chardev logs guest output to LOGFILE; we send the command through
SOCKET_PATH and read the result from LOGFILE.
"""
import os
import re
import socket
import sys
import time

logfile, sock_path, cmd = sys.argv[1], sys.argv[2], sys.argv[3]
timeout = float(sys.argv[4]) if len(sys.argv) > 4 else 15.0
marker = f"__END_{os.getpid()}__"

start = os.path.getsize(logfile)
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(2)
s.connect(sock_path)
s.sendall(f"{cmd}; echo {marker}\n".encode())
time.sleep(0.3)
s.close()


def clean(raw: bytes) -> str:
    text = raw.decode("utf-8", "replace").replace("\r", "")
    text = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", text)
    text = re.sub(r"\x1b\][^\x07\x1b]*(\x07|\x1b\\)", "", text)
    text = re.sub(r"\x1b[()][A-Za-z0-9]", "", text)
    return text


deadline = time.time() + timeout
raw = b""
while time.time() < deadline:
    if os.path.exists(logfile):
        with open(logfile, "rb") as f:
            f.seek(start)
            raw = f.read()
        if re.search(r"(?m)^" + re.escape(marker) + r"$", clean(raw)):
            break
    time.sleep(0.25)

text = clean(raw)
m = re.search(r"(?m)^" + re.escape(marker) + r"$", text)
found = m is not None
idx = m.start() if found else -1
if found:
    text = text[:idx]
# remove echoed command line(s) up to the first newline
lines = text.split("\n")
out = []
skip = True
for ln in lines:
    if skip and (cmd[:25] in ln or ln.strip() == ""):
        continue
    skip = False
    out.append(ln)
print("\n".join(out).strip())
if not found:
    print("__TIMEOUT__")
