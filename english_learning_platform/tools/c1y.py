from c1x import mk2
def B(n,topic,en,uz,prev,gid,pat,g_uz,pos,neg,qn,gex,gm,gp,vocab,ctx,ctxuz,spk,lines,qa,lqs,rt,ren,ruz,rw,rq,wtask,wmodel,mc,fb,sb,tr,rps,expr,task):
    v=[x+(x[0],) for x in vocab]
    R=list(rps)
    return mk2(n,topic,en,uz,prev,gid,pat,g_uz,{"positive":pos,"negative":neg,"question":qn},gex,gm,gp,v,ctx,ctxuz,spk,lines,qa,lqs,rt,ren,ruz,rw,rq,wtask,wmodel,mc,fb,sb,tr,R,pat.split(":")[0],expr,task)
