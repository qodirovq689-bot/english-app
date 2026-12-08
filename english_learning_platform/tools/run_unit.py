import sys,importlib
sys.path.insert(0,'.')
import lessonlib as L
def run(mod):
    m=importlib.import_module(mod)
    for k in sorted(k for k in dir(m) if k.startswith('L') and k[1:].isdigit()):
        print("saved",L.save_lesson(m.LV,m.U,getattr(m,k)))
if __name__=="__main__":
    for a in sys.argv[1:]: run(a)
    p=L.rebuild_indexes(); print(p["completed_lessons_count"],p["next_lesson_to_produce"])
