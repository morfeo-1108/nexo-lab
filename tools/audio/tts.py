import onnxruntime as ort, numpy as np, re, espeakng_loader
from phonemizer.backend.espeak.wrapper import EspeakWrapper
from phonemizer.backend import EspeakBackend
EspeakWrapper.set_library(espeakng_loader.get_library_path()); 
try: EspeakWrapper.set_data_path(espeakng_loader.get_data_path())
except AttributeError: EspeakWrapper.data_path = espeakng_loader.get_data_path()
K = "kokoro-multi-lang-v1_0"; E2M = {"a^ɪ": "I", "a^ʊ": "W", "d^z": "ʣ", "d^ʒ": "ʤ", "e^ɪ": "A", "o^ʊ": "O", "s^s": "S", "t^s": "ʦ", "t^ʃ": "ʧ", "ɔ^ɪ": "Y"}
class Audio: pass
class kokoro:
    def __init__(s, lang="es-419"):
        s.m = ort.InferenceSession(K + "/model.onnx", providers=["CPUExecutionProvider"]); s.v = np.fromfile(K + "/voices.bin", np.float32).reshape(-1, 510, 1, 256); s.t = {}
        for l in open(K + "/tokens.txt", encoding="utf8"): a = l.rstrip("\n").rsplit(" ", 1); s.t[a[0] if a[0] else " "] = int(a[1])
        s.b = EspeakBackend(lang, preserve_punctuation=True, with_stress=True, tie="^"); s.inp = [i.name for i in s.m.get_inputs()]
    def ph(s, tx):
        p = s.b.phonemize([tx.replace("...", "…").replace("¿", "").replace("¡", "")], strip=True)[0]
        for a, b in E2M.items(): p = p.replace(a, b)
        return p.replace("^", "").replace("-", "")
    def generate(s, tx, sid=28, speed=1.0, mix=None):
        p = s.ph(tx); ids = [s.t[c] for c in p if c in s.t]; bad = {c for c in p if c not in s.t}
        if bad: print("sin símbolo", bad, p)
        st = s.v[sid][len(ids)]; 
        if mix: st = st * (1 - mix[1]) + s.v[mix[0]][len(ids)] * mix[1]
        o = s.m.run(None, dict(zip(s.inp, [np.array([[0] + ids + [0]], np.int64), st.astype(np.float32), np.array([speed], np.float32)])))[0]; a = Audio(); a.samples = o.ravel(); a.sample_rate = 24000; a.p = p; return a
