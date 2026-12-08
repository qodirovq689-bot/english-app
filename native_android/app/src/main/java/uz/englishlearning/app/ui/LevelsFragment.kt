package uz.englishlearning.app.ui

import android.app.AlertDialog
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

class LevelsFragment : Fragment() {
    private lateinit var listLayout: LinearLayout

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        val ctx = requireContext()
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

    private fun render() {
        val ctx = context ?: return
        val db = AppDatabase.get(ctx)
        val levels = db.getLevels()
        val unlocked = db.getProfile().unlockedLevels
        listLayout.removeAllViews()

        listLayout.addView(MaterialButton(ctx).apply {
            text = "Placement Test orqali darajani aniqlash"
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = UiHelpers.dp(ctx, 12) }
            setOnClickListener {
                startActivity(Intent(ctx, QuizActivity::class.java).putExtra("assessment_id", "PLACEMENT"))
            }
        })

        for (lv in levels) {
            val isUnlocked = lv.levelCode in unlocked
            val color = UiHelpers.cefrColor(lv.levelCode)
            val pct = if (lv.plannedLessons == 0) 0 else (lv.completedLessons * 100 / lv.plannedLessons)

            val card = UiHelpers.makeCard(ctx)
            val col = UiHelpers.makeCardColumn(ctx)

            val topRow = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
            topRow.addView(UiHelpers.makeBadge(ctx, lv.levelCode, color))
            topRow.addView(UiHelpers.spacer(ctx, 1).apply {
                layoutParams = LinearLayout.LayoutParams(UiHelpers.dp(ctx, 10), 1)
            })
            topRow.addView(UiHelpers.makeTitle(ctx, "${lv.nameUz} (${lv.nameEn})", 16f))
            col.addView(topRow)

            col.addView(UiHelpers.spacer(ctx, 6))
            col.addView(UiHelpers.makeBody(
                ctx,
                "${lv.plannedUnits} ta unit • ${lv.completedLessons}/${lv.plannedLessons} dars • ${if (isUnlocked) "Ochiq" else "Qulflangan"}"
            ))
            col.addView(UiHelpers.makeProgressBar(ctx, pct, color))

            val btnRow = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
            btnRow.addView(MaterialButton(ctx).apply {
                text = if (isUnlocked) "Unitlarni ochish" else "Darajani ochish"
                setBackgroundColor(if (isUnlocked) color else Color.GRAY)
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginEnd = UiHelpers.dp(ctx, 6)
                }
                setOnClickListener {
                    if (isUnlocked) {
                        startActivity(
                            Intent(ctx, UnitsActivity::class.java)
                                .putExtra("level_code", lv.levelCode)
                                .putExtra("level_name", "${lv.levelCode} — ${lv.nameUz}")
                        )
                    } else {
                        AlertDialog.Builder(ctx)
                            .setTitle("${lv.levelCode} darajasi qulflangan")
                            .setMessage("Oldingi darajani yakunlang, Placement test topshiring yoki hozir oching.")
                            .setPositiveButton("Baribir ochish") { _, _ ->
                                db.updateProfile(
                                    unlockedLevels = (unlocked + lv.levelCode).distinct(),
                                    currentLevel = lv.levelCode
                                )
                                render()
                            }
                            .setNegativeButton("Bekor qilish", null)
                            .show()
                    }
                }
            })
            btnRow.addView(MaterialButton(ctx).apply {
                text = "Yakuniy test"
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginStart = UiHelpers.dp(ctx, 6)
                }
                setOnClickListener {
                    startActivity(
                        Intent(ctx, QuizActivity::class.java)
                            .putExtra("assessment_id", "${lv.levelCode}_FINAL")
                    )
                }
            })
            col.addView(btnRow)
            card.addView(col)
            listLayout.addView(card)
        }
    }
}
