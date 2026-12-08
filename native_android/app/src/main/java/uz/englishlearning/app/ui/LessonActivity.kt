package uz.englishlearning.app.ui

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import com.google.android.material.chip.Chip
import com.google.android.material.chip.ChipGroup
import org.json.JSONArray
import uz.englishlearning.app.data.AppDatabase
import uz.englishlearning.app.model.*
import uz.englishlearning.app.services.AudioPlayerController
import uz.englishlearning.app.services.SpeechController
import uz.englishlearning.app.services.SrsRating
import java.util.Locale

class LessonActivity : AppCompatActivity() {
    private val stepTitles = listOf(
        "1. Maqsad",
        "2. Lug'at",
        "3. Dialog",
        "4. Grammatika",
        "5. Listening",
        "6. Speaking",
        "7. Reading",
        "8. Writing",
        "9. Mashqlar",
        "10. Roleplay & Yakun"
    )

    private lateinit var db: AppDatabase
    private lateinit var audio: AudioPlayerController
    private lateinit var speech: SpeechController

    private lateinit var lessonId: String
    private lateinit var detail: LessonDetail
    private lateinit var progress: LessonProgress
    private lateinit var vocab: List<VocabularyItem>
    private lateinit var grammar: List<GrammarTopic>
    private lateinit var exercises: List<ExerciseItem>
    private lateinit var roleplays: List<AiRoleplay>

    private lateinit var stepContainer: LinearLayout
    private lateinit var stepChipsRow: LinearLayout
    private lateinit var stepProgressBar: ProgressBar
    private lateinit var prevBtn: MaterialButton
    private lateinit var nextBtn: MaterialButton

    private var currentStep = 0
    private var audioSpeed = 1.0f

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        lessonId = intent.getStringExtra("lesson_id") ?: "A1_U01_L01"
        db = AppDatabase.get(this)
        audio = AudioPlayerController(this)
        speech = SpeechController(this)
        speech.initTts()

        val loaded = db.getLessonDetail(lessonId)
        if (loaded == null) {
            Toast.makeText(this, "Dars topilmadi: $lessonId", Toast.LENGTH_LONG).show()
            finish()
            return
        }
        detail = loaded
        progress = db.getLessonProgress(lessonId)
        vocab = db.getLessonVocabulary(lessonId)
        grammar = db.getLessonGrammar(lessonId)
        exercises = db.getLessonExercises(lessonId)
        roleplays = db.getLessonRoleplays(lessonId)
        currentStep = progress.currentStepIndex.coerceIn(0, stepTitles.size - 1)
        db.openLessonAndSaveStep(lessonId, currentStep)

