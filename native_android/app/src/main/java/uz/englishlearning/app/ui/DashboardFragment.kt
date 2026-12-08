package uz.englishlearning.app.ui

import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.ScrollView
import androidx.fragment.app.Fragment
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase
import uz.englishlearning.app.model.DashboardSummary

class DashboardFragment : Fragment() {
    private lateinit var contentLayout: LinearLayout

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        val ctx = requireContext()
        val scroll = ScrollView(ctx)
        contentLayout = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(ctx, 16)
            setPadding(p, p, p, p)
        }
        scroll.addView(contentLayout)
        return scroll
    }

    override fun onResume() {
        super.onResume()
        render()
    }

    private fun render() {
        val ctx = context ?: return
        val db = AppDatabase.get(ctx)
        val dash = db.getDashboardSummary()
        contentLayout.removeAllViews()

        // 1. Hero Welcome Card
        val heroColor = UiHelpers.cefrColor(dash.profile.currentLevel)
        val heroCard = UiHelpers.makeCard(ctx, heroColor)
        val heroCol = UiHelpers.makeCardColumn(ctx, 18)
        heroCol.addView(UiHelpers.makeTitle(ctx, "Salom, ${dash.profile.firstName}!", 22f, Color.WHITE))
        heroCol.addView(UiHelpers.makeBody(
            ctx,
            "Daraja: ${dash.profile.currentLevel}  •  Seriya: ${dash.profile.streakDays} kun  •  ${dash.profile.totalXp} XP",
            14f,
            0.95f
        ).apply { setTextColor(Color.WHITE) })
        heroCol.addView(UiHelpers.spacer(ctx, 10))
        val pct = if (dash.totalLessons == 0) 0 else (dash.completedLessons * 100 / dash.totalLessons)
        heroCol.addView(UiHelpers.makeBody(
            ctx,
            "Umumiy progress: ${dash.completedLessons} / ${dash.totalLessons} dars ($pct%)",
            13f,
            1f
        ).apply { setTextColor(Color.WHITE) })
        heroCol.addView(UiHelpers.makeProgressBar(ctx, pct, Color.WHITE))
        val goalPct = if (dash.profile.dailyGoalMinutes == 0) 0
        else (dash.todayMinutesStudied * 100 / dash.profile.dailyGoalMinutes).coerceIn(0, 100)
        heroCol.addView(UiHelpers.makeBody(
            ctx,
            "Kunlik maqsad: ${dash.todayMinutesStudied} / ${dash.profile.dailyGoalMinutes} daqiqa",
            12f,
            0.9f
        ).apply { setTextColor(Color.WHITE) })
        heroCol.addView(UiHelpers.makeProgressBar(ctx, goalPct, Color.parseColor("#FDE047")))
        heroCard.addView(heroCol)
        contentLayout.addView(heroCard)

        // 2. Quick Stats Row
        val statsRow = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = UiHelpers.dp(ctx, 12) }
        }
        fun addStat(label: String, value: String) {
            val c = UiHelpers.makeCard(ctx).apply {
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginEnd = UiHelpers.dp(ctx, 6)
                }
            }
            val col = UiHelpers.makeCardColumn(ctx, 12)
            col.addView(UiHelpers.makeTitle(ctx, value, 18f))
            col.addView(UiHelpers.makeBody(ctx, label, 12f))
            c.addView(col)
            statsRow.addView(c)
        }
        addStat("Bugun so'z", "${dash.todayWordsLearned}")
        addStat("O'rganilgan", "${dash.learnedWordsCount}")
        addStat("O'rtacha test", "${dash.averageTestScore.toInt()}%")
        contentLayout.addView(statsRow)

        // 3. Last continued lesson
        dash.lastLesson?.let { last ->
            addLessonCard(
                header = "Oxirgi davom ettirilgan dars",
                lessonId = last.lessonId,
                titleUz = last.titleUz,
                titleEn = last.titleEn,
                btnLabel = "Davom ettirish"
            )
        }

        // 4. Recommended next lesson
        dash.recommendedLesson?.let { rec ->
            addLessonCard(
                header = "Keyingi tavsiya etilgan dars",
                lessonId = rec.lessonId,
                titleUz = rec.titleUz,
                titleEn = rec.titleEn,
                btnLabel = "Darsni boshlash"
            )
        }

        // 5. SRS Due card
        val srsCard = UiHelpers.makeCard(ctx)
        val srsCol = UiHelpers.makeCardColumn(ctx)
        srsCol.addView(UiHelpers.makeTitle(
            ctx,
            if (dash.dueReviewCount > 0) "Takrorlash vaqti kelgan so'zlar: ${dash.dueReviewCount} ta"
            else "Interval takrorlash (SRS)",
            16f
        ))
        srsCol.addView(UiHelpers.makeBody(ctx, "So'zlarni Oson / Qiyin / Eslay olmadim bo'yicha takrorlang."))
        srsCol.addView(UiHelpers.spacer(ctx, 8))
        srsCol.addView(MaterialButton(ctx).apply {
            text = "SRS mashqini boshlash"
            setOnClickListener { startActivity(Intent(ctx, SrsActivity::class.java)) }
        })
        srsCard.addView(srsCol)
        contentLayout.addView(srsCard)

        // 6. Placement & Grammar buttons
        val actionsRow = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = UiHelpers.dp(ctx, 12) }
        }
        actionsRow.addView(MaterialButton(ctx).apply {
            text = "Placement Test"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = UiHelpers.dp(ctx, 6)
            }
            setOnClickListener {
                startActivity(Intent(ctx, QuizActivity::class.java).putExtra("assessment_id", "PLACEMENT"))
            }
        })
        actionsRow.addView(MaterialButton(ctx).apply {
            text = "Grammatika (864)"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginStart = UiHelpers.dp(ctx, 6)
            }
            setOnClickListener { startActivity(Intent(ctx, GrammarActivity::class.java)) }
        })
        contentLayout.addView(actionsRow)

        // 7. Weekly activity summary
        val actCard = UiHelpers.makeCard(ctx)
        val actCol = UiHelpers.makeCardColumn(ctx)
        actCol.addView(UiHelpers.makeTitle(ctx, "So'nggi kunlar faolligi", 16f))
        if (dash.recentActivity.isEmpty()) {
            actCol.addView(UiHelpers.makeBody(ctx, "Hali faollik qayd etilmagan. Birinchi darsni boshlang!"))
        } else {
            for (d in dash.recentActivity) {
                actCol.addView(UiHelpers.makeBody(
                    ctx,
                    "${d.activityDate}: ${d.minutesStudied} daq • ${d.wordsLearned} so'z • ${d.xpEarned} XP"
                ))
            }
        }
        actCard.addView(actCol)
        contentLayout.addView(actCard)
    }

    private fun addLessonCard(
        header: String,
        lessonId: String,
        titleUz: String,
        titleEn: String,
        btnLabel: String
    ) {
        val ctx = requireContext()
        val card = UiHelpers.makeCard(ctx)
        val col = UiHelpers.makeCardColumn(ctx)
        col.addView(UiHelpers.makeBody(ctx, header, 12f))
        col.addView(UiHelpers.makeTitle(ctx, "$lessonId: $titleUz", 16f))
        col.addView(UiHelpers.makeBody(ctx, titleEn))
        col.addView(UiHelpers.spacer(ctx, 8))
        col.addView(MaterialButton(ctx).apply {
            text = btnLabel
            setOnClickListener {
                startActivity(Intent(ctx, LessonActivity::class.java).putExtra("lesson_id", lessonId))
            }
        })
        card.addView(col)
        contentLayout.addView(card)
    }
}
