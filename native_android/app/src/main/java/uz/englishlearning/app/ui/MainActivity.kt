package uz.englishlearning.app.ui

import android.content.Intent
import android.os.Bundle
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.appcompat.app.AppCompatActivity
import androidx.fragment.app.Fragment
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.bottomnavigation.BottomNavigationView
import uz.englishlearning.app.R
import uz.englishlearning.app.data.AppDatabase

class MainActivity : AppCompatActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        val db = AppDatabase.get(this)
        UiHelpers.applyThemeMode(db.getProfile().themeMode)

        super.onCreate(savedInstanceState)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.MATCH_PARENT
            )
        }

        val toolbar = MaterialToolbar(this).apply {
            title = "Ingliz Tili A1–C1"
            inflateMenu(R.menu.top_app_menu)
            setOnMenuItemClickListener { item ->
                when (item.itemId) {
                    R.id.action_grammar -> {
                        startActivity(Intent(this@MainActivity, GrammarActivity::class.java))
                        true
                    }
                    R.id.action_profile -> {
                        startActivity(Intent(this@MainActivity, ProfileActivity::class.java))
                        true
                    }
                    else -> false
                }
            }
        }

        val fragmentContainer = FrameLayout(this).apply {
            id = R.id.fragment_container
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }

        val bottomNav = BottomNavigationView(this).apply {
            id = R.id.bottom_nav
            inflateMenu(R.menu.bottom_nav_menu)
            labelVisibilityMode = BottomNavigationView.LABEL_VISIBILITY_LABELED
            setOnItemSelectedListener { item ->
                val frag: Fragment = when (item.itemId) {
                    R.id.nav_home -> DashboardFragment()
                    R.id.nav_levels -> LevelsFragment()
                    R.id.nav_vocab -> VocabularyFragment()
                    R.id.nav_tests -> TestsFragment()
                    R.id.nav_tutor -> AiTutorFragment()
                    else -> DashboardFragment()
                }
                supportFragmentManager.beginTransaction()
                    .replace(R.id.fragment_container, frag)
                    .commit()
                true
            }
        }

        root.addView(toolbar)
        root.addView(fragmentContainer)
        root.addView(bottomNav)
        setContentView(root)

        if (savedInstanceState == null) {
            supportFragmentManager.beginTransaction()
                .replace(R.id.fragment_container, DashboardFragment())
                .commit()
        }
    }
}
