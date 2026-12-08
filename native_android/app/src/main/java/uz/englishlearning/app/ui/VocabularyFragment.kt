package uz.englishlearning.app.ui

import android.content.Intent
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.*
import androidx.fragment.app.Fragment
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase
import uz.englishlearning.app.services.SpeechController
import uz.englishlearning.app.services.SrsRating

class VocabularyFragment : Fragment() {
    private lateinit var db: AppDatabase
    private lateinit var speech: SpeechController
    private lateinit var listLayout: LinearLayout
    private lateinit var topicSpinner: Spinner

    private var levelFilter = "ALL"
    private var topicFilter = "ALL"
    private var statusFilter = "all"
    private var searchQuery = ""

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        val ctx = requireContext()
        db = AppDatabase.get(ctx)
        speech = SpeechController(ctx).apply { initTts() }

        val root = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }
        val topControls = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(ctx, 12)
            setPadding(p, p, p, 0)
        }

        val srsBtn = MaterialButton(ctx).apply {
            text = "SRS Interval Takrorlash"
            setOnClickListener { startActivity(Intent(ctx, SrsActivity::class.java)) }
        }
        topControls.addView(srsBtn)

        val searchInput = EditText(ctx).apply {
            hint = "Inglizcha yoki o'zbekcha so'z qidirish..."
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
                override fun afterTextChanged(s: Editable?) {
                    searchQuery = s?.toString().orEmpty()
                    renderWords()
                }
            })
        }
        topControls.addView(searchInput)

        val levelRow = HorizontalScrollView(ctx)
        val levelChips = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
        for (lv in listOf("ALL", "A1", "A2", "B1", "B2", "C1")) {
            levelChips.addView(MaterialButton(ctx).apply {
                text = if (lv == "ALL") "Barchasi" else lv
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginEnd = UiHelpers.dp(ctx, 6) }
                setOnClickListener {
                    levelFilter = lv
                    reloadTopics()
                    renderWords()
                }
            })
        }
        levelRow.addView(levelChips)
        topControls.addView(levelRow)

        val filterRow = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
        topicSpinner = Spinner(ctx).apply {
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        val statusSpinner = Spinner(ctx).apply {
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            adapter = ArrayAdapter(
                ctx,
                android.R.layout.simple_spinner_dropdown_item,
                listOf("Barcha holatlar", "O'zlashtirilgan", "O'rganilmagan", "Takrorlash kerak")
            )
            onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
                override fun onItemSelected(parent: AdapterView<*>?, view: View?, pos: Int, id: Long) {
                    statusFilter = when (pos) {
                        1 -> "mastered"
                        2 -> "unlearned"
                        3 -> "due"
                        else -> "all"
                    }
                    renderWords()
                }
                override fun onNothingSelected(parent: AdapterView<*>?) {}
            }
        }
        filterRow.addView(topicSpinner)
        filterRow.addView(statusSpinner)
        topControls.addView(filterRow)

        val scroll = ScrollView(ctx).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        listLayout = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(ctx, 12)
            setPadding(p, p, p, p)
        }
        scroll.addView(listLayout)

        root.addView(topControls)
        root.addView(scroll)

        reloadTopics()
        renderWords()
        return root
    }

    override fun onDestroyView() {
        speech.release()
        super.onDestroyView()
    }

    private fun reloadTopics() {
        val ctx = context ?: return
        val topics = listOf("Barcha mavzular") + db.getVocabularyTopics(levelFilter)
        topicSpinner.adapter = ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, topics)
        topicSpinner.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, pos: Int, id: Long) {
                topicFilter = if (pos == 0) "ALL" else topics[pos]
                renderWords()
            }
            override fun onNothingSelected(parent: AdapterView<*>?) {}
        }
    }

    private fun renderWords() {
        val ctx = context ?: return
        val words = db.searchVocabulary(levelFilter, topicFilter, statusFilter, searchQuery, 80)
        listLayout.removeAllViews()
        if (words.isEmpty()) {
            listLayout.addView(UiHelpers.makeBody(ctx, "So'z topilmadi."))
            return
        }
        for (w in words) {
            val card = UiHelpers.makeCard(ctx)
            val col = UiHelpers.makeCardColumn(ctx, 12)
            col.addView(UiHelpers.makeTitle(ctx, "${w.en}  [${w.levelCode}]", 16f))
            col.addView(UiHelpers.makeBody(ctx, "${w.ipa} • [${w.pronunciationUz}] • ${w.topic}", 12f))
            col.addView(UiHelpers.makeTitle(ctx, w.uz, 15f, UiHelpers.cefrColor(w.levelCode)))
            col.addView(UiHelpers.makeBody(ctx, "${w.exampleEn} — ${w.exampleUz}", 13f))
            val btnRow = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
            btnRow.addView(MaterialButton(ctx).apply {
                text = "Tinglash"
                setOnClickListener { speech.speakEnglish(w.en) }
            })
            btnRow.addView(MaterialButton(ctx).apply {
                text = "Takrorladim (${w.masteryScore}%)"
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginStart = UiHelpers.dp(ctx, 8) }
                setOnClickListener {
                    db.recordSrsReview(w, SrsRating.EASY)
                    renderWords()
                }
            })
            col.addView(btnRow)
            card.addView(col)
            listLayout.addView(card)
        }
    }
}
