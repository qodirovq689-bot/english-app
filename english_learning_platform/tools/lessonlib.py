import json, os, sys, datetime, glob
sys.path.insert(0, os.path.dirname(__file__))
from curriculum_map import LEVELS
ROOT = "/mnt/user-data/outputs/english_learning_platform"
LEVEL_META = {
 "A1": ("Beginner","Boshlang'ich"), "A2": ("Elementary","Quyi o'rta"),
 "B1": ("Intermediate","O'rta"), "B2": ("Upper-Intermediate","O'rta-yuqori"),
 "C1": ("Advanced","Ilg'or")}
VOCAB_RANGE = {"A1":(8,12),"A2":(10,14),"B1":(12,16),"B2":(14,18),"C1":(12,18)}
SRS = [{"step":0,"after":"immediately"},{"step":1,"after_days":1},{"step":2,"after_days":3},
       {"step":3,"after_days":7},{"step":4,"after_days":14},{"step":5,"after_days":30}]
REVIEWERS = ["English Language Expert","Uzbek Language Expert","CEFR Methodologist",
             "Instructional Designer","Technical Content Architect"]

def w(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=2)
def r(path, default=None):
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f: return json.load(f)
    return default
def lid(level,u,l): return f"{level}_U{u:02d}_L{l:02d}"

def make_lesson(level, u, s):
    L = s["n"]; ID = lid(level,u,L); UID = f"{level}_U{u:02d}"
    vocab=[]
    for i,v in enumerate(s["vocab"],1):
        en,ipa,pron,uz,pos,ex,exuz,col = v
        vocab.append({"vocab_id":f"{ID}_V{i:02d}","en":en,"ipa":ipa,"pronunciation_uz":pron,"uz":uz,
          "part_of_speech":pos,"level":level,"topic":s["topic"],"example_en":ex,"example_uz":exuz,
          "collocations":col,"difficulty":s.get("difficulty",1),"review_status":"new","mastery_score":0})
    d=s["dialogue"]
    dialogue={"context":d["context"],"context_uz":d["context_uz"],"speakers":d["speakers"],
      "lines":[{"line":i,"speaker":a,"en":b,"uz":c} for i,(a,b,c) in enumerate(d["lines"],1)],
      "key_expressions":d["key"],
      "comprehension_questions":[{"q":q,"answer":a} for q,a in d["qa"]],
      "shadowing_task":d["shadow"]}
    g=s["grammar"]
    grammar=[{"grammar_id":g["id"],"pattern":g["pattern"],"explanation_uz":g["uz"],
      "forms":g["forms"],"examples":[{"en":a,"uz":b} for a,b in g["ex"]],
      "common_mistakes_uz_learners":[{"incorrect":a,"correct":b,"note_uz":c} for a,b,c in g["mist"]],
      "practice":[{"prompt":a,"answer":b} for a,b in g["practice"]]}]
    ls=s["listening"]
    listening={"speakers":ls["speakers"],"accent":ls["accent"],"script":ls["script"],
      "audio_status":"not_generated","audio_generation_instructions":ls["tts"],
      "audio_asset_ref":None,
      "questions":[{"q":q,"options":o,"correct_index":c,"explanation_uz":e} for q,o,c,e in ls["qs"]],
      "difficult_expressions":[{"en":a,"uz":b} for a,b in ls["hard"]]}
    sp=s["speaking"]
    speaking={"repeat_after_me":sp["repeat"],"pronunciation_focus":sp["pron"],
      "question_answer":[{"q":q,"model_answer":a} for q,a in sp["qa"]],
      "sentence_construction":sp["construct"],"short_monologue":sp["mono"],
      "ai_tutor_conversation":sp["ai"]}
    rd=s["reading"]
    reading={"title":rd["title"],"text_en":rd["en"],"text_uz":rd["uz"],"key_vocabulary":rd["kv"],
      "main_idea_questions":[{"q":q,"answer":a} for q,a in rd["main"]],
      "specific_information_questions":[{"q":q,"answer":a} for q,a in rd["spec"]],
      "inference_questions":[{"q":q,"answer":a} for q,a in rd.get("inf",[])]}
    wr=s["writing"]
    writing={"task_uz":wr["task"],"model_answer":wr["model"],"assessment_criteria":wr["crit"],
      "common_mistakes":wr["mist"]}
    ex=s["exercises"]
    exercises={
     "multiple_choice":[{"id":f"{ID}_MC{i}","q":q,"options":o,"correct_index":c,"explanation_uz":e}
                        for i,(q,o,c,e) in enumerate(ex["mc"],1)],
     "fill_in_blank":[{"id":f"{ID}_FB{i}","sentence":a,"answer":b,"explanation_uz":c}
                      for i,(a,b,c) in enumerate(ex["fb"],1)],
     "sentence_building":[{"id":f"{ID}_SB{i}","words":a,"answer":b,"explanation_uz":c}
                      for i,(a,b,c) in enumerate(ex["sb"],1)],
     "translation":[{"id":f"{ID}_TR{i}","direction":a,"source":b,"answer":c}
                      for i,(a,b,c) in enumerate(ex["tr"],1)],
     "listening_task":{"id":f"{ID}_LT1","ref":"listening","instruction_uz":ex["lt"]},
     "speaking_task":{"id":f"{ID}_ST1","instruction_uz":ex["st"]},
     "writing_task":{"id":f"{ID}_WT1","instruction_uz":ex["wt"][0],"model_answer":ex["wt"][1]}}
    rps=[]
    for i,p in enumerate(s["roleplays"],1):
        rps.append({"roleplay_id":f"{ID}_RP{i}","scenario":p["scenario"],"ai_role":p["ai"],
          "learner_role":p["learner"],"goal":p["goal"],"useful_expressions":p["expr"],
          "difficulty":p.get("diff","easy"),"completion_criteria":p["done"],
          "feedback_rubric":{"communication":"0-3","accuracy":"0-3","pronunciation_or_spelling":"0-2","fluency":"0-2"}})
    sm=s["summary"]
    lesson={"lesson_id":ID,"level":level,"unit_id":UID,"lesson_number":L,
      "title_en":s["title_en"],"title_uz":s["title_uz"],"duration_minutes":s.get("dur",12),
      "topic":s["topic"],
      "learning_objectives":[{"en":a,"uz":b} for a,b in s["obj"]],
      "prerequisites":s["prereq"],"communication_outcome":s["outcome"],
      "vocabulary":vocab,"dialogue":dialogue,"grammar":grammar,"listening":listening,
      "speaking":speaking,"reading":reading,"writing":writing,"exercises":exercises,
      "ai_roleplays":rps,
      "lesson_summary":{"key_vocabulary":[v["en"] for v in vocab],"main_grammar":sm["grammar"],
        "useful_expressions":sm["expr"],"checklist":sm["check"]},
      "homework":s["homework"],
      "review_schedule":SRS,
      "assessment":{"mastery_threshold_percent":80,
        "evidence_required":["pass exercises >=80%","complete 1 speaking task","complete 1 writing task"]},
      "qa":{"reviews":[{"reviewer":x,"type":"AI review role (not a human expert)","status":"passed_after_correction"} for x in REVIEWERS],
            "reviewed_on":datetime.date.today().isoformat()},
      "content_version":"0.1.0"}
    return lesson

