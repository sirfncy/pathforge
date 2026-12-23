#!/usr/bin/env python3
"""tools/exe_icon.py <exe>: gives the icon in the Windows program the name that the engine looks for.

Godot 4.7.2 exports it under a name that points at nothing. The window is then born with Windows' own
blank icon, and the taskbar keeps that one if the game is too busy to answer when it asks again."""
import struct
import sys

NAME = "GODOT_ICON"  # as in display_server_windows.cpp
GROUP_ICON = 14
HIGH = 0x80000000


def name_icon(exe: bytearray) -> str:
    def u16(at: int) -> int:
        return struct.unpack_from("<H", exe, at)[0]

    def u32(at: int) -> int:
        return struct.unpack_from("<I", exe, at)[0]

    def entries(table: int) -> range:
        return range(table + 16, table + 16 + 8 * (u16(table + 12) + u16(table + 14)), 8)

    head = u32(0x3C) + 24  # the optional header
    sections = range(head + u16(head - 4), head + u16(head - 4) + 40 * u16(head - 18), 40)
    directory = head + 128  # where the resources are, and how much they take
    section = next(s for s in sections if u32(s + 12) == u32(directory))
    room, root = u32(section + 16), u32(section + 20)
    icons = next(root + (u32(e + 4) & ~HIGH) for e in entries(root) if u32(e) == GROUP_ICON)
    entry = entries(icons)[0]
    at = root + (u32(entry) & ~HIGH)
    if exe[at + 2:at + 2 + 2 * u16(at)] == NAME.encode("utf-16-le"):
        return "The icon has its name already"
    name = struct.pack("<H", len(NAME)) + NAME.encode("utf-16-le")
    end = (u32(section + 8) + 3) & ~3
    if end + len(name) > room or any(exe[root + end:root + end + len(name)]):
        return "NOTE: no room for the icon's name, so the taskbar may show a blank icon"
    exe[root + end:root + end + len(name)] = name
    struct.pack_into("<I", exe, entry, HIGH | end)
    for size in (section + 8, directory + 4):
        struct.pack_into("<I", exe, size, end + len(name))
    return ""


if __name__ == "__main__":
    with open(sys.argv[1], "r+b") as file:
        program = bytearray(file.read())
        said = name_icon(program)
        if said:
            print(said)
        else:
            file.seek(0)
            file.write(program)
