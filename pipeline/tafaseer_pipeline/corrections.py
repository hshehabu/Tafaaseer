"""Ayahs whose commentary the sources file under the wrong ayah, cut in half or lost.

The Tafsir Center editions are one running text cut into a row per ayah. Here and there a cut
slipped: a row starts with the end of the previous ayah's commentary, holds the next ayah's, or
breaks off in the middle of a narration. Four long al-Baghawi rows also stop at 32,767 characters,
and a few passages are missing. Each case below was found by following the Quran phrases the
author quotes through the surah and by comparing with QUL's edition, then checked by reading.

REBUILT lists the entries to put together again, as "ayahs=rows":
- "2:8-9"          one entry for ayahs 8-9, from rows 8 and 9;
- "29:16=15"       ayah 16 is explained by the text filed under 15;
- "29:17=16+17"    ayah 17 by the rows of 16 and 17;
- "50:12-14=14"    one entry for 12-14 from row 14; rows 12 and 13 hold only their ayah.
No wording changes; a row repeated inside another row of the same entry is shown once.

NOT_EXPLAINED lists ayahs the author passes over: their rows hold only the ayah, and neither the
rows around them nor QUL's edition explain it. They say so, the way the Tafsir Center's own rows
do for Ibn Kathir and al-Sa'di, instead of showing the commentary of the ayah before.

FROM_QUL fills what the Tafsir Center edition lost with the same passage of QUL's edition.
The passages are matched on letters only, so diacritics do not matter.
The source revisions are pinned in config.py: check this file again when they change.
"""

from dataclasses import dataclass


@dataclass(frozen=True)
class Passage:
    """Text of QUL's entry for an ayah, from the words `start` up to the words `end`."""
    ayah: str
    start: str = ""        # "" starts at the beginning
    end: str = ""          # "" runs to the end
    continues: bool = False  # goes on where the row breaks off, at `start`, instead of replacing it


REBUILT: dict[str, str] = {
    "saadi": """
        2:72-73 2:191-192 2:285-286 3:21-22 6:81-82 9:69-70 10:5-6 13:25-26
        15:39-40=39 15:41=40 15:42=41+42
        16:112-113 17:90-91 18:19-20 20:37-38 21:109-110 23:43-44 23:45-46 24:36-37 24:58-59 26:103-104
        26:105-106 26:194-195 44:43-44 45:7-9 54:1-2 54:25-26 55:72-73 56:29-30 59:4-5 64:14-15
        68:13-15 68:17-18 68:39-41 68:42-43 74:35-36 79:32-33 83:26-28 86:2-3 91:7-8
    """,
    "baghawi": """
        2:8-9 2:97-98 2:282-283 3:9-10 11:4-5 12:27-28 15:32-33 18:2-3 19:71-72 22:1-2 22:52-53
        23:102-103 25:41-42 26:117-118=118 26:185-188 26:214-215 27:1=1+2 27:2-3=3 27:24-25
        29:16=15 29:17=16+17 29:36-37 29:51=51+52 29:52-53=53 30:2-3 31:29-30 34:43-44
        37:121-122 37:124-125 44:10-12 53:8-9 66:9-10
        44:1-3 50:12-14=14 50:43-44=44 64:1-2 67:12-13=13 76:25-26=26 81:6-7 107:4-5
    """,
    "ibn-kathir": "17:90-91 21:34-35 37:155-156=156 70:10-14 74:32-33=33 74:46-47=47 84:7-8=8 96:13-14=14 101:2-3=3",
    "qurtubi": "59:18-20 61:7-8",
    "tabari": """
        24:33=33+34 25:7-8=7 25:9=8 25:10=9+10 26:6-7=6 26:8=7+8 22:19-21 22:42-44 87:18-19
        48:1-2 20:42-43 23:15-16
        2:11-12 2:285-286 3:124-125 3:169-170 4:98-99 6:76-77 6:134-135 7:105-106 7:112-113 7:130-131 8:15-16
        8:33-34 8:71-72 9:120-121 10:80-81 11:71-73 11:121-122 12:26-27 14:50-51 15:6-7 15:12-13 15:14-15
        15:90-91 15:92-93 16:99-100 16:109-110 17:90-91 18:30-31 18:35-36 18:99-100 19:24-25 19:77-78 19:85-86
        20:1-2 20:9-10 20:13-14 20:62-63 20:68-69 21:14-15 21:62-63 21:64-65 22:49-50 23:5-6 23:55-56 24:50-51
        26:16-17=17 26:18-19 26:34-36 26:55-56 26:66-67 26:73-74 26:75-76 26:78-79 26:117-118 26:199-200
        26:205-207=206+207 26:214-215 27:30-31 27:81-82 28:23-24 29:10-11 29:23-24 29:29-30 29:53-54 29:58-59 30:2-5
        30:17-18 31:14-15 32:7-8 32:19-20 33:26-27 35:32-33 36:59-60 37:22-23 37:25-26=26 37:51-52 37:62-64=63+64
        37:143-144 37:151-152 37:162-163 37:164-166 37:168-169 38:13-14 38:59-60 38:73-74 38:75-76 39:36-37
        39:43-44 40:9-10 40:64-65 40:80-81 42:24-25 42:49-50 43:34-35 50:13-14 51:33-34 51:56-57 52:35-36
        53:1-2 53:37-39 55:13-14 55:35-36 56:35-37 56:65-66 56:90-91 63:10-11 67:8-9 68:26-27 68:48-49
        68:51-52 69:35-36 70:24-25 72:25-27 75:3-4 75:34-35 78:34-36 79:17-18 80:1-2 80:11-12 80:15-16
        80:31-32 81:8-9 81:17-18 82:7-8 83:10-11 83:20-21 84:3-5 84:11-12 85:1-2 89:20-21 90:12-14 94:5-6
        100:1-2
        2:19-20 4:168-169=169 7:114-115 15:37-38 18:92-93 20:29-30 20:92-93 23:45-46 26:1-2 26:10-11 26:27-29
        26:39-40 26:70-71 26:108-109 37:103-104=104 50:43-44 70:11-14 89:6-7 89:25-26 90:8-9 96:3-4 96:6-7
        99:4-5 102:6-7
    """,
}

NOT_EXPLAINED: dict[str, tuple[str, str]] = {
    "baghawi": ("لم يفسر البغوي هذه الآية.", """
        3:5 3:51 5:10 5:76 5:86 5:98 6:79 7:19 7:23 7:24 7:153 7:178 7:197 8:3 9:22 9:89 15:31 15:61 31:5 39:72 64:18
    """),
}

FROM_QUL: dict[str, dict[str, Passage]] = {
    "baghawi": {
        "2:251": Passage("2:251", "فهزموهم بإذن الله"),
        "4:43": Passage("4:43", "أخبرنا عمر بن عبد العزيز أنا أبو القاسم بن جعفر الهاشمي", continues=True),
        "17:4": Passage("17:4", "وقال قتادة بعث الله عليهم جالوت في الأولى", continues=True),
        "18:10": Passage("18:10", "ثم إن أريوس وأصحابه بعثوا بريدا", continues=True),
        "29:15": Passage("29:15", "فأنجيناه وأصحاب السفينة", "قوله عز وجل وإبراهيم أي"),
        "33:9": Passage("33:9", "فقال أبو سفيان يا معشر قريش إنكم والله ما أصبحتم", continues=True),
    },
    "tabari": {"24:34": Passage("24:34")},
}
