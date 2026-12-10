import unittest

from tafaseer_pipeline import center
from tafaseer_pipeline.corrections import Passage
from tafaseer_pipeline.loaders import AyahIndex, RawEntry
from tafaseer_pipeline.rebuild import fill_from_qul, join, mark_not_explained, rebuild, same_passage

INDEX = AyahIndex([6])


def entries(*texts):
    return [RawEntry(t, [i]) for i, t in enumerate(texts, start=1)]


def shape(result):
    return [(e.ayah_ids, e.text) for e in result]


class RebuildTests(unittest.TestCase):
    def test_joins_a_range(self):
        result = rebuild(entries("أ", "ب", "ج"), "1:1-2", INDEX)
        self.assertEqual(shape(result), [([1, 2], "أ\nب"), ([3], "ج")])

    def test_moves_text_to_the_ayah_it_explains(self):
        result = rebuild(entries("أ", "ب", "ج", "د"), "1:3=2 1:4=3+4", INDEX)
        self.assertEqual(shape(result), [([1], "أ"), ([3], "ب"), ([4], "ج\nد")])

    def test_an_ayah_moves_to_the_entry_that_explains_it(self):
        result = rebuild([RawEntry("أ", [1, 2]), RawEntry("ب", [3])], "1:2-3=3", INDEX)
        self.assertEqual(shape(result), [([1], "أ"), ([2, 3], "ب")])

    def test_only_a_not_explained_row_gives_way(self):
        result = rebuild(entries("لم يفسر ابن كثير هذه الآية", "ب"), "1:1-2=2", INDEX)
        self.assertEqual(shape(result), [([1, 2], "ب")])
        with self.assertRaises(ValueError):
            rebuild(entries("أ", "ب"), "1:1-2=2", INDEX)

    def test_not_explained(self):
        result = mark_not_explained([RawEntry("أ", [1, 2, 3]), RawEntry("ب", [4])], "لم يفسر", "1:2 1:3", INDEX)
        self.assertEqual(shape(result), [([1], "أ"), ([2, 3], "لم يفسر"), ([4], "ب")])

    def test_page_header_of_later_ayahs_is_dropped(self):
        text = "{الذين آمنوا (20)} {يبشرهم ربهم (21) خالدين فيها (22)} قوله تعالى: {الذين آمنوا}"
        self.assertEqual(center.prepare(text, 20), "قوله تعالى: {الذين آمنوا}")
        self.assertIn("يبشرهم", center.prepare(text, 21))

    def test_header_line_further_on_is_dropped(self):
        text = "{وبينهما حجاب} بين الجنة والنار.\n{وإذا صرفت (٤٧) ادخلوا (٤٩)}\n{وعلى الأعراف} رجال"
        self.assertEqual(center.drop_header_lines(text, 46), "{وبينهما حجاب} بين الجنة والنار.\n{وعلى الأعراف} رجال")
        self.assertEqual(center.drop_header_lines(text, 60), text)
        said = "ثم استثنى فقال:\n{إلا المصلين (٢٢)}\nنزلت"
        self.assertEqual(center.drop_header_lines(said, 22), said)

    def test_one_text_cannot_be_used_twice(self):
        with self.assertRaises(ValueError):
            rebuild(entries("أ", "ب", "ج"), "1:1-2 1:3=2", INDEX)

    def test_a_quote_cut_in_two_is_closed_up(self):
        self.assertEqual(join(["{إن الذين", "كفروا (10)} قوله"]), "{إن الذين كفروا (١٠)} قوله")
        self.assertEqual(join(["{وإن كان", "{فلما رأى} قطفير"]), "{وإن كان}\n{فلما رأى} قطفير")
        self.assertEqual(join(["{مفسدين}", "فكذبوه} أي"]), "{مفسدين}\n{فكذبوه} أي")

    def test_a_row_repeated_inside_another_is_shown_once(self):
        short, long = "فلما ذبحوها قلنا لهم اضربوا القتيل", "فلما ذبحوها قلنا لهم اضربوا القتيل ببعضها فأحياه الله"
        self.assertEqual(join([short, long]), long)
        self.assertEqual(join([long, short]), long)
        self.assertEqual(join([long, long]), long)

    def test_same_passage(self):
        text = " ".join("كلمة" + c for c in "ابتثجحخدذرزسشصضطظعغفقكلمنهوي" * 3)
        self.assertTrue(same_passage(text, text + " زيادة"))
        self.assertFalse(same_passage(text, "نص آخر ليس فيه شيء مما سبق"))


class FillTests(unittest.TestCase):
    QUL = [RawEntry("أول الكلام. ﴿فَأَنْجَيْنَاهُ﴾ من الغرق، قوله: ﴿وإبراهيم﴾", [1, 2, 3])]

    def test_a_lost_ayah_is_taken_from_qul(self):
        result = fill_from_qul([RawEntry("أ", [1])], {"1:2": Passage("1:2", "فأنجيناه", "قوله وإبراهيم")}, self.QUL, INDEX)
        self.assertEqual(shape(result), [([1], "أ"), ([2], "﴿فَأَنْجَيْنَاهُ﴾ من الغرق،")])

    def test_a_cut_row_goes_on_from_qul(self):
        result = fill_from_qul([RawEntry("بداية {فأنجيناه} من الغ", [1])], {"1:1": Passage("1:1", "فأنجيناه", continues=True)}, self.QUL, INDEX)
        self.assertEqual(result[0].text, "بداية\n﴿فَأَنْجَيْنَاهُ﴾ من الغرق، قوله: ﴿وإبراهيم﴾")

    def test_missing_words_fail_the_build(self):
        with self.assertRaises(ValueError):
            fill_from_qul([], {"1:1": Passage("1:1", "كلمات غير موجودة")}, self.QUL, INDEX)


if __name__ == "__main__":
    unittest.main()
