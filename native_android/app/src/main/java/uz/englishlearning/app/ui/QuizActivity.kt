package uz.englishlearning.app.ui

import android.graphics.Color
import android.os.Bundle
import android.os.CountDownTimer
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import com.google.android.material.chip.Chip
import com.google.android.material.chip.ChipGroup
import org.json.JSONArray
import org.json.JSONObject
import uz.englishlearning.app.data.AppDatabase
import uz.englishlearning.app.model.AssessmentItem
import uz.englishlearning.app.model.AssessmentModel
import java.util.Locale

class QuizActivity : AppCompatActivity() {
    private lateinit var db: AppDatabase
    private lateinit var assessment: AssessmentModel
    private lateinit var contentLayout: LinearLayout
    private lateinit var timerView: TextView
    private var timer: CountDownTimer? = null
    private var submitted = false

    private val mcSelected = mutableMapOf<Int, Int>()
    private val textInputs = mutableMapOf<Int, EditText>()
    private val sbSelected = mutableMapOf<Int, MutableList<String>>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        db = AppDatabase.get(this)

        val aid = intent.getStringExtra("assessment_id")
        val dynKind = intent.getStringExtra("dynamic_kind")
        val levelCode = intent.getStringExtra("level_code") ?: "A1"

        val loaded = when {
            aid != null -> db.getAssessment(aid)
            dynKind != null -> db.buildFocusedAssessment(dynKind, levelCode)
            else -> null
        }
        if (loaded == null) {
            Toast.makeText(this, "Test topilmadi.", Toast.LENGTH_SHORT).show()
            finish()
            return
        }
        assessment = loaded

        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val toolbar = MaterialToolbar(this).apply {
            title = assessment.titleUz
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }
        timerView = UiHelpers.makeTitle(this, "", 14f).apply {
            val p = UiHelpers.dp(this@QuizActivity, 10)
            setPadding(p, p, p, p)
        }
        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        contentLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@QuizActivity, 16)
            setPadding(p, p, p, p)
        }
        scroll.addView(contentLayout)

        root.addView(toolbar)
        root.addView(timerView)
        root.addView(scroll)
        setContentView(root)

        renderQuestions()
        startTimer()
    }

    override fun onDestroy() {
        timer?.cancel()
        super.onDestroy()
    }

    private fun startTimer() {
        val totalMs = assessment.durationMinutes * 60_000L
        timer = object : CountDownTimer(totalMs, 1000L) {
            override fun onTick(millisUntilFinished: Long) {
                val secs = (millisUntilFinished / 1000).toInt()
                timerView.text = String.format(Locale.US, "Qolgan vaqt: %02d:%02d", secs / 60, secs % 60)
            }
            override fun onFinish() {
                if (!submitted) submitQuiz()
            }
        }.start()
    }

    private fun renderQuestions() {
        contentLayout.removeAllViews()
        for ((idx, item) in assessment.items.withIndex()) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeBody(this, "Savol ${idx + 1}/${assessment.items.size} ${item.levelTag ?: ""}", 12f))
            col.addView(UiHelpers.makeTitle(this, item.prompt, 15f))

            when (item.type) {
                "multiple_choice" -> {
                    val rg = RadioGroup(this)
                    for (oi in item.options.indices) {
                        rg.addView(RadioButton(this).apply {
                            id = android.view.View.generateViewId()
                            tag = oi
                            text = item.options[oi]
                        })
                    }
                    rg.setOnCheckedChangeListener { group, checkedId ->
                        val rb = group.findViewById<RadioButton>(checkedId)
                        mcSelected[idx] = (rb?.tag as? Int) ?: -1
                    }
                    col.addView(rg)
                }
                "sentence_building" -> {
                    val chosen = mutableListOf<String>()
                    sbSelected[idx] = chosen
                    val preview = UiHelpers.makeTitle(this, "(So'zlarni bosing)", 14f)
                    val group = ChipGroup(this)
                    fun refresh() {
                        preview.text = if (chosen.isEmpty()) "(So'zlarni bosing)" else chosen.joinToString(" ")
                        group.removeAllViews()
                        val rem = item.words.toMutableList()
                        for (w in chosen) rem.remove(w)
                        for (w in rem) {
                            group.addView(Chip(this).apply {
                                text = w
                                setOnClickListener { chosen.add(w); refresh() }
                            })
                        }
                    }
                    refresh()
                    col.addView(preview)
                    col.addView(group)
                }
                else -> {
                    val et = EditText(this).apply { hint = "Javobni kiriting..." }
                    textInputs[idx] = et
                    col.addView(et)
                }
            }
            card.addView(col)
            contentLayout.addView(card)
        }

        contentLayout.addView(MaterialButton(this).apply {
            text = "Testni yakunlash"
            setOnClickListener { submitQuiz() }
        })
    }

    private fun norm(s: String) = s.trim().lowercase(Locale.US)
        .replace(Regex("\\s+"), " ")
        .replace(Regex("[.?!,]+$"), "")

    private fun estimateCefr(items: List<AssessmentItem>, bools: List<Boolean>): String {
        val levels = listOf("A1", "A2", "B1", "B2", "C1")
        val got = mutableMapOf<String, Int>()
        val tot = mutableMapOf<String, Int>()
        for (i in items.indices) {
            val tag = items[i].levelTag ?: continue
            tot[tag] = (tot[tag] ?: 0) + 1
            if (bools[i]) got[tag] = (got[tag] ?: 0) + 1
        }
        var est = "A1"
        for (lv in levels) {
            val t = tot[lv] ?: 0
            val g = got[lv] ?: 0
            if (t > 0 && g.toDouble() / t >= 0.6) est = lv else break
        }
        return est
    }

    private fun submitQuiz() {
        if (submitted) return
        submitted = true
        timer?.cancel()

        var earned = 0
        var total = 0
        val bools = mutableListOf<Boolean>()
        val ansArr = JSONArray()

        for (i in assessment.items.indices) {
            val item = assessment.items[i]
            total += item.points
            var userAns: String
            val ok = when (item.type) {
                "multiple_choice" -> {
                    val c = mcSelected[i]
                    userAns = if (c != null && c in item.options.indices) item.options[c] else "(tanlanmadi)"
                    c == item.correctIndex
                }
                "sentence_building" -> {
                    userAns = sbSelected[i]?.joinToString(" ").orEmpty()
                    norm(userAns) == norm(item.expectedAnswer())
                }
                else -> {
                    userAns = textInputs[i]?.text?.toString().orEmpty()
                    norm(userAns) == norm(item.expectedAnswer())
                }
            }
            if (ok) earned += item.points
            bools.add(ok)
            ansArr.put(
                JSONObject().apply {
                    put("id", item.id)
                    put("prompt", item.prompt)
                    put("userAnswer", userAns)
                    put("expectedAnswer", item.expectedAnswer())
                    put("correct", ok)
                    put("explanation", item.explanationUz)
                }
            )
        }

        val pct = if (total == 0) 100.0 else (earned * 100.0 / total)
        val passThreshold = assessment.passPercent ?: 70
        val passed = pct >= passThreshold
        val est = if (assessment.assessmentType == "placement_test") estimateCefr(assessment.items, bools) else null

        db.saveAssessmentAttempt(
            assessment = assessment,
            scorePoints = earned,
            maxPoints = total,
            percent = pct,
            passed = passed,
            answersJson = ansArr.toString(),
            estimatedLevel = est
        )

        contentLayout.removeAllViews()
        val summaryCard = UiHelpers.makeCard(this)
        val sumCol = UiHelpers.makeCardColumn(this, 18)
        sumCol.addView(UiHelpers.makeTitle(this, "Natija: ${pct.toInt()}% ($earned / $total)", 22f))
        if (est != null) {
            sumCol.addView(UiHelpers.makeTitle(this, "Taxminiy CEFR darajangiz: $est", 17f, UiHelpers.cefrColor(est)))
        }
        sumCol.addView(UiHelpers.makeBody(
            this,
            "Bu natija ilova ichidagi taxminiy o'quv ko'rsatkichidir; rasmiy CEFR sertifikati emas."
        ))
        sumCol.addView(UiHelpers.spacer(this, 10))
        sumCol.addView(MaterialButton(this).apply {
            text = "Tayyor"
            setOnClickListener { finish() }
        })
        summaryCard.addView(sumCol)
        contentLayout.addView(summaryCard)

        for (i in 0 until ansArr.length()) {
            val o = ansArr.getJSONObject(i)
            val ok = o.getBoolean("correct")
            val c = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this, 12)
            col.addView(UiHelpers.makeTitle(
                this,
                if (ok) "✓ To'g'ri" else "✗ Xato",
                14f,
                if (ok) Color.parseColor("#10B981") else Color.parseColor("#E11D48")
            ))
            col.addView(UiHelpers.makeBody(this, o.optString("prompt")))
            col.addView(UiHelpers.makeBody(
                this,
                "Siz: ${o.optString("userAnswer")} | To'g'ri: ${o.optString("expectedAnswer")}\n${o.optString("explanation")}"
            ))
            c.addView(col)
            contentLayout.addView(c)
        }
    }
}
