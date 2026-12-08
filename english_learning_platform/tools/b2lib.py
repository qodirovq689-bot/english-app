from compact import lesson
def mk(n,topic,en,uz,prev,gid,pat,g_uz,forms,g_ex,g_mist,g_prac,vocab,ctx,ctx_uz,spk,lines,key,qa,
       lscript,lqs,rtitle,ren,ruz,rwords,rqs,wtask,wmodel,mc,fb,sb,tr,rps,gsum,expr,task):
    first=lines[0][1]
    return lesson(n,topic,en,uz,
      [(f"Use the grammar to talk about: {topic.lower()}",f"Grammatikani qo'llash: {topic.lower()}"),("Complete a real-life task in English","Hayotiy topshiriqni inglizcha bajarish"),("Check your B2 skills","B2 ko'nikmalarini tekshirish")],
      [prev],f"You can talk and write about: {topic.lower()}.",vocab,ctx,ctx_uz,spk,lines,key,qa,
      "Shadow the dialogue twice, then say it from memory.",
      gid,pat,g_uz,forms,g_ex,g_mist,g_prac,
      lscript,lqs,[g_ex[0]],
      [first]+expr[:2],"Stress the important word in each sentence.",
      qa[:2],["Build 4 sentences with the grammar of this lesson."],"Speak for 30 seconds about this topic.",
      f"The AI tutor plays the other person. Complete the task: {task}",
      rtitle,ren,ruz,rwords,[("What is the text about?",rqs[0])],[(rqs[1],rqs[2])],[(rqs[3],rqs[4])],
      wtask,wmodel,["Correct grammar","Clear and complete","5 or more sentences"],g_mist and [g_mist[0][0],g_mist[1][0]] or [],
      mc,fb,sb,tr,"Listen and answer the questions.","Say it aloud in full sentences.",
      ("Write 5 sentences.",wmodel.split(". ")[0]+"."),rps,gsum,expr,
      ["I can do this task in English","I can use this grammar","I can understand the main idea"],
      ["Review the vocabulary.","Practise the dialogue aloud.","Do the task with a friend."])

