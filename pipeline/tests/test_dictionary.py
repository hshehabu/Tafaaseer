import json
import unittest
import zlib

from tafaseer_pipeline import dictionary


def payloads():
    return [json.dumps({"v": 1, "p": [{"k": "p", "s": [[0, f"قال أبو جعفر: يعني بذلك {i} " * 3]]}]},
                       ensure_ascii=False, separators=(",", ":")).encode() for i in range(200)]


class DictionaryTest(unittest.TestCase):
    def test_round_trip_is_exact_and_smaller(self):
        items = payloads()
        zdict = dictionary.train(items)
        self.assertEqual(len(zdict), dictionary.SIZE)
        for p in items:
            self.assertEqual(dictionary.decompress(dictionary.compress(p, zdict), zdict), p)
        with_dict = sum(len(dictionary.compress(p, zdict)) for p in items)
        without = sum(len(zlib.compress(p, 9)) for p in items)
        self.assertLess(with_dict, without * 0.8)

    def test_training_is_deterministic(self):
        self.assertEqual(dictionary.train(payloads()), dictionary.train(payloads()))

    def test_no_payloads_means_no_dictionary_and_plain_zlib(self):
        self.assertEqual(dictionary.train([]), b"")
        body = dictionary.compress(b'{"v":1,"p":[]}', b"")
        self.assertEqual(zlib.decompress(body), b'{"v":1,"p":[]}')


if __name__ == "__main__":
    unittest.main()
