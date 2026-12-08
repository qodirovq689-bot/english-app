package uz.englishlearning.app.ui

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.appcompat.app.AppCompatDelegate
import com.google.android.material.card.MaterialCardView
import uz.englishlearning.app.R

object UiHelpers {
    fun dp(ctx: Context, v: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), ctx.resources.displayMetrics).toInt()

    fun cefrColor(level: String): Int = when (level) {
        "A1" -> Color.parseColor("#10B981")
        "A2" -> Color.parseColor("#0EA5E9")
        "B1" -> Color.parseColor("#6366F1")
        "B2" -> Color.parseColor("#F59E0B")
        "C1" -> Color.parseColor("#E11D48")
        else -> Color.parseColor("#1A56DB")
    }

    fun applyThemeMode(mode: String) {
        val nightMode = when (mode) {
            "light" -> AppCompatDelegate.MODE_NIGHT_NO
            "dark" -> AppCompatDelegate.MODE_NIGHT_YES
            else -> AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM
        }
        AppCompatDelegate.setDefaultNightMode(nightMode)
    }

    fun makeCard(ctx: Context, bgColor: Int? = null): MaterialCardView {
        return MaterialCardView(ctx).apply {
            radius = dp(ctx, 14).toFloat()
            cardElevation = dp(ctx, 1).toFloat()
            strokeWidth = dp(ctx, 1)
            strokeColor = Color.parseColor("#3364748B")
            if (bgColor != null) setCardBackgroundColor(bgColor)
            val lp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
            lp.bottomMargin = dp(ctx, 12)
            layoutParams = lp
        }
    }

    fun makeCardColumn(ctx: Context, padDp: Int = 16): LinearLayout {
        return LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            val p = dp(ctx, padDp)
            setPadding(p, p, p, p)
        }
    }

    fun makeTitle(ctx: Context, text: String, sizeSp: Float = 17f, color: Int? = null): TextView {
        return TextView(ctx).apply {
            this.text = text
            textSize = sizeSp
            setTypeface(null, Typeface.BOLD)
            if (color != null) setTextColor(color)
        }
    }

    fun makeBody(ctx: Context, text: String, sizeSp: Float = 14f, alpha: Float = 0.85f): TextView {
        return TextView(ctx).apply {
            this.text = text
            textSize = sizeSp
            this.alpha = alpha
        }
    }

    fun makeBadge(ctx: Context, text: String, bgColor: Int): TextView {
        return TextView(ctx).apply {
            this.text = text
            textSize = 12f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            val pH = dp(ctx, 10)
            val pV = dp(ctx, 4)
            setPadding(pH, pV, pH, pV)
            background = GradientDrawable().apply {
                setColor(bgColor)
                cornerRadius = dp(ctx, 12).toFloat()
            }
        }
    }

    fun makeProgressBar(ctx: Context, progress: Int, color: Int): ProgressBar {
        return ProgressBar(ctx, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            this.progress = progress.coerceIn(0, 100)
            progressTintList = android.content.res.ColorStateList.valueOf(color)
            val lp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(ctx, 8)
            )
            lp.topMargin = dp(ctx, 6)
            lp.bottomMargin = dp(ctx, 6)
            layoutParams = lp
        }
    }

    fun spacer(ctx: Context, heightDp: Int = 10): View = View(ctx).apply {
        layoutParams = LinearLayout.LayoutParams(1, dp(ctx, heightDp))
    }
}