        buildLayout()
        renderStep()
    }

    override fun onDestroy() {
        audio.release()
        speech.release()
        super.onDestroy()
    }

    private fun buildLayout() {
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }

        val toolbar = MaterialToolbar(this).apply {
            title = detail.titleUz
            subtitle = "${detail.lessonId} • ${detail.titleEn}"
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }

        val hScroll = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
        }
        stepChipsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            val p = UiHelpers.dp(this@LessonActivity, 8)
            setPadding(p, p, p, p)
        }
        hScroll.addView(stepChipsRow)

        stepProgressBar = UiHelpers.makeProgressBar(this, 10, UiHelpers.cefrColor(detail.levelCode))

        val bodyScroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        stepContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@LessonActivity, 16)
            setPadding(p, p, p, p)
        }
        bodyScroll.addView(stepContainer)

        val bottomBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            val p = UiHelpers.dp(this@LessonActivity, 12)
            setPadding(p, p, p, p)
        }
        prevBtn = MaterialButton(this).apply {
            text = "Oldingi"
            setOnClickListener { goToStep(currentStep - 1) }
        }
        nextBtn = MaterialButton(this).apply {
            text = "Keyingi bosqich"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginStart = UiHelpers.dp(this@LessonActivity, 8)
            }
            setOnClickListener {
                if (currentStep < stepTitles.size - 1) goToStep(currentStep + 1)
                else finishLesson()
            }
        }
        bottomBar.addView(prevBtn)
        bottomBar.addView(nextBtn)

        root.addView(toolbar)
        root.addView(hScroll)
        root.addView(stepProgressBar)
        root.addView(bodyScroll)
        root.addView(bottomBar)
        setContentView(root)
    }

    private fun goToStep(step: Int) {
        currentStep = step.coerceIn(0, stepTitles.size - 1)
        db.openLessonAndSaveStep(lessonId, currentStep)
        progress = db.getLessonProgress(lessonId)
        renderStep()
    }

    private fun renderStep() {
        stepChipsRow.removeAllViews()
        for (i in stepTitles.indices) {
            val btn = MaterialButton(this).apply {
                text = stepTitles[i]
                isAllCaps = false
                textSize = 12f
                val active = i == currentStep
                setBackgroundColor(if (active) UiHelpers.cefrColor(detail.levelCode) else Color.parseColor("#64748B"))
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginEnd = UiHelpers.dp(this@LessonActivity, 6) }
                setOnClickListener { goToStep(i) }
            }
            stepChipsRow.addView(btn)
        }
        stepProgressBar.progress = ((currentStep + 1) * 100) / stepTitles.size
        prevBtn.visibility = if (currentStep > 0) View.VISIBLE else View.GONE
        nextBtn.text = if (currentStep < stepTitles.size - 1) "Keyingi bosqich" else "Darsni yakunlash"

        stepContainer.removeAllViews()
        when (currentStep) {
            0 -> renderOverview()
            1 -> renderVocabulary()
            2 -> renderDialogue()
            3 -> renderGrammar()
            4 -> renderListening()
            5 -> renderSpeaking()
            6 -> renderReading()
            7 -> renderWriting()
            8 -> renderExercises()
            9 -> renderRoleplayAndSummary()
        }
    }

    private fun renderOverview() {
        val card = UiHelpers.makeCard(this)
        val col = UiHelpers.makeCardColumn(this)
        col.addView(UiHelpers.makeBadge(this, "${detail.levelCode} • ${detail.durationMinutes} daqiqa • ${detail.topic}", UiHelpers.cefrColor(detail.levelCode)))
        col.addView(UiHelpers.spacer(this, 8))
        col.addView(UiHelpers.makeTitle(this, detail.titleEn, 20f))
        col.addView(UiHelpers.makeTitle(this, detail.titleUz, 16f, UiHelpers.cefrColor(detail.levelCode)))
        col.addView(UiHelpers.spacer(this, 10))
        col.addView(UiHelpers.makeTitle(this, "Aloqa natijasi:", 14f))
        col.addView(UiHelpers.makeBody(this, detail.communicationOutcome))
        card.addView(col)
        stepContainer.addView(card)

        val objCard = UiHelpers.makeCard(this)
        val objCol = UiHelpers.makeCardColumn(this)
        objCol.addView(UiHelpers.makeTitle(this, "Dars maqsadlari:", 16f))
        for (i in 0 until detail.learningObjectives.length()) {
            val o = detail.learningObjectives.optJSONObject(i) ?: continue
            objCol.addView(UiHelpers.makeBody(this, "✓ ${o.optString("uz")}", 14f, 1f))
            objCol.addView(UiHelpers.makeBody(this, "   ${o.optString("en")}", 12f, 0.7f))
        }
        if (detail.prerequisites.length() > 0) {
            objCol.addView(UiHelpers.spacer(this, 8))
            objCol.addView(UiHelpers.makeTitle(this, "Oldingi talablar:", 14f))
            for (i in 0 until detail.prerequisites.length()) {
                objCol.addView(UiHelpers.makeBody(this, "• ${detail.prerequisites.optString(i)}"))
            }
        }
        objCard.addView(objCol)
        stepContainer.addView(objCard)
    }

    private fun renderVocabulary() {
        stepContainer.addView(UiHelpers.makeTitle(this, "Yangi so'zlar (${vocab.size} ta)", 18f))
        stepContainer.addView(UiHelpers.spacer(this, 8))
        for (w in vocab) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, "${w.en}  (${w.partOfSpeech})", 18f))
            col.addView(UiHelpers.makeBody(this, "IPA: ${w.ipa}  •  Talaffuz: [${w.pronunciationUz}]"))
            col.addView(UiHelpers.makeTitle(this, "Tarjima: ${w.uz}", 15f, UiHelpers.cefrColor(detail.levelCode)))
            col.addView(UiHelpers.makeBody(this, "Misol: ${w.exampleEn}"))
            col.addView(UiHelpers.makeBody(this, w.exampleUz, 13f, 0.75f))
            if (w.collocations.isNotEmpty()) {
                col.addView(UiHelpers.makeBody(this, "Birikma: ${w.collocations}", 13f))
            }
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            row.addView(MaterialButton(this).apply {
                text = "Tinglash"
                setOnClickListener { speech.speakEnglish(w.en) }
            })
            row.addView(MaterialButton(this).apply {
                text = "Eslab qoldim (${w.masteryScore}%)"
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginStart = UiHelpers.dp(this@LessonActivity, 8) }
                setOnClickListener {
                    db.recordSrsReview(w, SrsRating.EASY)
                    vocab = db.getLessonVocabulary(lessonId)
                    renderStep()
                }
            })
            col.addView(UiHelpers.spacer(this, 6))
            col.addView(row)
            card.addView(col)
            stepContainer.addView(card)
        }
    }

    private fun addAudioBar(assetPath: String, title: String) {
        val card = UiHelpers.makeCard(this)
        val col = UiHelpers.makeCardColumn(this)
        col.addView(UiHelpers.makeTitle(this, title, 15f))
        if (!audio.assetExists(assetPath)) {
            col.addView(UiHelpers.makeBody(this, "Audio fayl topilmadi: $assetPath", 13f))
            card.addView(col)
            stepContainer.addView(card)
            return
        }
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val playBtn = MaterialButton(this).apply { text = "Ijro / Pauza" }
        val replayBtn = MaterialButton(this).apply {
            text = "Qayta"
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { marginStart = UiHelpers.dp(this@LessonActivity, 6) }
        }
        val speedBtn = MaterialButton(this).apply {
            text = "${audioSpeed}x"
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { marginStart = UiHelpers.dp(this@LessonActivity, 6) }
        }
        playBtn.setOnClickListener {
            val err = audio.playOrPause(assetPath, audioSpeed)
            if (err != null) Toast.makeText(this, err, Toast.LENGTH_SHORT).show()
        }
        replayBtn.setOnClickListener {
            val err = audio.replay(assetPath, audioSpeed)
            if (err != null) Toast.makeText(this, err, Toast.LENGTH_SHORT).show()
        }
        speedBtn.setOnClickListener {
            val speeds = listOf(0.75f, 1.0f, 1.25f, 1.5f)
            val next = speeds[(speeds.indexOf(audioSpeed) + 1) % speeds.size]
            audioSpeed = next
            audio.setSpeed(next)
            speedBtn.text = "${next}x"
        }
        row.addView(playBtn)
        row.addView(replayBtn)
        row.addView(speedBtn)
        col.addView(UiHelpers.spacer(this, 6))
        col.addView(row)
        card.addView(col)
        stepContainer.addView(card)
    }

    private fun renderDialogue() {
        addAudioBar(detail.dialogueAudioAsset(), "Dialog audiosi (MP3)")
        val d = detail.dialogue
        val infoCard = UiHelpers.makeCard(this)
        val infoCol = UiHelpers.makeCardColumn(this)
        infoCol.addView(UiHelpers.makeTitle(this, d.optString("context"), 15f))
        infoCol.addView(UiHelpers.makeBody(this, d.optString("context_uz")))
        infoCard.addView(infoCol)
        stepContainer.addView(infoCard)

        val lines = d.optJSONArray("lines") ?: JSONArray()
        for (i in 0 until lines.length()) {
            val line = lines.optJSONObject(i) ?: continue
            val en = line.optString("en")
            val uz = line.optString("uz")
            val sp = line.optString("speaker")
            val c = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this, 12)
            col.addView(UiHelpers.makeTitle(this, "$sp: $en", 15f))
            col.addView(UiHelpers.makeBody(this, uz, 13f))
            col.addView(MaterialButton(this).apply {
                text = "Tinglash"
                setOnClickListener { speech.speakEnglish(en) }
            })
            c.addView(col)
            stepContainer.addView(c)
        }

        val qs = d.optJSONArray("comprehension_questions") ?: JSONArray()
        if (qs.length() > 0) {
            val qCard = UiHelpers.makeCard(this)
            val qCol = UiHelpers.makeCardColumn(this)
            qCol.addView(UiHelpers.makeTitle(this, "Dialog savollari:", 15f))
            for (i in 0 until qs.length()) {
                val q = qs.optJSONObject(i) ?: continue
                qCol.addView(UiHelpers.makeBody(this, "• ${q.optString("q")}\n  Javob: ${q.optString("answer")}"))
            }
            qCard.addView(qCol)
            stepContainer.addView(qCard)
        }
        val shad = d.optString("shadowing_task")
        if (shad.isNotEmpty()) {
            val sCard = UiHelpers.makeCard(this)
            val sCol = UiHelpers.makeCardColumn(this)
            sCol.addView(UiHelpers.makeTitle(this, "Shadowing mashqi:", 15f))
            sCol.addView(UiHelpers.makeBody(this, shad))
            sCard.addView(sCol)
            stepContainer.addView(sCard)
        }
    }

    private fun renderGrammar() {
        for (g in grammar) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, g.pattern, 17f))
            col.addView(UiHelpers.spacer(this, 6))
            col.addView(UiHelpers.makeBody(this, g.explanationUz))

            val fKeys = g.forms.keys()
            if (fKeys.hasNext()) {
                col.addView(UiHelpers.spacer(this, 8))
                col.addView(UiHelpers.makeTitle(this, "Formula:", 14f))
                while (fKeys.hasNext()) {
                    val k = fKeys.next()
                    col.addView(UiHelpers.makeBody(this, "• $k: ${g.forms.optString(k)}"))
                }
            }

            if (g.examples.length() > 0) {
                col.addView(UiHelpers.spacer(this, 8))
                col.addView(UiHelpers.makeTitle(this, "Misollar:", 14f))
                for (i in 0 until g.examples.length()) {
                    val ex = g.examples.optJSONObject(i) ?: continue
                    col.addView(UiHelpers.makeBody(this, "• ${ex.optString("en")} — ${ex.optString("uz")}"))
                }
            }

            if (g.commonMistakes.length() > 0) {
                col.addView(UiHelpers.spacer(this, 8))
                col.addView(UiHelpers.makeTitle(this, "Keng tarqalgan xatolar:", 14f, Color.parseColor("#E11D48")))
                for (i in 0 until g.commonMistakes.length()) {
                    val m = g.commonMistakes.optJSONObject(i) ?: continue
                    col.addView(UiHelpers.makeBody(
                        this,
                        "✗ ${m.optString("incorrect")}\n✓ ${m.optString("correct")}\n${m.optString("note_uz")}"
                    ))
                }
            }

            if (g.practice.length() > 0) {
                col.addView(UiHelpers.spacer(this, 8))
                col.addView(UiHelpers.makeTitle(this, "Amaliy mashq:", 14f))
                for (i in 0 until g.practice.length()) {
                    val p = g.practice.optJSONObject(i) ?: continue
                    col.addView(UiHelpers.makeBody(this, "• ${p.optString("prompt")}\n  ✓ ${p.optString("answer")}"))
                }
            }
            card.addView(col)
            stepContainer.addView(card)
        }
    }

    private fun renderListening() {
        addAudioBar(detail.dialogueAudioAsset(), "Listening audiosi (${detail.listening.optString("accent", "English")})")
        val l = detail.listening
        val scriptView = UiHelpers.makeBody(this, l.optString("script")).apply { visibility = View.GONE }
        val scriptCard = UiHelpers.makeCard(this)
        val scriptCol = UiHelpers.makeCardColumn(this)
        val toggleBtn = MaterialButton(this).apply {
            text = "Audio matnini ko'rsatish"
            setOnClickListener {
                val show = scriptView.visibility != View.VISIBLE
                scriptView.visibility = if (show) View.VISIBLE else View.GONE
                text = if (show) "Matnni yashirish" else "Audio matnini ko'rsatish"
            }
        }
        scriptCol.addView(toggleBtn)
        scriptCol.addView(scriptView)
        scriptCard.addView(scriptCol)
        stepContainer.addView(scriptCard)

        val qs = l.optJSONArray("questions") ?: JSONArray()
        for (i in 0 until qs.length()) {
            val q = qs.optJSONObject(i) ?: continue
            val opts = q.optJSONArray("options") ?: JSONArray()
            val correctIdx = q.optInt("correct_index", 0)
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, "${i + 1}. ${q.optString("q")}", 15f))
            val rg = RadioGroup(this)
            val fb = UiHelpers.makeBody(this, "")
            for (oi in 0 until opts.length()) {
                rg.addView(RadioButton(this).apply {
                    id = View.generateViewId()
                    tag = oi
                    text = opts.optString(oi)
                })
            }
            rg.setOnCheckedChangeListener { group, checkedId ->
                val rb = group.findViewById<RadioButton>(checkedId)
                val chosen = (rb?.tag as? Int) ?: -1
                fb.text = if (chosen == correctIdx) {
                    "✓ To'g'ri! ${q.optString("explanation_uz")}"
                } else {
                    "✗ Noto'g'ri. To'g'ri javob: ${opts.optString(correctIdx)}. ${q.optString("explanation_uz")}"
                }
            }
            col.addView(rg)
            col.addView(fb)
            card.addView(col)
            stepContainer.addView(card)
        }
    }

    private fun renderSpeaking() {
        val s = detail.speaking
        val card = UiHelpers.makeCard(this)
        val col = UiHelpers.makeCardColumn(this)
        col.addView(UiHelpers.makeTitle(this, "Talaffuz bo'yicha ko'rsatma:", 16f))
        col.addView(UiHelpers.makeBody(this, s.optString("pronunciation_focus")))
        card.addView(col)
        stepContainer.addView(card)

        val sttOk = speech.isSttAvailable()
        val repeat = s.optJSONArray("repeat_after_me") ?: JSONArray()
        val sttStatusView = UiHelpers.makeBody(
            this,
            if (sttOk) "Mikrofon tugmasi orqali talaffuzingizni tekshirishingiz mumkin."
            else "Qurilmada Speech-to-Text mavjud emas; TTS tinglab ovoz chiqarib takrorlang."
        )

        val repCard = UiHelpers.makeCard(this)
        val repCol = UiHelpers.makeCardColumn(this)
        repCol.addView(UiHelpers.makeTitle(this, "Takrorlash mashqlari:", 16f))
        repCol.addView(sttStatusView)
        for (i in 0 until repeat.length()) {
            val phrase = repeat.optString(i)
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            row.addView(UiHelpers.makeBody(this, phrase, 14f, 1f).apply {
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            row.addView(MaterialButton(this).apply {
                text = "Tinglash"
                setOnClickListener { speech.speakEnglish(phrase) }
            })
            if (sttOk) {
                row.addView(MaterialButton(this).apply {
                    text = "Mikrofon"
                    layoutParams = LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply { marginStart = UiHelpers.dp(this@LessonActivity, 4) }
                    setOnClickListener {
                        if (ContextCompat.checkSelfPermission(this@LessonActivity, Manifest.permission.RECORD_AUDIO)
                            != PackageManager.PERMISSION_GRANTED
                        ) {
                            ActivityCompat.requestPermissions(this@LessonActivity, arrayOf(Manifest.permission.RECORD_AUDIO), 44)
                            return@setOnClickListener
                        }
                        sttStatusView.text = "Gapiring..."
                        speech.startListening(
                            onResult = { heard ->
                                val pct = speech.compareTranscript(phrase, heard)
                                sttStatusView.text = "Eshitildi: \"$heard\"${if (pct != null) " • Moslik: $pct%" else ""}"
                            },
                            onError = { err -> sttStatusView.text = err }
                        )
                    }
                })
            }
            repCol.addView(row)
        }
        repCard.addView(repCol)
        stepContainer.addView(repCard)

        val mono = s.optString("short_monologue")
        if (mono.isNotEmpty()) {
            val mCard = UiHelpers.makeCard(this)
            val mCol = UiHelpers.makeCardColumn(this)
            mCol.addView(UiHelpers.makeTitle(this, "Qisqa monolog:", 15f))
            mCol.addView(UiHelpers.makeBody(this, mono))
            mCard.addView(mCol)
            stepContainer.addView(mCard)
        }

        stepContainer.addView(MaterialButton(this).apply {
            text = if (progress.speakingCompleted) "✓ Speaking bajarildi" else "Gapirish mashqini bajardim"
            isEnabled = !progress.speakingCompleted
            setOnClickListener {
                progress = db.updateLessonProgress(lessonId, speakingCompleted = true)
                renderStep()
            }
        })
    }

    private fun renderReading() {
        addAudioBar(detail.readingAudioAsset(), "Reading audiosi (MP3)")
        val r = detail.reading
        val card = UiHelpers.makeCard(this)
        val col = UiHelpers.makeCardColumn(this)
        col.addView(UiHelpers.makeTitle(this, r.optString("title", "Reading"), 18f))
        col.addView(UiHelpers.spacer(this, 6))
        col.addView(UiHelpers.makeBody(this, r.optString("text_en"), 15f, 1f))
        val uzView = UiHelpers.makeBody(this, "\n${r.optString("text_uz")}").apply { visibility = View.GONE }
        col.addView(MaterialButton(this).apply {
            text = "O'zbekcha tarjimasini ko'rsatish"
            setOnClickListener {
                val show = uzView.visibility != View.VISIBLE
                uzView.visibility = if (show) View.VISIBLE else View.GONE
                text = if (show) "Tarjimani yashirish" else "O'zbekcha tarjimasini ko'rsatish"
            }
        })
        col.addView(uzView)
        card.addView(col)
        stepContainer.addView(card)

        val qs = listOf("main_idea_questions", "specific_information_questions", "inference_questions")
        val qCard = UiHelpers.makeCard(this)
        val qCol = UiHelpers.makeCardColumn(this)
        qCol.addView(UiHelpers.makeTitle(this, "Matn bo'yicha savollar:", 15f))
        for (k in qs) {
            val arr = r.optJSONArray(k) ?: continue
            for (i in 0 until arr.length()) {
                val q = arr.optJSONObject(i) ?: continue
                qCol.addView(UiHelpers.makeBody(this, "• ${q.optString("q")}\n  Javob: ${q.optString("answer")}"))
            }
        }
        qCard.addView(qCol)
        stepContainer.addView(qCard)
    }

    private fun renderWriting() {
        val w = detail.writing
        val card = UiHelpers.makeCard(this)
        val col = UiHelpers.makeCardColumn(this)
        col.addView(UiHelpers.makeTitle(this, "Yozuv topshirig'i (Writing):", 16f))
        col.addView(UiHelpers.makeBody(this, w.optString("task_uz")))
        card.addView(col)
        stepContainer.addView(card)

        val input = EditText(this).apply {
            hint = "Ingliz tilida yozma javobingizni kiriting..."
            minLines = 4
            setText(db.getWritingDraft(lessonId))
        }
        stepContainer.addView(input)

        val modelView = UiHelpers.makeBody(this, "Namuna javob:\n${w.optString("model_answer")}")
            .apply { visibility = View.GONE }

        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        row.addView(MaterialButton(this).apply {
            text = if (progress.writingCompleted) "Yangilash" else "Saqlash va topshirish"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                val txt = input.text.toString().trim()
                if (txt.length < 8) {
                    Toast.makeText(this@LessonActivity, "Kamida bir nechta so'z yozing.", Toast.LENGTH_SHORT).show()
                    return@setOnClickListener
                }
                db.saveWritingDraft(lessonId, txt)
                progress = db.updateLessonProgress(lessonId, writingCompleted = true)
                Toast.makeText(this@LessonActivity, "Yozma ishingiz saqlandi!", Toast.LENGTH_SHORT).show()
                renderStep()
            }
        })
        row.addView(MaterialButton(this).apply {
            text = "Namuna"
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { marginStart = UiHelpers.dp(this@LessonActivity, 8) }
            setOnClickListener {
                modelView.visibility = if (modelView.visibility == View.VISIBLE) View.GONE else View.VISIBLE
            }
        })
        stepContainer.addView(row)
        stepContainer.addView(modelView)
    }

    private fun renderExercises() {
        stepContainer.addView(UiHelpers.makeTitle(
            this,
            "Interaktiv mashqlar (${exercises.size} ta) • Eng yaxshi: ${progress.exerciseScorePercent.toInt()}%",
            16f
        ))
        stepContainer.addView(UiHelpers.spacer(this, 8))

        val mcSelected = mutableMapOf<String, Int>()
        val textInputs = mutableMapOf<String, EditText>()
        val sbSelected = mutableMapOf<String, MutableList<String>>()
        val feedbackViews = mutableMapOf<String, TextView>()

        for ((idx, ex) in exercises.withIndex()) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, "${idx + 1}. ${ex.prompt()}", 15f))

            when (ex.exerciseType) {
                "multiple_choice" -> {
                    val rg = RadioGroup(this)
                    val opts = ex.options()
                    for (oi in opts.indices) {
                        rg.addView(RadioButton(this).apply {
                            id = View.generateViewId()
                            tag = oi
                            text = opts[oi]
                        })
                    }
                    rg.setOnCheckedChangeListener { group, checkedId ->
                        val rb = group.findViewById<RadioButton>(checkedId)
                        mcSelected[ex.exerciseId] = (rb?.tag as? Int) ?: -1
                    }
                    col.addView(rg)
                }
                "fill_in_blank", "translation" -> {
                    val et = EditText(this).apply { hint = "Javobingizni kiriting..." }
                    textInputs[ex.exerciseId] = et
                    col.addView(et)
                }
                "sentence_building" -> {
                    val chosen = mutableListOf<String>()
                    sbSelected[ex.exerciseId] = chosen
                    val builtView = UiHelpers.makeTitle(this, "(So'zlarni ketma-ket bosing)", 14f)
                    val chipGroup = ChipGroup(this)
                    fun refreshChips() {
                        builtView.text = if (chosen.isEmpty()) "(So'zlarni ketma-ket bosing)" else chosen.joinToString(" ")
                        chipGroup.removeAllViews()
                        val remaining = ex.words().toMutableList()
                        for (w in chosen) remaining.remove(w)
                        for (w in remaining) {
                            chipGroup.addView(Chip(this).apply {
                                text = w
                                setOnClickListener {
                                    chosen.add(w)
                                    refreshChips()
                                }
                            })
                        }
                    }
                    refreshChips()
                    col.addView(builtView)
                    col.addView(chipGroup)
                    col.addView(MaterialButton(this).apply {
                        text = "Tozalash"
                        setOnClickListener {
                            chosen.clear()
                            refreshChips()
                        }
                    })
                }
            }
            val fb = UiHelpers.makeBody(this, "", 13f, 1f)
            feedbackViews[ex.exerciseId] = fb
            col.addView(fb)
            card.addView(col)
            stepContainer.addView(card)
        }

        val resultBanner = UiHelpers.makeTitle(this, "", 16f)
        stepContainer.addView(resultBanner)

        fun norm(s: String) = s.trim().lowercase(Locale.US)
            .replace(Regex("\\s+"), " ")
            .replace(Regex("[.?!,]+$"), "")

        stepContainer.addView(MaterialButton(this).apply {
            text = "Javoblarni tekshirish va saqlash"
            setOnClickListener {
                var okCount = 0
                for (ex in exercises) {
                    val ok = when (ex.exerciseType) {
                        "multiple_choice" -> mcSelected[ex.exerciseId] == ex.correctIndex()
                        "sentence_building" -> norm(sbSelected[ex.exerciseId]?.joinToString(" ").orEmpty()) == norm(ex.expectedAnswer())
                        else -> norm(textInputs[ex.exerciseId]?.text?.toString().orEmpty()) == norm(ex.expectedAnswer())
                    }
                    if (ok) okCount++
                    val fb = feedbackViews[ex.exerciseId]
                    if (ok) {
                        fb?.setTextColor(Color.parseColor("#10B981"))
                        fb?.text = "✓ To'g'ri! ${ex.explanationUz()}"
                    } else {
                        fb?.setTextColor(Color.parseColor("#E11D48"))
                        fb?.text = "✗ To'g'ri javob: ${ex.expectedAnswer()}. ${ex.explanationUz()}"
                    }
                }
                val pct = if (exercises.isEmpty()) 100.0 else (okCount * 100.0 / exercises.size)
                progress = db.updateLessonProgress(lessonId, exerciseScorePercent = pct)
                resultBanner.text = "Natijangiz: ${pct.toInt()}% ($okCount/${exercises.size})"
            }
        })
    }

    private fun renderRoleplayAndSummary() {
        stepContainer.addView(UiHelpers.makeTitle(this, "AI Roleplay ssenariylari", 18f))
        stepContainer.addView(UiHelpers.spacer(this, 8))
        for (rp in roleplays) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, rp.scenario, 16f))
            col.addView(UiHelpers.makeBody(this, "Rollar: AI — ${rp.aiRole} | Siz — ${rp.learnerRole}"))
            col.addView(UiHelpers.makeBody(this, "Maqsad: ${rp.goal}"))
            col.addView(UiHelpers.makeBody(this, "Iboralar: ${rp.usefulExpressions.joinToString(", ")}"))
            col.addView(UiHelpers.spacer(this, 6))
            col.addView(MaterialButton(this).apply {
                text = "AI Ustoz bilan roleplay"
                setOnClickListener {
                    startActivity(
                        Intent(this@LessonActivity, AiTutorActivity::class.java)
                            .putExtra("lesson_id", lessonId)
                            .putExtra("roleplay_id", rp.roleplayId)
                    )
                }
            })
            card.addView(col)
            stepContainer.addView(card)
        }

        val sumCard = UiHelpers.makeCard(this)
        val sumCol = UiHelpers.makeCardColumn(this)
        sumCol.addView(UiHelpers.makeTitle(this, "Dars yakuniy takrorlash:", 16f))
        sumCol.addView(UiHelpers.makeBody(this, "Grammatika: ${detail.lessonSummary.optString("main_grammar")}"))
        val checks = detail.lessonSummary.optJSONArray("checklist") ?: JSONArray()
        for (i in 0 until checks.length()) {
            sumCol.addView(UiHelpers.makeBody(this, "✓ ${checks.optString(i)}"))
        }
        sumCard.addView(sumCol)
        stepContainer.addView(sumCard)

        val hwCard = UiHelpers.makeCard(this)
        val hwCol = UiHelpers.makeCardColumn(this)
        hwCol.addView(UiHelpers.makeTitle(this, "Uyga vazifa:", 16f))
        for (i in 0 until detail.homework.length()) {
            val cb = CheckBox(this).apply {
                text = detail.homework.optString(i)
                isChecked = i in progress.homeworkDone
                setOnCheckedChangeListener { _, checked ->
                    val updated = progress.homeworkDone.toMutableList()
                    if (checked && i !in updated) updated.add(i)
                    if (!checked) updated.remove(i)
                    progress = db.updateLessonProgress(lessonId, homeworkDone = updated)
                }
            }
            hwCol.addView(cb)
        }
        hwCard.addView(hwCol)
        stepContainer.addView(hwCard)

        val reqCard = UiHelpers.makeCard(this)
        val reqCol = UiHelpers.makeCardColumn(this)
        reqCol.addView(UiHelpers.makeTitle(this, "Darsni yakunlash shartlari:", 15f))
        reqCol.addView(UiHelpers.makeBody(
            this,
            "• Mashqlar >= 80%: ${progress.exerciseScorePercent.toInt()}%\n" +
                "• Speaking bajarildi: ${if (progress.speakingCompleted) "Ha" else "Yo'q"}\n" +
                "• Writing bajarildi: ${if (progress.writingCompleted) "Ha" else "Yo'q"}"
        ))
        reqCard.addView(reqCol)
        stepContainer.addView(reqCard)
    }

    private fun finishLesson() {
        progress = db.updateLessonProgress(lessonId, markCompletedIfReady = true)
        if (progress.status == "completed") {
            Toast.makeText(this, "Tabriklaymiz! Dars muvaffaqiyatli yakunlandi (+50 XP).", Toast.LENGTH_LONG).show()
            finish()
        } else {
            Toast.makeText(
                this,
                "Yakunlash uchun: Mashq >=80% (${progress.exerciseScorePercent.toInt()}%), Speaking va Writing bajarilishi kerak.",
                Toast.LENGTH_LONG
            ).show()
        }
    }
}
