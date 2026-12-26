#!/usr/bin/env python3
"""Puts docs/world-events.json into the app, as the copy it uses when GitHub can't be reached.
Run it from the repository's folder before a release, after changing the list."""
import base64, json, re, zlib

text = open("docs/world-events.json", encoding="utf-8").read()
events = json.loads(text)["events"]
c = zlib.compressobj(9, zlib.DEFLATED, -15)
packed = base64.b64encode(c.compress(text.encode()) + c.flush()).decode()
path = "Sources/WidgetsWindow/Widgets/WorldData.swift"
swift = open(path, encoding="utf-8").read()
swift, n = re.subn(r'(static let listData = ")[^"]*', lambda m: m.group(1) + packed, swift)
assert n == 1
open(path, "w", encoding="utf-8").write(swift)
print(f"{len(events)} events packed. Change their number in ReaderChecks.swift too, if it's another.")
