import json,sys,datetime,os,re,glob
f="/mnt/user-data/outputs/english_learning_platform/metadata/PROJECT_PROGRESS.json"
p=json.load(open(f))
for n in sys.argv[1:]:
    if n not in p["completed_lessons"]: p["completed_lessons"].append(n)
p["completed_lessons"].sort(); p["completed_lessons_count"]=len(p["completed_lessons"])
last=p["completed_lessons"][-1]; p["last_successfully_saved_lesson"]=last
lv,u,l=last.split("_"); u=int(u[1:]); l=int(l[1:])
UN={"A1":20,"A2":20,"B1":24,"B2":24,"C1":20}
NX={"A1":"A2","A2":"B1","B1":"B2","B2":"C1"}
if l==8:
    u+=1; l=1
    if u>UN[lv]: lv=NX[lv]; u=1
else: l+=1
p["next_lesson_to_produce"]=f"{lv}_U{u:02d}_L{l:02d}"
a2=sum(1 for x in p['completed_lessons'] if x.startswith('A2'))
p["phases"]["3_A2"]="complete (160/160 lessons)" if a2==160 else f"in progress ({a2}/160 lessons)"
b1=sum(1 for x in p['completed_lessons'] if x.startswith('B1'))
if b1: p["phases"]["4_B1"]=f"in progress ({b1}/192 lessons)"
p["last_update_utc"]=datetime.datetime.now(datetime.timezone.utc).isoformat().replace("+00:00","Z")
json.dump(p,open(f,"w",encoding="utf-8"),ensure_ascii=False,indent=2)
print(p["next_lesson_to_produce"],p["completed_lessons_count"])
