from compact import lesson

def mk(n, topic, en, uz, prereq, gid, pat, g_uz, forms, g_ex, g_mist, g_prac, vocab, ctx, ctx_uz, spk, lines, key, qa,
       l_script, l_qs, r_title, r_en, r_uz, r_kv, r_misc, w_task, w_model, mc, fb, sb, tr, rps, sum_grammar, sum_expr, outcome):
    """Compact A2+ lesson builder (reconstructed). r_misc=[main_answer,spec_q,spec_a,inf_q,inf_a]."""
    lv = prereq.split("_")[0]
    return lesson(n, topic, en, uz,
        [("Review and use: " + topic.lower(), "Takrorlash va qo'llash: " + topic.lower()),
         ("Complete a real-life task in English", "Hayotiy topshiriqni inglizcha bajarish"),
         ("Use the new vocabulary in context", "Yangi so'zlarni kontekstda ishlatish")],
        [prereq], "You can handle a real-life situation: " + topic.lower() + ".", vocab, ctx, ctx_uz, spk, lines, key, qa,
        "Shadow the dialogue twice, then say it from memory.",
        gid, pat, g_uz, forms, g_ex, g_mist, g_prac,
        l_script, l_qs, [g_ex[0]], [lines[0][1]] + sum_expr[:2], "Stress the important word in each sentence.",
        qa[:2], ["Build 4 sentences with the grammar of this lesson."], "Speak for 30 seconds about this topic.",
        "The AI tutor plays the other person. Complete the task: " + outcome,
        r_title, r_en, r_uz, r_kv, [("What is the text about?", r_misc[0])], [(r_misc[1], r_misc[2])], [(r_misc[3], r_misc[4])],
        w_task, w_model, ["Correct grammar", "Clear and complete", "5 or more sentences"], [m[0] for m in g_mist[:2]],
        mc, fb, sb, tr, "Listen and answer the questions.", "Say it aloud in full sentences.",
        ("Write 5 sentences.", w_model.split(". ")[0].rstrip(".") + "."),
        rps, sum_grammar, sum_expr,
        ["I can do this task in English", "I can use this grammar", "I can understand the main idea"],
        ["Review the vocabulary.", "Practise the dialogue aloud.", "Do the task with a friend."])
