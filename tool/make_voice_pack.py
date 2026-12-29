#!/usr/bin/env python3
"""Makes a voice file that Mana Tailor can add for one language.

    python3 tool/make_voice_pack.py te model.int8.onnx tokens.txt \\
        "AI4Bharat IndicConformer, MIT" mana-tailor-voice-te.zip

The model must be a NeMo CTC model for sherpa-onnx (offline, 16 kHz).
"""
import hashlib
import json
import sys
import zipfile

LANGUAGES = ("te", "hi", "ta", "en")


def sha256(path):
    total = hashlib.sha256()
    with open(path, "rb") as f:
        while part := f.read(1 << 20):
            total.update(part)
    return total.hexdigest()


def main():
    if len(sys.argv) != 6 or sys.argv[1] not in LANGUAGES:
        sys.exit(__doc__)
    lang, model, tokens, name, out = sys.argv[1:]
    about = {
        "app": "mana-tailor-voice",
        "format": 1,
        "lang": lang,
        "name": name,
        "files": {"model.onnx": sha256(model), "tokens.txt": sha256(tokens)},
    }
    # Stored as it is: a model hardly shrinks, and this adds much faster.
    with zipfile.ZipFile(out, "w", zipfile.ZIP_STORED) as z:
        z.writestr("pack.json", json.dumps(about, ensure_ascii=False))
        z.write(model, "model.onnx")
        z.write(tokens, "tokens.txt")
    print(out)


if __name__ == "__main__":
    main()
