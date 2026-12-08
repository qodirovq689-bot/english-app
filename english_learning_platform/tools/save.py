import sys,importlib
sys.path.insert(0,'.')
import lessonlib as L
for mod in sys.argv[1:]:
    m=importlib.import_module(mod)
    for k in sorted(k for k in dir(m) if k.startswith('L') and k[1:].isdigit()):
        print("saved",L.save_lesson(m.LV,m.U,getattr(m,k)))
