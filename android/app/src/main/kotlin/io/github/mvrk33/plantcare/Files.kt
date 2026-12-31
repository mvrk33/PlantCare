package io.github.mvrk33.plantcare

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Copies a file to a place that the user picks, or takes one from there. Piece
 * by piece, as a backup with photos can be larger than the memory.
 */
class FilesChannel(private val activity: ComponentActivity) {
    private val main = Handler(Looper.getMainLooper())
    private var waiting: MethodChannel.Result? = null
    private var source: File? = null

    private val saving =
        activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
            val from = source
            answer(it, whenBack = false) { place ->
                save(from!!, place)
                true
            }
        }
    private val opening =
        activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
            answer(it, whenBack = null) { place -> open(place) }
        }

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, "plantcare/files").setMethodCallHandler { call, result ->
            if (waiting != null) {
                result.error("busy", null, null)
                return@setMethodCallHandler
            }
            waiting = result
            try {
                when (call.method) {
                    "save" -> {
                        source = File(call.argument<String>("path")!!)
                        saving.launch(
                            Intent(Intent.ACTION_CREATE_DOCUMENT)
                                .addCategory(Intent.CATEGORY_OPENABLE)
                                .setType(call.argument<String>("type")!!)
                                .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name")!!),
                        )
                    }
                    // Any kind, as Android does not know the ending of a backup.
                    "open" -> opening.launch(
                        Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*"),
                    )
                    else -> {
                        waiting = null
                        result.notImplemented()
                    }
                }
            } catch (e: Exception) {
                waiting = null
                result.error("failed", e.javaClass.simpleName, null)
            }
        }
    }

    private fun answer(back: ActivityResult, whenBack: Any?, action: (Uri) -> Any?) {
        val result = waiting ?: return
        val place = back.data?.data
        if (place == null) {
            waiting = null
            return result.success(whenBack)
        }
        worker.execute {
            val outcome = runCatching { action(place) }
            main.post {
                waiting = null
                outcome.fold(
                    { result.success(it) },
                    // The class only. Messages could hold private names.
                    { result.error("failed", it.javaClass.simpleName, null) },
                )
            }
        }
    }

    private fun save(from: File, place: Uri) {
        val resolver = activity.contentResolver
        try {
            val stream = resolver.openOutputStream(place, "wt") ?: throw IOException()
            val copied = stream.use { out -> from.inputStream().use { it.copyTo(out, PIECE) } }
            if (copied != from.length()) throw IOException()
        } catch (e: Exception) {
            // Half a backup must not lie around looking like a whole one.
            runCatching { DocumentsContract.deleteDocument(resolver, place) }
            throw e
        }
    }

    private fun open(place: Uri): String {
        val folder = File(activity.cacheDir, "opened")
        folder.deleteRecursively()
        if (!folder.mkdirs()) throw IOException()
        val copy = File(folder, "backup")
        val stream = activity.contentResolver.openInputStream(place) ?: throw IOException()
        stream.use { input -> copy.outputStream().use { input.copyTo(it, PIECE) } }
        return copy.path
    }

    private companion object {
        const val PIECE = 256 * 1024
        val worker = Executors.newSingleThreadExecutor()
    }
}