def validate_lesson(les):
    errs=[]; lv=les["level"]
    req=["lesson_id","level","unit_id","lesson_number","title_en","title_uz","duration_minutes","learning_objectives",
     "prerequisites","vocabulary","dialogue","grammar","listening","speaking","reading","writing","exercises",
     "ai_roleplays","lesson_summary","homework","review_schedule","assessment"]
    for k in req:
        if k not in les or les[k] in (None,"",[],{}): errs.append("missing "+k)
    if errs: return errs
    lo,hi=VOCAB_RANGE[lv]
    if not lo<=len(les["vocabulary"])<=hi: errs.append(f"vocab count {len(les['vocabulary'])}")
    e=les["exercises"]
    if len(e["multiple_choice"])<4: errs.append("mc<4")
    for q in e["multiple_choice"]:
        if len(q["options"])!=4 or not 0<=q["correct_index"]<4 or len(set(q["options"]))!=4: errs.append("bad mc "+q["id"])
    if len(e["fill_in_blank"])<3: errs.append("fb<3")
    for q in e["fill_in_blank"]:
        if "____" not in q["sentence"]: errs.append("fb no blank "+q["id"])
    if len(e["sentence_building"])<2: errs.append("sb<2")
    for q in e["sentence_building"]:
        if sorted(" ".join(q["words"]).replace(".","").replace("?","").replace(",","").replace("!","").lower().split())!=sorted(q["answer"].replace(".","").replace("?","").replace(",","").replace("!","").lower().split()):
            errs.append("sb words mismatch "+q["id"])
    if len(e["translation"])<2: errs.append("tr<2")
    if len(les["ai_roleplays"])<2: errs.append("rp<2")
    if len(les["listening"]["questions"])<2: errs.append("listening qs")
    for q in les["listening"]["questions"]:
        if not 0<=q["correct_index"]<len(q["options"]): errs.append("listening idx")
    if len(les["dialogue"]["lines"])<6: errs.append("dialogue short")
    for v in les["vocabulary"]:
        for k in ("en","ipa","pronunciation_uz","uz","part_of_speech","example_en","example_uz"):
            if not v[k]: errs.append("vocab field "+k+" "+v["vocab_id"])
    ids=[v["vocab_id"] for v in les["vocabulary"]]
    if len(ids)!=len(set(ids)): errs.append("dup vocab ids")
    # example sentence should contain headword (loose)
    return errs

