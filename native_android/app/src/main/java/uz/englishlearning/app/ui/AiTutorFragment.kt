package uz.englishlearning.app.ui

import android.app.AlertDialog
import android.graphics.Color
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import androidx.fragment.app.Fragment
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase
import uz.englishlearning.app.model.AiRoleplay
import uz.englishlearning.app.services.AiTutorEngine
import uz.englishlearning.app.services.SpeechController

class AiTutorFragment : Fragment() {
    private var speech: SpeechController? = null

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        speech = SpeechController(requireContext()).apply { initTts() }
        return AiTutorViewBuilder.create(
            fragment = this,
            speech = speech!!,
            lessonId = null,
            roleplayId = null
        )
    }

    override fun onDestroyView() {
        speech?.release()
        speech = null
        super.onDestroyView()
    }
}

class AiTutorActivity : androidx.appcompat.app.AppCompatActivity() {
    private var speech: SpeechController? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        speech = SpeechController(this).apply { initTts() }
        val lessonId = intent.getStringExtra("lesson_id")
        val roleplayId = intent.getStringExtra("roleplay_id")
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val toolbar = com.google.android.material.appbar.MaterialToolbar(this).apply {
            title = "AI Ustoz — Roleplay"
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }
        root.addView(toolbar)
        root.addView(
            AiTutorViewBuilder.createForActivity(this, speech!!, lessonId, roleplayId).apply {
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    0,
                    1f
                )
            }
        )
        setContentView(root)
    }

    override fun onDestroy() {
        speech?.release()
        speech = null
        super.onDestroy()
    }
}

object AiTutorViewBuilder {
    fun create(fragment: Fragment, speech: SpeechController, lessonId: String?, roleplayId: String?): View =
        build(fragment.requireContext(), speech, lessonId, roleplayId)

    fun createForActivity(ctx: android.content.Context, speech: SpeechController, lessonId: String?, roleplayId: String?): View =
        build(ctx, speech, lessonId, roleplayId)

    private fun build(ctx: android.content.Context, speech: SpeechController, lessonIdArg: String?, roleplayIdArg: String?): View {
        val db = AppDatabase.get(ctx)
        val engine = AiTutorEngine(ctx)
        val profile = db.getProfile()
        val lid = lessonIdArg ?: profile.lastLessonId
        val task = lid?.let { db.getLessonTutorTask(it) }
        val roleplay: AiRoleplay? = if (lid != null && roleplayIdArg != null) {
            db.getLessonRoleplays(lid).firstOrNull { it.roleplayId == roleplayIdArg }
        } else null

        if (db.getChatHistory(roleplay?.roleplayId).isEmpty()) {
            val greet = if (roleplay != null) {
                "Hello! I am your ${roleplay.aiRole} (${roleplay.scenario}). Goal: ${roleplay.goal}."
            } else {
                "Hello ${profile.firstName}! I am your English AI Tutor (${profile.currentLevel}). Write any sentence in English!"
            }
            db.saveChatMessage(
                lid,
                roleplay?.roleplayId,
                "tutor",
                greet,
                if (roleplay != null) "Foydali iboralar: ${roleplay.usefulExpressions.joinToString(", ")}"
                else "Oflayn rejim faol; xohlasangiz API kalit ulashingiz mumkin."
            )
        }

        val root = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }
        val topBar = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            val p = UiHelpers.dp(ctx, 10)
            setPadding(p, p, p, 0)
        }
        topBar.addView(MaterialButton(ctx).apply {
            text = "Zaif tomonlar"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = UiHelpers.dp(ctx, 6)
            }
            setOnClickListener {
                val recs = db.getWeakAreaRecommendations()
                AlertDialog.Builder(ctx)
                    .setTitle("Tavsiya etilgan mashqlar")
                    .setMessage(recs.joinToString("\n\n") { "• $it" })
                    .setPositiveButton("Yopish", null)
                    .show()
            }
        })
        topBar.addView(MaterialButton(ctx).apply {
            text = "API Sozlamalari"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                val box = LinearLayout(ctx).apply {
                    orientation = LinearLayout.VERTICAL
                    val p = UiHelpers.dp(ctx, 16)
                    setPadding(p, p, p, 0)
                }
                val keyEt = EditText(ctx).apply { hint = "API Key (ixtiyoriy)"; setText(engine.getApiKey()) }
                val epEt = EditText(ctx).apply { hint = "Endpoint URL"; setText(engine.getEndpoint()) }
                val modEt = EditText(ctx).apply { hint = "Model"; setText(engine.getModel()) }
                box.addView(keyEt); box.addView(epEt); box.addView(modEt)
                AlertDialog.Builder(ctx)
                    .setTitle("Onlayn AI Tutor API")
                    .setView(box)
                    .setPositiveButton("Saqlash") { _, _ ->
                        engine.saveApiConfig(keyEt.text.toString(), epEt.text.toString(), modEt.text.toString())
                    }
                    .setNegativeButton("Bekor qilish", null)
                    .show()
            }
        })

        val scroll = ScrollView(ctx).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        val chatCol = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(ctx, 12)
            setPadding(p, p, p, p)
        }
        scroll.addView(chatCol)

        fun renderChat() {
            chatCol.removeAllViews()
            for (m in db.getChatHistory(roleplay?.roleplayId)) {
                val isUser = m.sender == "user"
                val c = UiHelpers.makeCard(
                    ctx,
                    if (isUser) UiHelpers.cefrColor("A2") else null
                )
                val col = UiHelpers.makeCardColumn(ctx, 12)
                col.addView(UiHelpers.makeBody(ctx, m.messageText, 14f, 1f).apply {
                    if (isUser) setTextColor(Color.WHITE)
                })
                if (!m.feedbackUz.isNullOrEmpty()) {
                    col.addView(UiHelpers.makeBody(ctx, m.feedbackUz, 12f, 0.8f))
                }
                if (!isUser) {
                    col.addView(MaterialButton(ctx).apply {
                        text = "Tinglash"
                        setOnClickListener { speech.speakEnglish(m.messageText) }
                    })
                }
                c.addView(col)
                chatCol.addView(c)
            }
            scroll.post { scroll.fullScroll(View.FOCUS_DOWN) }
        }

        val inputRow = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            val p = UiHelpers.dp(ctx, 10)
            setPadding(p, p, p, p)
        }
        val msgInput = EditText(ctx).apply {
            hint = "Ingliz tilida yozing..."
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        val sendBtn = MaterialButton(ctx).apply {
            text = "Yuborish"
            setOnClickListener {
                val txt = msgInput.text.toString().trim()
                if (txt.isEmpty()) return@setOnClickListener
                msgInput.setText("")
                db.saveChatMessage(lid, roleplay?.roleplayId, "user", txt)
                renderChat()
                isEnabled = false
                Thread {
                    val reply = engine.generateReply(txt, profile.currentLevel, roleplay, task)
                    db.saveChatMessage(lid, roleplay?.roleplayId, "tutor", reply.englishReply, reply.uzbekFeedback)
                    root.post {
                        isEnabled = true
                        renderChat()
                        speech.speakEnglish(reply.englishReply)
                    }
                }.start()
            }
        }
        inputRow.addView(msgInput)
        inputRow.addView(sendBtn)

        root.addView(topBar)
        root.addView(scroll)
        root.addView(inputRow)
        renderChat()
        return root
    }
}
