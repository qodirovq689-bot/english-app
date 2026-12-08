import json,glob,re,collections,os,sys
O="/mnt/user-data/outputs/english_learning_platform"
VR={"A1":(8,12),"A2":(10,14),"B1":(12,16),"B2":(14,18),"C1":(12,18)}
exp={"A1":160,"A2":160,"B1":192,"B2":192,"C1":160}
issues=collections.defaultdict(list)
def norm(s): return re.sub(r"[.?,!]","",s).lower().split()
ids=set(); allv=collections.Counter(); gids=collections.Counter()
cyr=re.compile('[Ѐ-ӿşŞ­​]')
for lv in exp:
    fs=sorted(glob.glob(f"{O}/curriculum/{lv}/lessons/*.json"))
    if len(fs)!=exp[lv]: issues["count"].append(f"{lv} {len(fs)}")
    prev=None
    for f in fs:
        raw=open(f,encoding="utf-8").read()
        try: d=json.loads(raw)
        except Exception as e: issues["parse"].append(f); continue
        ID=d["lesson_id"]
        if ID!=os.path.basename(f)[:-5]: issues["id_mismatch"].append(ID)
        if cyr.search(raw): issues["cyrillic_or_odd"].append(ID)
        if "''" in raw: issues["double_apostrophe"].append(ID)
        for k in ["title_en","title_uz","topic","vocabulary","dialogue","grammar","listening","speaking","reading","writing","exercises","ai_roleplays","lesson_summary","homework","review_schedule","assessment","qa","prerequisites","learning_objectives","communication_outcome"]:
            if k not in d or d[k] in ("",None,[],{}): issues["missing_"+k].append(ID)
        v=d["vocabulary"]; lo,hi=VR[lv]
        if not lo<=len(v)<=hi: issues["vocab_count"].append(f"{ID}:{len(v)}")
        seen=set()
        for x in v:
            if x["en"].lower() in seen: issues["dup_vocab_in_lesson"].append(ID)
            seen.add(x["en"].lower())
            for k in ["en","ipa","pronunciation_uz","uz","pos","example_en","example_uz"]:
                kk=k if k in x else {"example_en":"ex_en","example_uz":"ex_uz"}.get(k,k)
                if not x.get(kk): issues["vocab_empty_field"].append(f"{ID}:{x.get('en')}:{k}")
            if not x.get("collocation") and not x.get("collocations"): issues["vocab_no_colloc"].append(ID)
            if x.get("pronunciation_uz") and re.search(r"[A-Z]{3}|\(|\)",x["pronunciation_uz"]): issues["pron_odd"].append(f"{ID}:{x['en']}")
            if x.get("pronunciation_uz")==x.get("en") and lv!="A1": issues["pron_equals_en"].append(f"{ID}:{x['en']}")
            allv[(lv,x["en"].lower())]+=1
        ex=d["exercises"]
        if len(ex["multiple_choice"])<4: issues["mc_lt4"].append(ID)
        if len(ex["fill_in_blank"])<3: issues["fb_lt3"].append(ID)
        if len(ex["sentence_building"])<2: issues["sb_lt2"].append(ID)
        if len(ex["translation"])<2: issues["tr_lt2"].append(ID)
        for m in ex["multiple_choice"]:
            if len(set(m["options"]))!=4 or not 0<=m["correct_index"]<4: issues["mc_bad"].append(m["id"])
            if "___" not in m["q"] and m["q"].strip().endswith("?")==False and len(m["q"])<6: issues["mc_q_short"].append(m["id"])
        for m in ex["fill_in_blank"]:
            if "____" not in m["sentence"]: issues["fb_no_blank"].append(m["id"])
            if not m["answer"].strip(): issues["fb_no_answer"].append(m["id"])
        for m in ex["sentence_building"]:
            if sorted(norm(" ".join(m["words"])))!=sorted(norm(m["answer"])): issues["sb_mismatch"].append(m["id"])
        ids_ex=[m["id"] for k in ("multiple_choice","fill_in_blank","sentence_building","translation") for m in ex[k]]
        if len(set(ids_ex))!=len(ids_ex): issues["dup_ex_ids"].append(ID)
        dl=d["dialogue"]["lines"]
        if len(dl)<6: issues["dialogue_lt6"].append(ID)
        sp={s["name"] for s in d["dialogue"]["speakers"]}
        for l in dl:
            if l["speaker"] not in sp: issues["dialogue_speaker"].append(ID)
            if not l["en"] or not l["uz"]: issues["dialogue_empty"].append(ID)
        if len(d["listening"]["questions"])<2: issues["listening_lt2"].append(ID)
        if len(d["ai_roleplays"])<2: issues["roleplay_lt2"].append(ID)
        rd=d["reading"]
        if len(rd["text_en"].split())<40: issues["reading_short"].append(f"{ID}:{len(rd['text_en'].split())}")
        if not rd.get("text_uz"): issues["reading_no_uz"].append(ID)
        g=d["grammar"][0]
        if not g.get("forms") or not g.get("examples") or not g.get("common_mistakes_uz_learners"): issues["grammar_incomplete"].append(ID)
        gid=g.get("grammar_id"); gids[gid]+=1
        if d["listening"].get("audio_status")!="generated": issues["audio_status_not_generated"].append(ID)
        ids.add(ID)
        # prev link
        if d.get("prerequisites") and prev and isinstance(d["prerequisites"],list) and prev not in str(d["prerequisites"]) and not ID.endswith("U01_L01"): issues["prev_link"].append(ID)
        prev=ID
for g,c in gids.items():
    if c>1: issues["dup_grammar_id"].append(g)
for (lv,w),c in allv.items():
    if c>=6: issues["vocab_repeated>=6"].append(f"{lv}:{w}:{c}")
print("lessons",len(ids))
for k,v in sorted(issues.items()): print(k,len(v),v[:4])
json.dump(issues,open("audit.json","w"))
