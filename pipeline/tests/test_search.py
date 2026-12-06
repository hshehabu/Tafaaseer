import unittest

from tafaseer_pipeline.search import fold, search_text


class SearchTextTest(unittest.TestCase):
    def test_fold_drops_marks_and_unifies_letters(self):
        self.assertEqual(fold("ٱلصِّرَٰطَ  ٱلۡمُسۡتَقِيمَ"), "الصرط المستقيم")
        self.assertEqual(fold("وأقيموا الصلاة بشيء"), "واقيموا الصلاه بشي")

    def test_both_spellings_are_kept(self):
        self.assertEqual(search_text("اهدنا الصراط", "اهدنا الصرط"), "اهدنا الصراط|اهدنا الصرط")


if __name__ == "__main__":
    unittest.main()
