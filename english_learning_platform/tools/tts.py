import ctypes, wave, espeakng_loader
lib=ctypes.CDLL(espeakng_loader.get_library_path())
CB=ctypes.CFUNCTYPE(ctypes.c_int,ctypes.POINTER(ctypes.c_short),ctypes.c_int,ctypes.c_void_p)
buf=[]
def _cb(wav,n,ev):
    if wav and n>0: buf.append(ctypes.string_at(wav,n*2))
    return 0
cb=CB(_cb)
rate=lib.espeak_Initialize(2,0,espeakng_loader.get_data_path().encode(),0)
lib.espeak_SetSynthCallback(cb)
def synth(text,path,voice=b"en-gb",speed=140,pitch=50):
    buf.clear()
    lib.espeak_SetVoiceByName(voice)
    lib.espeak_SetParameter(1,speed,0); lib.espeak_SetParameter(3,pitch,0)
    b=text.encode()
    lib.espeak_Synth(b,len(b)+1,0,0,0,1,None,None); lib.espeak_Synchronize()
    data=b"".join(buf)
    with wave.open(path,'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(data)
    return len(data)/2/rate
if __name__=="__main__":
    print(rate, synth("Good morning. How are you today? I would like to begin by thanking you.","audio/t.wav"))
