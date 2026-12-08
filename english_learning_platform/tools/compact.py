"""Compact helper: expands short lesson definitions into the dict shape lessonlib.make_lesson expects."""

def lesson(n, topic, en, uz, obj, prereq, outcome, vocab, ctx, ctx_uz, spk, lines, key, qa, shadow,
           gid, pat, g_uz, forms, g_ex, g_mist, g_prac,
           l_script, l_qs, l_hard, s_repeat, s_pron, s_qa, s_construct, s_mono, s_ai,
           r_title, r_en, r_uz, r_kv, r_main, r_spec, r_inf,
           w_task, w_model, w_crit, w_mist,
           mc, fb, sb, tr, lt, st, wt, rps, sum_grammar, sum_expr, sum_check, homework, dur=12, difficulty=1):
    return dict(n=n, topic=topic, title_en=en, title_uz=uz, dur=dur, difficulty=difficulty,
        obj=obj, prereq=prereq, outcome=outcome, vocab=vocab,
        dialogue=dict(context=ctx, context_uz=ctx_uz, speakers=[{"name": a, "role": b} for a, b in spk],
                      lines=lines, key=key, qa=qa, shadow=shadow),
        grammar=dict(id=gid, pattern=pat, uz=g_uz, forms=forms, ex=g_ex, mist=g_mist, practice=g_prac),
        listening=dict(speakers=[{"name": a, "accent": "British"} for a in ("Speaker A", "Speaker B")], accent="British English",
                       script=l_script, tts="Two voices, British English, slow pace.", qs=l_qs, hard=l_hard),
        speaking=dict(repeat=s_repeat, pron=s_pron, qa=s_qa, construct=s_construct, mono=s_mono, ai=s_ai),
        reading=dict(title=r_title, en=r_en, uz=r_uz, kv=r_kv, main=r_main, spec=r_spec, inf=r_inf),
        writing=dict(task=w_task, model=w_model, crit=w_crit, mist=w_mist),
        exercises=dict(mc=mc, fb=fb, sb=sb, tr=tr, lt=lt, st=st, wt=wt),
        roleplays=[dict(scenario=a, ai=b, learner="You", goal=c, expr=d, done=e) for a, b, c, d, e in rps],
        summary=dict(grammar=sum_grammar, expr=sum_expr, check=sum_check), homework=homework)
