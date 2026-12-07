#!/usr/bin/env python3
"""Compile a single Papyrus .psc file and (optionally) anonymize the
resulting .pex header. Invoked by CMake's add_papyrus_target (see
cmake/Papyrus.cmake) once per .psc file.

On non-Windows hosts, PapyrusCompiler.exe is run under `wine` (override
with the WINE environment variable). Wine maps the host filesystem root to
a Z: drive by default, so plain Linux paths passed on the command line are
resolved transparently -- no path translation is implemented here.
"""
import argparse
import os
import platform
import struct
import subprocess
import sys


def build_command(exe_path: str, args: list[str]) -> list[str]:
    """Wrap `exe_path` with wine when not running on Windows."""
    if platform.system() == "Windows":
        return [exe_path] + args
    wine = os.environ.get("WINE", "wine")
    return [wine, exe_path] + args


def compile_script(compiler, source, outdir, flags, includedirs, optimize):
    args = [
        source,
        f"-f={flags}",
        f"-o={outdir}",
        f"-i={';'.join(includedirs)}",
        "-q",
    ]
    if optimize:
        args.append("-optimize")

    proc = subprocess.run(
        build_command(compiler, args),
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.exit(f"PapyrusCompiler failed (exit {proc.returncode}): "
                 f"{compiler} {' '.join(args)}")


def _read_str(buf: bytes, offset: int, little: bool):
    (size,) = struct.unpack_from("<H" if little else ">H", buf, offset)
    raw = buf[offset + 2 : offset + 2 + size]
    text = raw.decode("latin-1").replace("\0", "")
    next_offset = offset + 2 + size
    return text, size, next_offset


def _write_str(buf: bytearray, offset: int, size: int, text: str):
    n = min(len(text), size)
    data = text.encode("latin-1")[:n]
    buf[offset + 2 : offset + 2 + n] = data
    if n < size:
        buf[offset + 2 + n : offset + 2 + size] = b"\0" * (size - n)


def anonymize_pex(path):
    """Strip the compiling user/computer name and absolute source path
    from a compiled .pex header, in place."""
    with open(path, "rb") as f:
        buf = bytearray(f.read())

    (magic_le,) = struct.unpack_from("<I", buf, 0)
    if magic_le == 0xFA57C0DE:
        little = True
    elif magic_le == 0xDEC057FA:
        little = False
    else:
        print(f"anonymize: invalid magic in {path}, skipping")
        return

    offset = 16  # byte offset after magic(4) + version(2) + compileTime(8)

    script_path, size, offset = _read_str(buf, offset, little)
    script_name = os.path.basename(script_path.replace("\\", "/"))
    changed = False
    if script_path != script_name:
        _write_str(buf, offset - size - 2, size, script_name)
        changed = True

    user_name, size, offset = _read_str(buf, offset, little)
    mask = "x" * len(user_name)
    if user_name != mask:
        _write_str(buf, offset - size - 2, size, mask)
        changed = True

    computer_name, size, offset = _read_str(buf, offset, little)
    mask = "X" * len(computer_name)
    if computer_name != mask:
        _write_str(buf, offset - size - 2, size, mask)
        changed = True

    if changed:
        with open(path, "wb") as f:
            f.write(buf)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", required=True, help="Path to PapyrusCompiler(.exe)")
    parser.add_argument("--source", required=True, help="Path to the .psc source file")
    parser.add_argument("--outdir", required=True, help="Output directory for the .pex")
    parser.add_argument("--flags", default="TESV_Papyrus_Flags.flg")
    parser.add_argument("--include", action="append", default=[], dest="includedirs")
    parser.add_argument("--no-optimize", action="store_false", dest="optimize", default=True)
    parser.add_argument("--no-anonymize", action="store_false", dest="anonymize", default=True)
    args = parser.parse_args()

    basename = os.path.splitext(os.path.basename(args.source))[0]
    objectfile = os.path.join(args.outdir, basename + ".pex")

    compile_script(args.compiler, args.source, args.outdir, args.flags,
                    args.includedirs, args.optimize)

    if args.anonymize:
        anonymize_pex(objectfile)


if __name__ == "__main__":
    main()
