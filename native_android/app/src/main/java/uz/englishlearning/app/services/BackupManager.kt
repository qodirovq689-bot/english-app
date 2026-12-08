package uz.englishlearning.app.services

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

object BackupManager {
    private val tables = listOf(
        "user_profile",
        "lesson_progress",
        "writing_submissions",
        "vocabulary_srs",
        "assessment_attempts",
        "daily_activity"
    )

    fun exportToJsonFile(context: Context, db: SQLiteDatabase): File {
        val root = JSONObject()
        root.put("backup_version", "1.0")
        root.put("exported_utc", SrsEngine.toIsoUtc(System.currentTimeMillis()))

        for (table in tables) {
            val arr = JSONArray()
            db.rawQuery("SELECT * FROM $table", null).use { c ->
                val cols = c.columnNames
                while (c.moveToNext()) {
                    val row = JSONObject()
                    for (i in cols.indices) {
                        when (c.getType(i)) {
                            android.database.Cursor.FIELD_TYPE_INTEGER -> row.put(cols[i], c.getLong(i))
                            android.database.Cursor.FIELD_TYPE_FLOAT -> row.put(cols[i], c.getDouble(i))
                            android.database.Cursor.FIELD_TYPE_STRING -> row.put(cols[i], c.getString(i))
                            else -> row.put(cols[i], JSONObject.NULL)
                        }
                    }
                    arr.put(row)
                }
            }
            root.put(table, arr)
        }

        val outFile = File(
            context.filesDir,
            "english_app_backup_${System.currentTimeMillis()}.json"
        )
        outFile.writeText(root.toString(2), Charsets.UTF_8)
        return outFile
    }

    fun importFromJson(db: SQLiteDatabase, jsonString: String): Int {
        val root = JSONObject(jsonString)
        var restored = 0
        db.beginTransaction()
        try {
            for (table in tables) {
                val arr = root.optJSONArray(table) ?: continue
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    val cv = ContentValues()
                    val keys = obj.keys()
                    while (keys.hasNext()) {
                        val k = keys.next()
                        if (table == "assessment_attempts" && k == "attempt_id") continue
                        val v = obj.get(k)
                        when (v) {
                            JSONObject.NULL -> cv.putNull(k)
                            is Int -> cv.put(k, v)
                            is Long -> cv.put(k, v)
                            is Double -> cv.put(k, v)
                            is Boolean -> cv.put(k, if (v) 1 else 0)
                            else -> cv.put(k, v.toString())
                        }
                    }
                    if (table == "assessment_attempts") {
                        db.insert(table, null, cv)
                    } else {
                        db.insertWithOnConflict(table, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
                    }
                    restored++
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return restored
    }
}
