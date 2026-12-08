import json,glob,os,sys,subprocess,struct,wave,tempfile
from tts import synth,rate
O="/mnt/user-data/outputs/english_learning_platform"
A="/tmp/claude-0/work/audio_out"
SPEED={"A1":120,"A2":130,"B1":140,"B2":150,"C1":155}
def sil(path,sec):
    with wave.open(path,'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(b"\0\0"*int(rate*sec))
def concat(parts,out):
    lst=out+".txt"
    open(lst,"w").write("".join(f"file '{p}'\n" for p in parts))
    subprocess.run(["ffmpeg","-loglevel","error","-y","-f","concat","-safe","0","-i",lst,"-ac","1","-ar","22050","-b:a","32k",out],check=True)
    os.remove(lst)
files=sorted(glob.glob(f"{O}/curriculum/*/lessons/*.json"))
part=int(sys.argv[1]); n=int(sys.argv[2])
tmp=tempfile.mkdtemp(); s1=tmp+"/s1.wav"; sil(s1,0.5)
voices=[b"en-gb",b"en-gb+f3"]
for f in files[part::n]:
    d=json.load(open(f,encoding="utf-8")); ID=d["lesson_id"]; lv=d["level"]; u=d["unit_id"]
    od=f"{A}/{lv}/{u}"; os.makedirs(od,exist_ok=True)
    sp=SPEED[lv]
    # dialogue
    names=[x["name"] for x in d["dialogue"]["speakers"]]
    parts=[]
    for i,l in enumerate(d["dialogue"]["lines"]):
        p=f"{tmp}/{ID}_{i}.wav"; v=voices[names.index(l["speaker"])%2] if l["speaker"] in names else voices[i%2]
        synth(l["en"],p,v,sp); parts+= [p,s1]
    concat(parts,f"{od}/{ID}_dialogue.mp3")
    # reading
    p=f"{tmp}/{ID}_r.wav"; synth(d["reading"]["text_en"],p,voices[0],sp-5)
    concat([p],f"{od}/{ID}_reading.mp3")
    for x in glob.glob(tmp+"/"+ID+"*"): os.remove(x)
