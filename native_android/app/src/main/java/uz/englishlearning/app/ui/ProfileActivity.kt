package uz.englishlearning.app.ui

import android.os.Bundle
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import uz.englishlearning.app.data.AppDatabase
import java.io.File

class ProfileActivity : AppCompatActivity() {
    private var lastBackupFile: File? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val db = AppDatabase.get(this)
        val profile = db.getProfile()

        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val toolbar = MaterialToolbar(this).apply {
            title = "Profil va Sozlamalar"
            setNavigationIcon(android.R.drawable.ic_menu_revert)
            setNavigationOnClickListener { finish() }
        }
        val scroll = ScrollView(this)
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val p = UiHelpers.dp(this@ProfileActivity, 16)
            setPadding(p, p, p, p)
        }

        val nameInput = EditText(this).apply {
            hint = "Ismingiz"
            setText(profile.firstName)
        }
        val levels = listOf("A1", "A2", "B1", "B2", "C1")
        val levelSpinner = Spinner(this).apply {
            adapter = ArrayAdapter(this@ProfileActivity, android.R.layout.simple_spinner_dropdown_item, levels)
            setSelection(levels.indexOf(profile.currentLevel).coerceAtLeast(0))
        }
        val goals = listOf(10, 15, 20, 30, 45, 60)
        val goalSpinner = Spinner(this).apply {
            adapter = ArrayAdapter(
                this@ProfileActivity,
                android.R.layout.simple_spinner_dropdown_item,
                goals.map { "$it daqiqa / kun" }
            )
            setSelection(goals.indexOf(profile.dailyGoalMinutes).coerceAtLeast(1))
        }
        val themes = listOf("system", "light", "dark")
        val themeSpinner = Spinner(this).apply {
            adapter = ArrayAdapter(
                this@ProfileActivity,
                android.R.layout.simple_spinner_dropdown_item,
                listOf("Tizim bo'yicha", "Yorug' rejim", "Qorong'i rejim")
            )
            setSelection(themes.indexOf(profile.themeMode).coerceAtLeast(0))
        }

        col.addView(UiHelpers.makeTitle(this, "Seriya: ${profile.streakDays} kun • ${profile.totalXp} XP", 16f))
        col.addView(UiHelpers.spacer(this, 10))
        col.addView(UiHelpers.makeBody(this, "Ism:"))
        col.addView(nameInput)
        col.addView(UiHelpers.makeBody(this, "Joriy daraja:"))
        col.addView(levelSpinner)
        col.addView(UiHelpers.makeBody(this, "Kunlik maqsad:"))
        col.addView(goalSpinner)
        col.addView(UiHelpers.makeBody(this, "Mavzu (Theme):"))
        col.addView(themeSpinner)
        col.addView(UiHelpers.spacer(this, 12))

        col.addView(MaterialButton(this).apply {
            text = "Sozlamalarni saqlash"
            setOnClickListener {
                val th = themes[themeSpinner.selectedItemPosition]
                db.updateProfile(
                    firstName = nameInput.text.toString(),
                    currentLevel = levels[levelSpinner.selectedItemPosition],
                    dailyGoalMinutes = goals[goalSpinner.selectedItemPosition],
                    themeMode = th
                )
                UiHelpers.applyThemeMode(th)
                Toast.makeText(this@ProfileActivity, "Sozlamalar saqlandi!", Toast.LENGTH_SHORT).show()
            }
        })

        val backupStatus = UiHelpers.makeBody(this, "", 12f)
        col.addView(UiHelpers.spacer(this, 16))
        col.addView(UiHelpers.makeTitle(this, "Zaxira nusxa (JSON):", 16f))
        col.addView(MaterialButton(this).apply {
            text = "Progressni eksport qilish"
            setOnClickListener {
                val f = db.exportBackup()
                lastBackupFile = f
                backupStatus.text = "Saqlandi: ${f.absolutePath}"
            }
        })
        col.addView(MaterialButton(this).apply {
            text = "Oxirgi zaxiradan tiklash"
            setOnClickListener {
                val f = lastBackupFile ?: filesDir.listFiles { file ->
                    file.name.startsWith("english_app_backup_") && file.name.endsWith(".json")
                }?.maxByOrNull { it.lastModified() }
                if (f == null || !f.exists()) {
                    Toast.makeText(this@ProfileActivity, "Avval eksport qiling.", Toast.LENGTH_SHORT).show()
                    return@setOnClickListener
                }
                val cnt = db.importBackup(f.readText(Charsets.UTF_8))
                Toast.makeText(this@ProfileActivity, "$cnt ta yozuv tiklandi!", Toast.LENGTH_SHORT).show()
            }
        })
        col.addView(backupStatus)

        scroll.addView(col)
        root.addView(toolbar)
        root.addView(scroll)
        setContentView(root)
    }
}
