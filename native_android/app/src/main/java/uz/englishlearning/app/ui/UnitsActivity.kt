package uz.englishlearning.app.ui

import android.content.Intent
import android.os.Bundle
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase

class UnitsActivity : AppCompatActivity() {
    private lateinit var listLayout: LinearLayout
    private lateinit var levelCode: String

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        levelCode = intent.getStringExtra("level_code") ?: "A1"
        val title = intent.getStringExtra("level_name") ?: levelCode

        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val toolbar = MaterialToolbar(this).apply {
            this.title = title
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }
        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        listLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@UnitsActivity, 16)
            setPadding(p, p, p, p)
        }
        scroll.addView(listLayout)
        root.addView(toolbar)
        root.addView(scroll)
        setContentView(root)
    }

    override fun onResume() {
        super.onResume()
        render()
    }

    private fun render() {
        val db = AppDatabase.get(this)
        val units = db.getUnitsByLevel(levelCode)
        val color = UiHelpers.cefrColor(levelCode)
        listLayout.removeAllViews()

        for (u in units) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, "${u.unitNumber}-bo'lim. ${u.titleUz}", 16f))
            col.addView(UiHelpers.makeBody(this, "${u.titleEn} • ${u.grammarFocus}"))
            val pct = if (u.plannedLessons == 0) 0 else (u.completedLessons * 100 / u.plannedLessons)
            col.addView(UiHelpers.makeProgressBar(this, pct, color))
            col.addView(UiHelpers.makeBody(this, "${u.completedLessons}/${u.plannedLessons} dars tugallandi", 12f))

            val lessons = db.getLessonsByUnit(u.unitId)
            for (i in lessons.indices) {
                val l = lessons[i]
                val prevDone = i == 0 || lessons[i - 1].status == "completed"
                val unlocked = prevDone || l.status != "not_started"
                val iconMark = when {
                    l.status == "completed" -> "✓"
                    unlocked -> "▶"
                    else -> "🔒"
                }
                col.addView(MaterialButton(this).apply {
                    text = "$iconMark ${l.lessonNumber}-dars: ${l.titleUz}"
                    isAllCaps = false
                    layoutParams = LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.MATCH_PARENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply { topMargin = UiHelpers.dp(this@UnitsActivity, 4) }
                    setOnClickListener {
                        if (!unlocked) {
                            Toast.makeText(
                                this@UnitsActivity,
                                "Avval oldingi darsni yakunlang.",
                                Toast.LENGTH_SHORT
                            ).show()
                        } else {
                            startActivity(
                                Intent(this@UnitsActivity, LessonActivity::class.java)
                                    .putExtra("lesson_id", l.lessonId)
                            )
                        }
                    }
                })
            }

            col.addView(MaterialButton(this).apply {
                text = "${u.unitNumber}-bo'lim yakuniy testi"
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { topMargin = UiHelpers.dp(this@UnitsActivity, 8) }
                setOnClickListener {
                    startActivity(
                        Intent(this@UnitsActivity, QuizActivity::class.java)
                            .putExtra("assessment_id", "${u.unitId}_QUIZ")
                    )
                }
            })

            card.addView(col)
            listLayout.addView(card)
        }
    }
}
