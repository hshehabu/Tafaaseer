"""Per-tafsir zlib dictionaries for tafsir_entries.body.

Each entry is compressed on its own, so short entries gain little from zlib:
the words and JSON a tafsir repeats on every page have to be spelled out in
each body. A preset dictionary (up to zlib's 32 KB window) holds those once
per tafsir, and the bodies refer back to it. It is lossless and decodes with
any zlib: in Dart, `ZLibDecoder(dictionary: dict)`.

The dictionary is many short slices of random entries. On the current data
that beats one long run of text or a list of frequent phrases, and makes the
bodies about 23% smaller (45% for the short tafsirs).
"""

import random
import zlib

SIZE = 32 * 1024  # zlib's window: bytes further back can't be referenced
_SLICE = 256
_SEED = 2  # fixed, so the same input always builds the same database


def train(payloads: list[bytes]) -> bytes:
    """A dictionary for the payloads of one tafsir (empty if there are none)."""
    pool = [p for p in payloads if p]
    if not pool:
        return b""
    rnd = random.Random(_SEED)
    out = bytearray()
    while len(out) < SIZE:
        p = rnd.choice(pool)
        start = rnd.randrange(max(1, len(p) - _SLICE))
        out += p[start:start + _SLICE]
    return bytes(out[:SIZE])


def compress(payload: bytes, dictionary: bytes) -> bytes:
    c = zlib.compressobj(9, zlib.DEFLATED, 15, 9, zlib.Z_DEFAULT_STRATEGY, dictionary) if dictionary \
        else zlib.compressobj(9)
    return c.compress(payload) + c.flush()


def decompress(body: bytes, dictionary: bytes) -> bytes:
    d = zlib.decompressobj(zdict=dictionary) if dictionary else zlib.decompressobj()
    return d.decompress(body) + d.flush()
