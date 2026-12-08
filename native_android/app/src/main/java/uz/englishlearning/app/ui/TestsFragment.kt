package uz.englishlearning.app.ui

import android.app.AlertDialog
import android.content.Intent
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import androidx.fragment.app.Fragment
import com.google.android.material.button.MaterialButton
import org.json.JSONArray
import uz.englishlearning.app.data.AppDatabase

class TestsFragment : Fragment() {
    private lateinit var listLayout: LinearLayout
    private var selectedLevel = "A1"

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        val ctx = requireContext()
        selectedLevel = AppDatabase.get(ctx).getProfile().currentLevel
        val scroll = ScrollView(ctx)
        listLayout = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(ctx, 16)
            setPadding(p, p, p, p)
        }
        scroll.addView(listLayout)
        return scroll
    }

    override fun onResume() {
        super.onResume()
        render()
    }

    private fun startTest(assessmentId: String? = null, dynamicKind: String? = null) {
        val ctx = context ?: return
        val intent = Intent(ctx, QuizActivity::class.java)
        if (assessmentId != null) intent.putExtra("assessment_id", assessmentId)
        if (dynamicKind != null) {
            intent.putExtra("dynamic_kind", dynamicKind)
            intent.putExtra("level_code", selectedLevel)
        }
        startActivity(intent)
    }

    private fun render() {
        val ctx = context ?: return
        val db = AppDatabase.get(ctx)
        listLayout.removeAllViews()

        val placeCard = UiHelpers.makeCard(ctx)
        val placeCol = UiHelpers.makeCardColumn(ctx)
        placeCol.addView(UiHelpers.makeTitle(ctx, "Placement Test (Darajani aniqlash)", 17f))
        placeCol.addView(UiHelpers.makeBody(ctx, "A1–C1 oralig'idagi taxminiy bilimingizni aniqlaydi (40 savol)."))
        placeCol.addView(UiHelpers.spacer(ctx, 8))
        placeCol.addView(MaterialButton(ctx).apply {
            text = "Placement Testni boshlash"
            setOnClickListener { startTest(assessmentId = "PLACEMENT") }
        })
        placeCard.addView(placeCol)
        listLayout.addView(placeCard)

        listLayout.addView(UiHelpers.makeTitle(ctx, "Daraja tanlang:", 15f))
        val hScroll = HorizontalScrollView(ctx)
        val lvRow = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
        for (lv in listOf("A1", "A2", "B1", "B2", "C1")) {
            lvRow.addView(MaterialButton(ctx).apply {
                text = lv
                setBackgroundColor(
                    if (selectedLevel == lv) UiHelpers.cefrColor(lv)
                    else android.graphics.Color.parseColor("#64748B")
                )
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginEnd = UiHelpers.dp(ctx, 6) }
                setOnClickListener {
                    selectedLevel = lv
                    render()
                }
            })
        }
        hScroll.addView(lvRow)
        listLayout.addView(hScroll)
        listLayout.addView(UiHelpers.spacer(ctx, 10))

        val types = listOf(
            Triple("$selectedLevel Yakuniy test", "${selectedLevel}_FINAL", null),
            Triple("Lug'at testi ($selectedLevel)", null, "vocabulary"),
            Triple("Grammatika testi ($selectedLevel)", null, "grammar"),
            Triple("Listening testi ($selectedLevel)", null, "listening"),
            Triple("Reading testi ($selectedLevel)", null, "reading"),
            Triple("Umumiy bilim testi ($selectedLevel)", null, "general")
        )
        for ((label, aid, kind) in types) {
            listLayout.addView(MaterialButton(ctx).apply {
                text = label
                isAllCaps = false
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { bottomMargin = UiHelpers.dp(ctx, 6) }
                setOnClickListener { startTest(aid, kind) }
            })
        }

        val unitQuizzes = db.getAssessmentsByType("unit_quiz").filter { it.levelCode == selectedLevel }
        val unitCard = UiHelpers.makeCard(ctx)
        val unitCol = UiHelpers.makeCardColumn(ctx)
        unitCol.addView(UiHelpers.makeTitle(ctx, "$selectedLevel bo'lim testlari (${unitQuizzes.size} ta)", 15f))
        for (q in unitQuizzes) {
            unitCol.addView(MaterialButton(ctx).apply {
                text = "${q.titleUz} (${q.items.size} savol)"
                isAllCaps = false
                setOnClickListener { startTest(assessmentId = q.assessmentId) }
            })
        }
        unitCard.addView(unitCol)
        listLayout.addView(unitCard)

        val history = db.getAssessmentAttempts(15)
        listLayout.addView(UiHelpers.makeTitle(ctx, "So'nggi test natijalari:", 16f))
        if (history.isEmpty()) {
            listLayout.addView(UiHelpers.makeBody(ctx, "Hali test topshirilmagan."))
        } else {
            for (h in history) {
                val c = UiHelpers.makeCard(ctx)
                val col = UiHelpers.makeCardColumn(ctx, 12)
                col.addView(UiHelpers.makeTitle(
                    ctx,
                    "${h.assessmentId} — ${h.percent.toInt()}% (${h.scorePoints}/${h.maxPoints})",
                    15f
                ))
                col.addView(UiHelpers.makeBody(
                    ctx,
                    (if (h.estimatedLevel != null) "Taxminiy daraja: ${h.estimatedLevel} • " else "") +
                        h.attemptedAtUtc.substringBefore("T")
                ))
                col.addView(MaterialButton(ctx).apply {
                    text = "Xatolar va javoblar tahlili"
                    setOnClickListener {
                        val arr = try { JSONArray(h.answersJson) } catch (_: Exception) { JSONArray() }
                        val sb = StringBuilder()
                        for (i in 0 until arr.length()) {
                            val o = arr.optJSONObject(i) ?: continue
                            val mark = if (o.optBoolean("correct")) "✓" else "✗"
                            sb.append("$mark ${o.optString("prompt")}\n")
                            sb.append("Siz: ${o.optString("userAnswer")} | To'g'ri: ${o.optString("expectedAnswer")}\n\n")
                        }
                        AlertDialog.Builder(ctx)
                            .setTitle("Test tahlili")
                            .setMessage(sb.toString().ifEmpty { "Ma'lumot yo'q" })
                            .setPositiveButton("Yopish", null)
                            .show()
                    }
                })
                c.addView(col)
                listLayout.addView(c)
            }
        }
        listLayout.addView(UiHelpers.makeBody(
            ctx,
            "Eslatma: Barcha CEFR test natijalari ilova ichidagi taxminiy o'quv ko'rsatkichidir; rasmiy CEFR sertifikati emas.",
            12f
        ))
    }
}
