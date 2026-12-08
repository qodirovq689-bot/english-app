import json,glob,os,random,datetime
O="/mnt/user-data/outputs/english_learning_platform"
LV=["A1","A2","B1","B2","C1"]
def w(p,o):
    os.makedirs(os.path.dirname(p),exist_ok=True); json.dump(o,open(p,"w",encoding="utf-8"),ensure_ascii=False,indent=2)
pool={}
for lv in LV:
    for f in sorted(glob.glob(f"{O}/curriculum/{lv}/lessons/*.json")):
        d=json.load(open(f,encoding="utf-8")); ex=d["exercises"]; ID=d["lesson_id"]; u=d["unit_id"]
        L=pool.setdefault(lv,{}).setdefault(u,[])
        for m in ex["multiple_choice"]:
            L.append({"type":"multiple_choice","lesson_id":ID,"id":m["id"],"q":m["q"],"options":m["options"],"correct_index":m["correct_index"],"points":1})
        for m in ex["fill_in_blank"]:
            L.append({"type":"fill_in_blank","lesson_id":ID,"id":m["id"],"q":m["sentence"],"answer":m["answer"],"points":1})
        for m in ex["sentence_building"]:
            L.append({"type":"sentence_building","lesson_id":ID,"id":m["id"],"words":m["words"],"answer":m["answer"],"points":2})
def pick(items,n,rng):
    items=list(items); rng.shuffle(items); out=[]; seen=set()
    for it in items:
        if it["id"] in seen: continue
        seen.add(it["id"]); out.append(it)
        if len(out)==n: break
    return out
now=datetime.datetime.utcnow().isoformat()+"Z"
count=0; index={"unit_quizzes":[],"level_tests":[],"placement":None}
for lv in LV:
    rng=random.Random(lv)
    for u,items in pool[lv].items():
        q=pick(items,20,random.Random(u))
        # balance: sort mc, fb, sb
        q.sort(key=lambda x:["multiple_choice","fill_in_blank","sentence_building"].index(x["type"]))
        p=f"assessments/{lv}/{u}_quiz.json"
        w(f"{O}/{p}",{"assessment_id":f"{u}_QUIZ","level":lv,"unit_id":u,"type":"unit_quiz","duration_minutes":20,
          "pass_percent":80,"max_points":sum(x["points"] for x in q),"items":q,"scoring":"multiple_choice and fill_in_blank 1 point, sentence_building 2 points","generated_utc":now})
        index["unit_quizzes"].append(p); count+=1
    allitems=[x for u in pool[lv] for x in pool[lv][u]]
    units=sorted(pool[lv]); per=max(2,60//len(units)+1)
    t=[]
    for u in units: t+=pick(pool[lv][u],per,random.Random(u+"F"))
    t=t[:60]
    p=f"assessments/{lv}/{lv}_final_test.json"
    w(f"{O}/{p}",{"assessment_id":f"{lv}_FINAL","level":lv,"type":"level_final_test","duration_minutes":60,"pass_percent":75,
       "max_points":sum(x["points"] for x in t),"items":t,"speaking_task":"Speak for 1 minute on a topic of this level with the AI tutor.","writing_task":"Write 80-150 words on a topic of this level.","generated_utc":now})
    index["level_tests"].append(p); count+=1
pl=[]
for lv in LV:
    allitems=[x for u in pool[lv] for x in pool[lv][u] if x["type"]!="sentence_building"]
    for it in pick(allitems,8,random.Random("PL"+lv)): pl.append(dict(it,level_tag=lv))
w(f"{O}/assessments/placement_test.json",{"assessment_id":"PLACEMENT","type":"placement_test","duration_minutes":30,"items":pl,
  "placement_rule":"Start at the highest level whose 8 items are answered >=75% correct; the next level up is the starting level.","generated_utc":now})
index["placement"]="assessments/placement_test.json"; count+=1
w(f"{O}/assessments/assessment_index.json",index)
w(f"{O}/assessments/scoring_rubric.json",{"mastery_threshold_percent":80,"level_pass_percent":75,"speaking_rubric":{"communication":"0-3","accuracy":"0-3","pronunciation":"0-2","fluency":"0-2"},
 "writing_rubric":{"task_achievement":"0-3","grammar_and_vocabulary":"0-3","organisation":"0-2","spelling_and_punctuation":"0-2"},
 "note":"Internal learning achievement only; not an official CEFR certificate."})
print(count)
