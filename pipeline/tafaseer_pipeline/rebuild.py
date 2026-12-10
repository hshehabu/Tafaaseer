"""Apply corrections.py: put each ayah back with the commentary that explains it."""

import re

from . import center
from .arabic import DIACRITICS_RE
from .corrections import Passage
from .loaders import AyahIndex, RawEntry

_NOTE_RE = re.compile(r"\[\[.*?\]\]", re.S)
_TAG_RE = re.compile(r"<[^>]+>")
_LETTER_RE = re.compile(r"[ء-ي]")
_FOLD = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ى": "ي"})


def rebuild(entries: list[RawEntry], spec: str, index: AyahIndex) -> list[RawEntry]:
    """Regroup entries as listed in `spec` ("2:8-9 29:16=15 29:17=16+17", see corrections.py)."""
    owner = {a: e for e in entries for a in e.ayah_ids}
    groups: list[tuple[str, list[int], list[RawEntry]]] = []
    for item in spec.split():
        target, _, rows = item.partition("=")
        surah, _, span = target.partition(":")
        first, _, last = span.partition("-")
        ayahs = [index.by_key[f"{surah}:{n}"] for n in range(int(first), int(last or first) + 1)]
        row_ids = [index.by_key[f"{surah}:{n}"] for n in rows.split("+")] if rows else ayahs
        sources = list({id(owner[r]): owner[r] for r in row_ids}.values())
        if not rows:  # an entry that already covers more than the range brings all its ayahs
            ayahs = sorted({a for e in sources for a in e.ayah_ids} | set(ayahs))
        groups.append((item, ayahs, sources))

    taken: dict[int, str] = {}
    for item, _, sources in groups:
        for e in sources:
            if id(e) in taken:
                raise ValueError(f"corrections: {item} and {taken[id(e)]} use the same text")
            taken[id(e)] = item
    claimed = {a for _, ayahs, _ in groups for a in ayahs}
    result = []
    for e in entries:
        if id(e) in taken:
            continue
        left = [a for a in e.ayah_ids if a not in claimed]
        if left:
            result.append(RawEntry(e.text, left))
        elif "لم يفسر" not in e.text:  # only a "not explained" row may give way to a real one
            raise ValueError(f"corrections: the text of {index.key_of[e.ayah_ids[0]]} is left out")
    result += [RawEntry(join([e.text for e in sources]), ayahs) for _, ayahs, sources in groups]
    return sorted(result, key=lambda e: e.ayah_ids[0])


def mark_not_explained(entries: list[RawEntry], note: str, keys: str, index: AyahIndex) -> list[RawEntry]:
    """Take `keys` out of the entries they joined and give them `note`, one entry per run of ayahs."""
    ids = sorted(index.by_key[k] for k in keys.split())
    result = [RawEntry(e.text, [a for a in e.ayah_ids if a not in ids]) for e in entries]
    if any(not e.ayah_ids for e in result):
        raise ValueError("corrections: an ayah marked as not explained has a text of its own")
    for a in ids:
        if result[-1].text == note and result[-1].ayah_ids[-1] == a - 1:
            result[-1].ayah_ids.append(a)
        else:
            result.append(RawEntry(note, [a]))
    return sorted(result, key=lambda e: e.ayah_ids[0])


def join(texts: list[str]) -> str:
    """Several rows as one text. A row repeated inside another is left out, and a Quran quote
    cut in two by the row break is closed up again."""
    shingles = [_shingles(t) for t in texts]
    kept: list[int] = []
    for i, own in enumerate(shingles):
        others = [j for j in range(len(texts)) if j != i and (j > i or j in kept)]
        if not own or not any(len(own & shingles[j]) >= 0.85 * len(own) for j in others):
            kept.append(i)
    out = texts[kept[0]]
    for i in kept[1:]:
        out = _append(out, texts[i])
    return out


def _append(before: str, after: str) -> str:
    plain_before, plain_after = _NOTE_RE.sub("", before), _NOTE_RE.sub("", after)
    is_open = plain_before.rfind("{") > plain_before.rfind("}")
    brace = re.search(r"[{}]", plain_after)
    closes = brace is not None and brace.group() == "}"
    if is_open and closes:  # one quote, cut in the middle
        return center.quote_numbers(before.rstrip() + " " + after.lstrip())
    if is_open:
        before = before.rstrip() + "}"
    elif closes:
        after = center.quote_numbers("{" + after.lstrip())
    return before + ("<br>" if _TAG_RE.search(before + after) else "\n") + after


def fill_from_qul(entries: list[RawEntry], passages: dict[str, Passage], qul: list[RawEntry],
                  index: AyahIndex) -> list[RawEntry]:
    """Put the passages the Tafsir Center edition lost back in, from QUL's edition."""
    entries = list(entries)
    owner = {a: e for e in entries for a in e.ayah_ids}
    qul_owner = {a: e for e in qul for a in e.ayah_ids}
    for key, passage in passages.items():
        text = qul_owner[index.by_key[passage.ayah]].text
        begin = _find(text, passage.start, key) if passage.start else 0
        end = _find(text, passage.end, key) if passage.end else len(text)
        if not begin < end:
            raise ValueError(f"corrections: the passage for {key} is empty")
        text = text[begin:end].strip()
        ayah_id = index.by_key[key]
        entry = owner.get(ayah_id)
        if passage.continues:
            entry.text = entry.text[:_find(entry.text, passage.start, key, last=True)].rstrip() + "\n" + text
        elif entry is not None:
            entry.text = text
        else:
            entries.append(RawEntry(text, [ayah_id]))
    return sorted(entries, key=lambda e: e.ayah_ids[0])


def _letters(text: str) -> tuple[str, list[int]]:
    """The letters of `text` without diacritics, spaces and footnotes, with their positions."""
    text = _NOTE_RE.sub(lambda m: " " * len(m.group()), text)
    found = [(ch.translate(_FOLD), i) for i, ch in enumerate(text) if _LETTER_RE.match(ch) and not DIACRITICS_RE.match(ch)]
    return "".join(ch for ch, _ in found), [i for _, i in found]


def _find(text: str, words: str, key: str, last: bool = False) -> int:
    """Where `words` start in `text`, with the quote mark in front of them."""
    letters, positions = _letters(text)
    wanted = _letters(words)[0]
    at = letters.rfind(wanted) if last else letters.find(wanted)
    if at < 0:
        raise ValueError(f"corrections: {words!r} not found for {key}")
    start = positions[at]
    return start - 1 if start and text[start - 1] in "﴿{" else start


def _shingles(text: str) -> set[tuple[str, ...]]:
    plain = DIACRITICS_RE.sub("", _TAG_RE.sub(" ", _NOTE_RE.sub(" ", text))).translate(_FOLD)
    words = re.findall(r"[ء-ي]+", plain)
    return {tuple(words[i:i + 3]) for i in range(len(words) - 2)}


def same_passage(a: str, b: str) -> bool:
    """True when two texts are one passage, give or take a typing difference."""
    x, y = _shingles(a), _shingles(b)
    longest = max(len(x), len(y))
    return min(len(x), len(y)) >= 4 and longest - len(x & y) <= min(0.07 * longest, 8)
