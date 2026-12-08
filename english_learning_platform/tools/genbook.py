import json,glob,os,sys
from docx import Document
from docx.shared import Pt
O="/mnt/user-data/outputs/english_learning_platform"
LVN={"A1":"Beginner","A2":"Elementary","B1":"Intermediate","B2":"Upper-Intermediate","C1":"Advanced"}
def build(lv):
    doc=Document(); st=doc.styles["Normal"]; st.font.name="DejaVu Sans"; st.font.size=Pt(10)
    doc.add_heading(f"English Learning Platform - {lv} {LVN[lv]}",0)
    doc.add_paragraph("Student book. Internal learning achievement only; not an official CEFR certificate.")
    units={}
    for f in sorted(glob.glob(f"{O}/curriculum/{lv}/lessons/*.json")):
        d=json.load(open(f,encoding="utf-8")); units.setdefault(d["unit_id"],[]).append(d)
    for u,ls in units.items():
        doc.add_heading(f"Unit {u}",1); key=[]
        for d in ls:
            doc.add_heading(f"{d['lesson_id']} - {d['title_en']} / {d['title_uz']}",2)
            g=d["grammar"][0]
            doc.add_paragraph(f"Grammar: {g['pattern']}").runs[0].bold=True
            doc.add_paragraph(g["explanation_uz"])
            for e in g["examples"]: doc.add_paragraph(f"{e['en']} - {e['uz']}",style="List Bullet")
            t=doc.add_table(rows=1,cols=4); t.style="Light Grid Accent 1"
            for c,h in zip(t.rows[0].cells,["Word","IPA","Uzbek","Example"]): c.text=h
            for v in d["vocabulary"]:
                r=t.add_row().cells; r[0].text=v["en"]; r[1].text=v["ipa"]; r[2].text=v["uz"]; r[3].text=v["example_en"] if "example_en" in v else v.get("ex_en","")
            doc.add_paragraph("Dialogue").runs[0].bold=True
            for l in d["dialogue"]["lines"]: doc.add_paragraph(f"{l['speaker']}: {l['en']}  ({l['uz']})")
            rd=d["reading"]; doc.add_paragraph(f"Reading - {rd['title']}").runs[0].bold=True
            doc.add_paragraph(rd["text_en"]); doc.add_paragraph(rd["text_uz"])
            doc.add_paragraph("Exercises").runs[0].bold=True
            ex=d["exercises"]
            for i,m in enumerate(ex["multiple_choice"],1): doc.add_paragraph(f"{i}. {m['q']}  "+"  ".join(f"({chr(97+k)}) {o}" for k,o in enumerate(m["options"])))
            for i,m in enumerate(ex["fill_in_blank"],1): doc.add_paragraph(f"F{i}. {m['sentence']}")
            for i,m in enumerate(ex["sentence_building"],1): doc.add_paragraph(f"S{i}. Put in order: {' / '.join(m['words'])}")
            for i,m in enumerate(ex["translation"],1): doc.add_paragraph(f"T{i}. ({m['direction']}) {m['source']}")
            wt=d["writing"]; doc.add_paragraph("Writing: "+str(wt.get("task_en") or wt.get("task_uz") or ""))
            key.append((d["lesson_id"],[chr(97+m["correct_index"]) for m in ex["multiple_choice"]],[m["answer"] for m in ex["fill_in_blank"]],[m["answer"] for m in ex["sentence_building"]],[m["answer"] for m in ex["translation"]]))
        doc.add_heading(f"Answer key - {u}",2)
        for k in key:
            doc.add_paragraph(f"{k[0]}: MC {', '.join(k[1])} | FB {', '.join(k[2])} | SB {' / '.join(k[3])} | TR {' / '.join(k[4])}")
        doc.add_page_break()
    os.makedirs(f"{O}/exports",exist_ok=True)
    doc.save(f"{O}/exports/English_{lv}_student_book.docx")
for lv in sys.argv[1:]: build(lv); print("done",lv)
