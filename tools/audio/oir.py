import sherpa_onnx, soundfile as sf, json, sys, numpy as np, unicodedata, difflib
from scipy.signal import resample_poly
D="sherpa-onnx-whisper-small/small-"; r=sherpa_onnx.OfflineRecognizer.from_whisper(encoder=D+"encoder.int8.onnx",decoder=D+"decoder.int8.onnx",tokens=D+"tokens.txt",language="es",task="transcribe",num_threads=2); V=json.load(open("/home/claude/nexolab/data/voz.json"))
n=lambda s:"".join(c for c in unicodedata.normalize("NFD",s.lower()) if c.isalnum() or c==" ").split()
for k in (sys.argv[1:] or V):
    x,sr=sf.read("/home/claude/nexolab/audio/voz/%s.ogg"%k); x=resample_poly(x,160,441).astype(np.float32); s=r.create_stream(); s.accept_waveform(16000,np.r_[x,np.zeros(8000,np.float32)]); r.decode_stream(s); q=difflib.SequenceMatcher(None,n(V[k]["text"]),n(s.result.text)).ratio()
    print("%s %3d%% %s"%(k,q*100,"" if q>.85 else "| "+V[k]["text"]+"  →  "+s.result.text))
