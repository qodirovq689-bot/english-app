import json,glob,random,zlib,re
O="/mnt/user-data/outputs/english_learning_platform"
PR={"ad hominem":"ed xominem","apt":"ept","bag":"beg","bed":"bed","beg":"beg","benefit":"benefit","bet":"bet","bid":"bid","big":"big","bin":"bin","blond":"blond","boring":"boring","boy":"boy","bring":"bring","cherish":"cherish","children":"childrn","dangling":"dengling","dentist":"dentist","desk":"desk","dish":"dish","drink":"drink","drop":"drop","end":"end","ending":"ending","fat":"fet","film":"film","finish":"finish","fish":"fish","fit":"fit","flat":"flet","fluent":"fluent","fog":"fog","formal":"formal","frank":"frenk","fresh":"fresh","from":"from","fulfil":"fulfil","fulfilment":"fulfilment","gap":"gep","get on":"get on","gift":"gift","glad":"gled","got":"got","grey":"grey","habit":"xebit","hat":"xet","help":"xelp","her":"xyor","hint":"xint","hit":"xit","hot":"xot","if":"if","implement":"implement","import":"import","in":"in","infer":"infyor","informal":"informal","inherit":"inxerit","insist":"insist","insolvent":"insolvent","instrument":"instrument","intend":"intend","introvert":"introvyort","invent":"invent","invest":"invest","investment":"investment","job":"djob","king":"king","lamp":"lemp","laptop":"leptop","left":"left","leg":"leg","lend":"lend","lift":"lift","limit":"limit","link":"link","list":"list","log":"log","log in":"log in","logos":"logos","long":"long","longing":"longing","lost":"lost","loyal":"loyel","match":"mech","melt":"melt","merit":"merit","milk":"milk","mind":"maynd","mould":"mould","not":"not","on":"on","pen":"pen","pending":"pending","permit":"pyormit","pet":"pet","piano":"pianou","pin":"pin","pink":"pink","plan":"plen","plot":"plot","point":"poynt","polish":"polish","pot":"pot","print":"print","problem":"problem","prohibit":"prouxibit","prompt":"prompt","push":"push","put":"put","put on":"put on","rash":"resh","red":"red","rent":"rent","rest":"rest","rich":"rich","ring":"ring","risk":"risk","segment":"segment","send":"send","shelf":"shelf","shift":"shift","shop":"shop","sing":"sing","sink":"sink","sit":"sit","skim":"skim","skip":"skip","slang":"sleng","slim":"slim","slip":"slip","snap":"snep","song":"song","spend":"spend","spin":"spin","spring":"spring","start":"staart","stem from":"stem from","stop":"stop","strength":"strength","stretch":"stretch","strong":"strong","swim":"swim","tablet":"teblet","talent":"telent","ten":"ten","tend":"tend","test":"test","tip":"tip","top":"top","toy":"toy","transparent":"transparent","trend":"trend","trim":"trim","trip":"trip","twin":"twin","twist":"twist","uzbek":"uzbek","uzbekistan":"uzbekistaan","valid":"velid","valid point":"velid poynt","vitamin":"vitemin","vivid":"vivid","west":"vest","win":"vin","wish":"vish","yes":"yes","yet":"yet"}
# only apply where mapped value differs from en (real improvement); words identical stay identical (valid Uzbek-Latin reading)
man=json.load(open(O+"/audio/audio_manifest.json")); ref={}
for it in man["items"]: ref[(it["lesson_id"],it["kind"])]=it
log={"pron":0,"shuf":0,"titles":0}
titles={}
for f in sorted(glob.glob(f"{O}/curriculum/*/lessons/*.json")):
    d=json.load(open(f,encoding="utf-8")); ID=d["lesson_id"]; lv=d["level"]
    for x in d["vocabulary"]:
        k=x["en"].lower()
        if x["pronunciation_uz"].strip().lower()==k and k in PR and PR[k]!=k:
            x["pronunciation_uz"]=PR[k]; log["pron"]+=1
    if ID=="A2_U04_L03":
        seen=set()
        for x in d["vocabulary"]:
            if x["en"].lower() in seen:
                x.update({"en":"plenty","ipa":"/ˈplenti/","pronunciation_uz":"plenti","uz":"mo'l","part_of_speech":"noun","example_en":"We have plenty of time.","example_uz":"Bizda vaqt mo'l.","collocations":"plenty of time"})
            seen.add(x["en"].lower())
    if ID=="B1_U17_L04":
        for s in d["dialogue"]["speakers"]:
            if s["name"]=="Student": s["name"]="Jamal"
    key=(lv,d["title_en"])
    if key in titles:
        d["title_en"]+=" (Review)"; d["title_uz"]+=" (takrorlash)"; log["titles"]+=1
    else: titles[key]=ID
    # shuffle
    base=zlib.crc32(ID.encode())
    qs=[(m,"mc") for m in d["exercises"]["multiple_choice"]]+[(m,"ls") for m in d["listening"]["questions"]]
    for i,(m,_) in enumerate(qs):
        corr=m["options"][m["correct_index"]]; others=[o for j,o in enumerate(m["options"]) if j!=m["correct_index"]]
        rng=random.Random(ID+str(i)); rng.shuffle(others)
        tgt=(i+base)%4
        opts=others[:tgt]+[corr]+others[tgt:]
        m["options"]=opts; m["correct_index"]=tgt; log["shuf"]+=1
    # audio
    dl=ref[(ID,"dialogue")]; rd=ref[(ID,"reading")]
    d["listening"]["audio_status"]="generated"
    d["listening"]["audio_asset_ref"]={"archive":dl["archive"],"file":dl["file"]}
    d["listening"]["audio_generation_instructions"]="Synthetic eSpeak NG voices (en-gb male/female), alternating speakers; regenerate with neural voices if desired."
    d["reading"]["audio_asset_ref"]={"archive":rd["archive"],"file":rd["file"]}
    json.dump(d,open(f,"w",encoding="utf-8"),ensure_ascii=False,indent=2)
print(log)
