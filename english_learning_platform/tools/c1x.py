from c1lib import mk
def mk2(n,topic,en,uz,prev,gid,pat,g_uz,forms,g_ex,g_mist,g_prac,vocab,ctx,ctx_uz,spk,lines,qa,lqs,rtitle,ren,ruz,rwords,rqs,wtask,wmodel,mc,fb,sb,tr,rps,gsum,expr,task):
    key=[lines[0][1],lines[2][1],lines[4][1]]
    ls=" ".join(l[1] for l in (lines[1],lines[3],lines[5]))
    return mk(n,topic,en,uz,prev,gid,pat,g_uz,forms,g_ex,g_mist,g_prac,vocab,ctx,ctx_uz,spk,lines,key,qa,ls,lqs,rtitle,ren,ruz,rwords,rqs,wtask,wmodel,mc,fb,sb,tr,rps,gsum,expr,task)
