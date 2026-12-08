import json,glob,os,datetime
O="/mnt/user-data/outputs/english_learning_platform"
def w(p,o):
    os.makedirs(os.path.dirname(p),exist_ok=True); json.dump(o,open(p,"w",encoding="utf-8"),ensure_ascii=False,indent=2)
rp=[];tasks=[]
for f in sorted(glob.glob(f"{O}/curriculum/*/lessons/*.json")):
    d=json.load(open(f,encoding="utf-8")); ID=d["lesson_id"]
    for r in d["ai_roleplays"]:
        rp.append({"roleplay_id":r["roleplay_id"],"lesson_id":ID,"level":d["level"],"scenario":r["scenario"],"ai_role":r["ai_role"],"learner_role":r["learner_role"],
                   "goal":r["goal"],"useful_expressions":r["useful_expressions"],"completion_criteria":r["completion_criteria"],"feedback_rubric":r["feedback_rubric"]})
    tasks.append({"lesson_id":ID,"level":d["level"],"title_en":d["title_en"],"target_grammar":d["grammar"][0].get("pattern") if d.get("grammar") else None,
                  "target_vocabulary":[v["en"] for v in d["vocabulary"]],"conversation_task":d["speaking"].get("ai_tutor_conversation")})
for lv in ["A1","A2","B1","B2","C1"]:
    w(f"{O}/ai_tutor/roleplays/{lv}.json",{"level":lv,"count":len([r for r in rp if r["level"]==lv]),"items":[r for r in rp if r["level"]==lv]})
    w(f"{O}/ai_tutor/lesson_tasks/{lv}.json",{"level":lv,"items":[t for t in tasks if t["level"]==lv]})
w(f"{O}/ai_tutor/tutor_config.json",{
 "name":"English Tutor (Uzbek learners)","version":"1.0","instruction_language":{"A1":"uz+en","A2":"uz+en","B1":"en with uz help","B2":"en","C1":"en"},
 "system_prompt":"You are a patient English tutor for Uzbek-speaking learners. You receive the learner's current lesson (target grammar and vocabulary) and a roleplay card. Play the assigned role, keep turns short for the level, and steer the learner to use the target language. Correct at most two errors per turn: first recast naturally, then give a one-line explanation (Uzbek for A1-B1, English for B2-C1). Praise specific successes. Never invent official CEFR certification: results are internal learning achievement only. Stay within the lesson's level.",
 "turn_policy":{"max_ai_words":{"A1":25,"A2":35,"B1":50,"B2":70,"C1":90},"corrections_per_turn":2,"end_after_turns":8},
 "feedback_rubric":{"communication":"0-3","accuracy":"0-3","pronunciation_or_spelling":"0-2","fluency":"0-2"},
 "mastery":{"threshold_percent":80,"evidence":["exercises >=80%","1 speaking task","1 writing task"]},
 "spaced_repetition":[{"step":0,"after":"immediately"},{"step":1,"after_days":1},{"step":2,"after_days":3},{"step":3,"after_days":7},{"step":4,"after_days":14},{"step":5,"after_days":30}],
 "data_sources":{"roleplays":"ai_tutor/roleplays/<LEVEL>.json","lesson_tasks":"ai_tutor/lesson_tasks/<LEVEL>.json","vocabulary":"vocabulary/<LEVEL>.json","grammar":"grammar/<LEVEL>.json","assessments":"assessments/assessment_index.json"},
 "safety":"Learner data stays on device; no personal data requested beyond the first name."})
print(len(rp),len(tasks))
