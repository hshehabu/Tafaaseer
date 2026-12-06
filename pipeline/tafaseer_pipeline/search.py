"""Text the app searches ayahs by.

Readers type modern spelling ("الصراط", "الصلاة"), which the Uthmani text does
not contain ("ٱلصِّرَٰطَ", "ٱلصَّلَوٰةَ"), or paste from a mushaf. Each ayah therefore
gets both, folded: `<modern spelling>|<Uthmani letters>`. Both sides have one
word per mushaf word, so the app can mark the matched words; words the mushaf
joins ("يا/أيها") keep a slash.

`fold` must give the same result as `foldAyahText` in app/lib/core/arabic/arabic_text.dart.
"""

import re
import sqlite3
from pathlib import Path

_MARKS = re.compile("[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]")
_LETTERS = str.maketrans({
    "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا",
    "ة": "ه", "ى": "ي", "ؤ": "و", "ئ": "ي", "ء": None,
})


def fold(text: str) -> str:
    return " ".join(_MARKS.sub("", text).translate(_LETTERS).split())


def load(center_db: Path) -> dict[tuple[int, int], str]:
    """Modern-spelling text per (surah, ayah), from the Tafsir Center database."""
    con = sqlite3.connect(f"file:{center_db.as_posix()}?mode=ro", uri=True)
    rows = con.execute("SELECT surahNo, ayahNo, text_original FROM ayah_fts").fetchall()
    con.close()
    return {(int(s), int(a)): text for s, a, text in rows}


def search_text(modern: str, uthmani_simple: str) -> str:
    return f"{fold(modern)}|{fold(uthmani_simple)}"
