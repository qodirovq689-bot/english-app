package uz.englishlearning.app.ui

import android.graphics.Color
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.widget.EditText
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import androidx.appcompat.app.AppCompatActivity
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase

class GrammarActivity : AppCompatActivity() {
    private lateinit var db: AppDatabase
    private lateinit var listLayout: LinearLayout
    private var level = "A1"
    private var search = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        db = AppDatabase.get(this)

        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val toolbar = MaterialToolbar(this).apply {
            title = "Grammatika (A1–C1)"
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }
        val top = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@GrammarActivity, 12)
            setPadding(p, p, p, 0)
        }
        top.addView(EditText(this).apply {
            hint = "Grammatika mavzusini qidirish..."
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
                override fun afterTextChanged(s: Editable?) {
                    search = s?.toString().orEmpty()
                    renderTopics()
                }
            })
        })
        val hScroll = HorizontalScrollView(this)
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        for (lv in listOf("A1", "A2", "B1", "B2", "C1", "ALL")) {
            row.addView(MaterialButton(this).apply {
                text = if (lv == "ALL") "Barchasi" else lv
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginEnd = UiHelpers.dp(this@GrammarActivity, 6) }
                setOnClickListener {
                    level = lv
                    renderTopics()
                }
            })
        }
        hScroll.addView(row)
        top.addView(hScroll)

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        listLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@GrammarActivity, 12)
            setPadding(p, p, p, p)
        }
        scroll.addView(listLayout)

        root.addView(toolbar)
        root.addView(top)
        root.addView(scroll)
        setContentView(root)
        renderTopics()
    }

    private fun renderTopics() {
        val topics = db.getGrammarTopics(level, search, 250)
        listLayout.removeAllViews()
        for (g in topics) {
            val card = UiHelpers.makeCard(this)
            val col = UiHelpers.makeCardColumn(this)
            col.addView(UiHelpers.makeTitle(this, "[${g.levelCode}] ${g.pattern}", 16f))
            col.addView(UiHelpers.makeBody(this, g.explanationUz))
            if (g.examples.length() > 0) {
                col.addView(UiHelpers.spacer(this, 6))
                for (i in 0 until g.examples.length()) {
                    val ex = g.examples.optJSONObject(i) ?: continue
                    col.addView(UiHelpers.makeBody(this, "• ${ex.optString("en")} — ${ex.optString("uz")}", 13f))
                }
            }
            if (g.commonMistakes.length() > 0) {
                col.addView(UiHelpers.spacer(this, 6))
                for (i in 0 until g.commonMistakes.length()) {
                    val m = g.commonMistakes.optJSONObject(i) ?: continue
                    col.addView(UiHelpers.makeBody(
                        this,
                        "✗ ${m.optString("incorrect")} → ✓ ${m.optString("correct")}\n${m.optString("note_uz")}",
                        13f
                    ).apply { setTextColor(Color.parseColor("#E11D48")) })
                }
            }
            card.addView(col)
            listLayout.addView(card)
        }
    }
}
