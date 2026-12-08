package uz.englishlearning.app.ui

import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase
import uz.englishlearning.app.model.VocabularyItem
import uz.englishlearning.app.services.SpeechController
import uz.englishlearning.app.services.SrsEngine
import uz.englishlearning.app.services.SrsRating

class SrsActivity : AppCompatActivity() {
    private lateinit var db: AppDatabase
    private lateinit var speech: SpeechController
    private lateinit var queue: MutableList<VocabularyItem>
    private var idx = 0
    private var revealed = false

    private lateinit var progressBar: ProgressBar
    private lateinit var counterView: TextView
    private lateinit var wordView: TextView
    private lateinit var ipaView: TextView
    private lateinit var meaningView: TextView
    private lateinit var revealBtn: MaterialButton
    private lateinit var ratingRow: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        db = AppDatabase.get(this)
        speech = SpeechController(this).apply { initTts() }
        queue = db.getDueSrsVocabulary(25).toMutableList()

        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val toolbar = MaterialToolbar(this).apply {
            title = "Interval Takrorlash (SRS)"
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@SrsActivity, 16)
            setPadding(p, p, p, p)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }

        progressBar = UiHelpers.makeProgressBar(this, 0, UiHelpers.cefrColor("A1"))
        counterView = UiHelpers.makeBody(this, "", 13f).apply { gravity = Gravity.CENTER }

        val card = UiHelpers.makeCard(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            ).apply {
                topMargin = UiHelpers.dp(this@SrsActivity, 12)
                bottomMargin = UiHelpers.dp(this@SrsActivity, 12)
            }
        }
        val col = UiHelpers.makeCardColumn(this, 24).apply { gravity = Gravity.CENTER }
        wordView = UiHelpers.makeTitle(this, "", 28f).apply { gravity = Gravity.CENTER }
        ipaView = UiHelpers.makeBody(this, "", 15f).apply { gravity = Gravity.CENTER }
        val listenBtn = MaterialButton(this).apply {
            text = "Talaffuzni tinglash"
            setOnClickListener {
                if (idx < queue.size) speech.speakEnglish(queue[idx].en)
            }
        }
        meaningView = UiHelpers.makeBody(this, "", 17f, 1f).apply {
            gravity = Gravity.CENTER
            visibility = View.GONE
        }

        col.addView(wordView)
        col.addView(ipaView)
        col.addView(UiHelpers.spacer(this, 10))
        col.addView(listenBtn)
        col.addView(UiHelpers.spacer(this, 16))
        col.addView(meaningView)
        card.addView(col)

        revealBtn = MaterialButton(this).apply {
            text = "Javobni ko'rsatish"
            setOnClickListener {
                revealed = true
                renderCard()
            }
        }

        ratingRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            visibility = View.GONE
        }
        fun addRateBtn(label: String, colorHex: String, rating: SrsRating) {
            ratingRow.addView(MaterialButton(this).apply {
                text = label
                textSize = 12f
                setBackgroundColor(Color.parseColor(colorHex))
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginEnd = UiHelpers.dp(this@SrsActivity, 4)
                }
                setOnClickListener { rate(rating) }
            })
        }
        addRateBtn("Eslay olmadim", "#E11D48", SrsRating.FORGOT)
        addRateBtn("Biroz qiynaldim", "#F59E0B", SrsRating.HARD)
        addRateBtn("Oson esladim", "#10B981", SrsRating.EASY)

        body.addView(progressBar)
        body.addView(counterView)
        body.addView(card)
        body.addView(revealBtn)
        body.addView(ratingRow)

        root.addView(toolbar)
        root.addView(body)
        setContentView(root)
        renderCard()
    }

    override fun onDestroy() {
        speech.release()
        super.onDestroy()
    }

    private fun rate(rating: SrsRating) {
        if (idx >= queue.size) return
        val item = queue[idx]
        val res = db.recordSrsReview(item, rating)
        if (rating == SrsRating.FORGOT) queue.add(item)
        Toast.makeText(
            this,
            "Keyingi takrorlash: ${SrsEngine.formatIntervalUz(res.intervalMillis)}",
            Toast.LENGTH_SHORT
        ).show()
        idx++
        revealed = false
        renderCard()
    }

    private fun renderCard() {
        if (idx >= queue.size) {
            progressBar.progress = 100
            counterView.text = "Yakunlandi"
            wordView.text = "Ajoyib!"
            ipaView.text = "Barcha rejalashtirilgan so'zlar takrorlandi."
            meaningView.visibility = View.GONE
            revealBtn.text = "Ortga qaytish"
            revealBtn.visibility = View.VISIBLE
            revealBtn.setOnClickListener { finish() }
            ratingRow.visibility = View.GONE
            return
        }
        val item = queue[idx]
        progressBar.progress = ((idx + 1) * 100) / queue.size
        counterView.text = "${idx + 1} / ${queue.size}  (${item.levelCode})"
        wordView.text = item.en
        ipaView.text = "${item.ipa}  •  [${item.pronunciationUz}]"
        meaningView.text = "${item.uz}\n\n${item.exampleEn}\n${item.exampleUz}"
        meaningView.visibility = if (revealed) View.VISIBLE else View.GONE
        revealBtn.visibility = if (revealed) View.GONE else View.VISIBLE
        ratingRow.visibility = if (revealed) View.VISIBLE else View.GONE
    }
}
