#!/usr/bin/env python3
"""Makes test/fixtures/voice_te.zip: a toy model of a few hundred bytes with
the shape of a real NeMo CTC model. It writes "ఒకటి" for every stretch of
sound and nothing for silence. Only tests use it. Needs `pip install onnx`.
"""
import os
import subprocess
import sys
import tempfile

import onnx
from onnx import TensorProto as T
from onnx import helper as h

here = os.path.dirname(os.path.abspath(__file__))
node = h.make_node
graph = h.make_graph(
    [
        node("ReduceMean", ["audio_signal", "axes"], ["mean"], keepdims=1),
        node("AveragePool", ["mean"], ["slow"], kernel_shape=[4], strides=[4],
             ceil_mode=1),
        node("Transpose", ["slow"], ["loud"], perm=[0, 2, 1]),
        # Token 0 wins above the line, the blank (token 1) below it.
        node("Sub", ["loud", "line"], ["word"]),
        node("Neg", ["word"], ["blank"]),
        node("Concat", ["word", "blank"], ["scores"], axis=2),
        node("LogSoftmax", ["scores"], ["logprobs"], axis=2),
    ],
    "toy",
    [
        h.make_tensor_value_info("audio_signal", T.FLOAT, ["B", 80, "T"]),
        h.make_tensor_value_info("length", T.INT64, ["B"]),
    ],
    [h.make_tensor_value_info("logprobs", T.FLOAT, ["B", "S", 2])],
    [
        h.make_tensor("axes", T.INT64, [1], [1]),
        h.make_tensor("line", T.FLOAT, [1], [float(os.environ.get("LINE", -9))]),
    ],
)
model = h.make_model(graph, opset_imports=[h.make_opsetid("", 18)])
model.ir_version = 8
for key, value in {
    "vocab_size": "1", "subsampling_factor": "4", "normalize_type": "",
    "model_type": "EncDecCTCModelBPE", "version": "1",
}.items():
    entry = model.metadata_props.add()
    entry.key, entry.value = key, value
onnx.checker.check_model(model)
with tempfile.TemporaryDirectory() as folder:
    onnx.save(model, f"{folder}/m.onnx")
    with open(f"{folder}/t.txt", "w", encoding="utf-8") as f:
        f.write("▁ఒకటి 0\n<blk> 1\n")
    subprocess.run(
        [sys.executable, f"{here}/make_voice_pack.py", "te",
         f"{folder}/m.onnx", f"{folder}/t.txt", "toy model for tests",
         f"{here}/../test/fixtures/voice_te.zip"], check=True)