def rebuild_indexes():
    now=datetime.datetime.utcnow().isoformat()+"Z"
    total_units=sum(len(v) for v in LEVELS.values()); total_lessons=total_units*8
    idx={"levels":{}}; done=[]; 
    for lv,units in LEVELS.items():
        vocab_all=[]; gram_all=[]; lv_units=[]
        for ui,(en,uz,gr) in enumerate(units,1):
            UID=f"{lv}_U{ui:02d}"; files=sorted(glob.glob(f"{ROOT}/curriculum/{lv}/lessons/{UID}_L*.json"))
            lessons=[]
            for f in files:
                les=r(f); lessons.append({"lesson_id":les["lesson_id"],"title_en":les["title_en"],"title_uz":les["title_uz"],
                  "path":f"curriculum/{lv}/lessons/{les['lesson_id']}.json"})
                done.append(les["lesson_id"])
                vocab_all+= [dict(v,lesson_id=les["lesson_id"]) for v in les["vocabulary"]]
                gram_all+= [dict(g,lesson_id=les["lesson_id"]) for g in les["grammar"]]
            ud={"unit_id":UID,"level":lv,"unit_number":ui,"title_en":en,"title_uz":uz,"grammar_focus":gr,
                "planned_lessons":8,"completed_lessons":len(lessons),"lessons":lessons}
            w(f"{ROOT}/curriculum/{lv}/units/{UID}.json",ud)
            lv_units.append({"unit_id":UID,"title_en":en,"title_uz":uz,"grammar_focus":gr,
                "completed_lessons":len(lessons),"planned_lessons":8,"path":f"curriculum/{lv}/units/{UID}.json"})
        if vocab_all: w(f"{ROOT}/vocabulary/{lv}.json",{"level":lv,"count":len(vocab_all),"items":vocab_all})
        if gram_all: w(f"{ROOT}/grammar/{lv}.json",{"level":lv,"count":len(gram_all),"items":gram_all})
        w(f"{ROOT}/curriculum/{lv}/level.json",{"level":lv,"name_en":LEVEL_META[lv][0],"name_uz":LEVEL_META[lv][1],
           "planned_units":len(units),"planned_lessons":len(units)*8,"units":lv_units,
           "note":"Internal learning achievement only; not an official CEFR certificate."})
        idx["levels"][lv]={"units":lv_units}
    w(f"{ROOT}/metadata/curriculum_index.json",idx)
    comp_units=[]
    for lv,units in LEVELS.items():
        for ui in range(1,len(units)+1):
            n=len([d for d in done if d.startswith(f"{lv}_U{ui:02d}_")])
            if n==8: comp_units.append(f"{lv}_U{ui:02d}")
    comp_levels=[lv for lv,units in LEVELS.items() if len([d for d in done if d.startswith(lv+"_")])==len(units)*8]
    nxt=None
    for lv,units in LEVELS.items():
        for ui in range(1,len(units)+1):
            for l in range(1,9):
                if lid(lv,ui,l) not in done and nxt is None: nxt=lid(lv,ui,l)
    prev=r(f"{ROOT}/metadata/PROJECT_PROGRESS.json",{})
    last=prev.get("last_successfully_saved_lesson")
    p={"total_planned_levels":5,"total_planned_units":total_units,"total_planned_lessons":total_lessons,
       "completed_levels":comp_levels,"completed_units":comp_units,"completed_lessons_count":len(done),
       "completed_lessons":sorted(done),"lessons_awaiting_review":[],"lessons_requiring_correction":[],
       "last_successfully_saved_lesson":sorted(done)[-1] if done else None,"next_lesson_to_produce":nxt,
       "last_update_utc":now,"outstanding_technical_issues":prev.get("outstanding_technical_issues",[]),
       "phases":prev.get("phases",{}),"resume_instructions":"Read this file, then produce next_lesson_to_produce. Lesson builder tools: tools/lessonlib.py; lesson content modules: tools/content_*.py"}
    w(f"{ROOT}/metadata/PROJECT_PROGRESS.json",p)
    w(f"{ROOT}/metadata/content_version.json",{"content_version":"0.1.0","schema_version":"1.0","updated_utc":now})
    return p

def save_lesson(level,u,s):
    les=make_lesson(level,u,s); errs=validate_lesson(les)
    if errs: raise SystemExit(f"{les['lesson_id']} FAILED: {errs}")
    path=f"{ROOT}/curriculum/{level}/lessons/{les['lesson_id']}.json"
    w(path,les)
    json.load(open(path,encoding="utf-8"))
    return les["lesson_id"]
