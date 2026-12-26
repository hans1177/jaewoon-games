#!/usr/bin/env python3
"""HOLD: isolated Godot imported-scene RSCC container size experiment.

Only emits a new candidate; never changes source GLBs, original .scn files,
import metadata, or an export workflow. Requires Linux libzstd. Compare
candidate load with the exact supported Godot before any packaging adoption.
"""
import argparse
import ctypes as C
import ctypes.util
import hashlib
from pathlib import Path
import struct


MAGIC = b"RSCC"
MODE_ZSTD = 2
MAX_DECODED = 256 * 1024 * 1024
CANDIDATE_BLOCK = 1024 * 1024
LEVEL = 5


class Zstd:
    def __init__(self):
        name = ctypes.util.find_library("zstd")
        if not name:
            raise RuntimeError("libzstd unavailable; leave original unchanged")
        lib = C.CDLL(name)
        lib.ZSTD_decompress.restype = C.c_size_t
        lib.ZSTD_decompress.argtypes = [C.c_void_p, C.c_size_t, C.c_void_p, C.c_size_t]
        lib.ZSTD_compress.restype = C.c_size_t
        lib.ZSTD_compress.argtypes = [C.c_void_p, C.c_size_t, C.c_void_p, C.c_size_t, C.c_int]
        lib.ZSTD_compressBound.restype = C.c_size_t
        lib.ZSTD_compressBound.argtypes = [C.c_size_t]
        lib.ZSTD_isError.restype = C.c_uint
        lib.ZSTD_isError.argtypes = [C.c_size_t]
        self.lib = lib

    def decompress(self, data, size):
        dst = C.create_string_buffer(size)
        n = self.lib.ZSTD_decompress(dst, size, data, len(data))
        if self.lib.ZSTD_isError(n) or n != size:
            raise ValueError("Zstd decoded block size mismatch")
        return dst.raw[:n]

    def compress(self, data):
        dst = C.create_string_buffer(self.lib.ZSTD_compressBound(len(data)))
        n = self.lib.ZSTD_compress(dst, len(dst), data, len(data), LEVEL)
        if self.lib.ZSTD_isError(n):
            raise ValueError("Zstd encoding failed")
        return dst.raw[:n]


def decode(container, zstd):
    if len(container) < 24 or container[-4:] != MAGIC:
        raise ValueError("not an intact RSCC container")
    magic, mode, block, total = struct.unpack_from("<4sIII", container)
    if (magic != MAGIC or mode != MODE_ZSTD or not 4096 <= block <= CANDIDATE_BLOCK
            or not 0 < total <= MAX_DECODED):
        raise ValueError("unexpected RSCC format; original retained")
    count = total // block + 1
    pos = 16 + count * 4
    if pos > len(container) - 4:
        raise ValueError("truncated block table")
    lengths = struct.unpack_from("<%dI" % count, container, 16)
    if any(length == 0 for length in lengths) or pos + sum(lengths) != len(container) - 4:
        raise ValueError("invalid compressed block lengths")
    decoded = bytearray()
    for length in lengths:
        size = min(block, total - len(decoded))
        decoded.extend(zstd.decompress(container[pos:pos + length], size))
        pos += length
    if len(decoded) != total:
        raise ValueError("decoded resource size mismatch")
    return decoded


def encode(decoded, zstd):
    chunks = [
        zstd.compress(bytes(decoded[i:i + CANDIDATE_BLOCK]))
        for i in range(0, len(decoded) + 1, CANDIDATE_BLOCK)
    ]
    lengths = [len(chunk) for chunk in chunks]
    return (
        struct.pack("<4sIII", MAGIC, MODE_ZSTD, CANDIDATE_BLOCK, len(decoded))
        + struct.pack("<%dI" % len(lengths), *lengths)
        + b"".join(chunks)
        + MAGIC
    )


def candidate(source, output):
    source = source.resolve(strict=True)
    output = output.resolve()
    if source == output or source.suffix != ".scn" or output.suffix != ".scn":
        raise ValueError("use a distinct new .scn candidate path")
    if source.parent.name != "imported" or source.parent.parent.name != ".godot":
        raise ValueError("source must be in Godot's transient .godot/imported directory")
    if output == source or ".godot" in output.parts:
        raise ValueError("candidate must be outside the active import directory")
    if output.exists():
        raise FileExistsError("candidate already exists; choose a new output")
    if source.stat().st_size > MAX_DECODED:
        raise ValueError("compressed source exceeds experiment size bound")
    zstd = Zstd()
    original = source.read_bytes()
    decoded = decode(original, zstd)
    repacked = encode(decoded, zstd)
    if decode(repacked, zstd) != decoded:
        raise RuntimeError("nonidentical decoded resource; original retained")
    if len(repacked) >= len(original):
        print("NO_GAIN", len(original), len(repacked))
        return
    if source.read_bytes() != original:
        raise RuntimeError("source changed concurrently; do not use candidate")
    with output.open("xb") as stream:
        stream.write(repacked)
    print("LOSSLESS_CANDIDATE", len(original), len(repacked),
          "DECODED_SHA256", hashlib.sha256(decoded).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    candidate(args.source, args.output)
