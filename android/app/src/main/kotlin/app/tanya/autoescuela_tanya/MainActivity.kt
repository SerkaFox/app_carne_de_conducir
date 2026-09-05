package app.tanya.autoescuela_tanya

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "app.tanya.autoescuela/translation"
    private val progressPreferences = "tanya_progress"
    private val progressKey = "progress_json"
    private val studentNameKey = "student_name"
    private var translator: Translator? = null

    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "translate" -> {
                        val text = call.argument<String>("text")?.trim().orEmpty()
                        if (text.isEmpty()) result.success("") else translate(text, result)
                    }
                    "loadProgress" -> {
                        val stored = getSharedPreferences(progressPreferences, MODE_PRIVATE)
                            .getString(progressKey, null)
                        result.success(stored)
                    }
                    "saveProgress" -> {
                        val json = call.argument<String>("json").orEmpty()
                        getSharedPreferences(progressPreferences, MODE_PRIVATE)
                            .edit()
                            .putString(progressKey, json)
                            .apply()
                        result.success(null)
                    }
                    "loadStudentName" -> {
                        val stored = getSharedPreferences(progressPreferences, MODE_PRIVATE)
                            .getString(studentNameKey, "")
                        result.success(stored)
                    }
                    "saveStudentName" -> {
                        val name = call.argument<String>("name").orEmpty()
                        getSharedPreferences(progressPreferences, MODE_PRIVATE)
                            .edit()
                            .putString(studentNameKey, name)
                            .apply()
                        result.success(null)
                    }
                    "getDownloadPath" -> {
                        val dir = getExternalFilesDir(null) ?: filesDir
                        result.success(dir.absolutePath)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("bad_args", "Missing apk path", null)
                        } else {
                            installApk(path, result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun translate(text: String, result: MethodChannel.Result) {
        val activeTranslator = translator ?: Translation.getClient(
            TranslatorOptions.Builder()
                .setSourceLanguage(TranslateLanguage.SPANISH)
                .setTargetLanguage(TranslateLanguage.RUSSIAN)
                .build()
        ).also { translator = it }

        activeTranslator
            .downloadModelIfNeeded(DownloadConditions.Builder().build())
            .continueWithTask { activeTranslator.translate(text) }
            .addOnSuccessListener { result.success(it) }
            .addOnFailureListener { error ->
                result.error("translation_failed", error.localizedMessage, null)
            }
    }

    private fun installApk(path: String, result: MethodChannel.Result) {
        try {
            val file = File(path)
            if (!file.exists()) {
                result.error("file_missing", "APK file not found", null)
                return
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                val settingsIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                    .setData(Uri.parse("package:$packageName"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(settingsIntent)
                result.success("permission_requested")
                return
            }
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(installIntent)
            result.success("install_started")
        } catch (error: Exception) {
            result.error("install_failed", error.localizedMessage, null)
        }
    }

    override fun onDestroy() {
        translator?.close()
        translator = null
        super.onDestroy()
    }
}
