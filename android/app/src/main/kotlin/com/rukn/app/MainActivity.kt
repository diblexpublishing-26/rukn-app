package com.rukn.app

import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.speech.tts.TextToSpeech
import android.text.Editable
import android.text.InputType
import android.text.Layout
import android.text.TextWatcher
import android.text.method.ArrowKeyMovementMethod
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import java.util.Locale
import androidx.annotation.NonNull
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.BufferedReader
import java.io.File
import java.io.FileOutputStream
import java.io.InputStreamReader

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.rukn.app/native"
    private var bridgeChannel: MethodChannel? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsPendingText: String? = null
    private var ttsLangStatus = "unknown"

    private fun speakChunks(text: String) {
        val engine = tts ?: return
        val max = 3500
        var i = 0
        engine.stop()
        var n = 0
        while (i < text.length) {
            var end = minOf(i + max, text.length)
            if (end < text.length) {
                val cut = text.lastIndexOfAny(charArrayOf('\n', '.', '،', '؟', '!', ' '), end)
                if (cut > i + 200) end = cut + 1
            }
            engine.speak(text.substring(i, end), TextToSpeech.QUEUE_ADD, null, "rukn_" + (n++))
            i = end
        }
    }

    private fun startSpeaking(text: String, result: MethodChannel.Result) {
        if (tts == null) {
            ttsPendingText = text
            tts = TextToSpeech(this) { status ->
                if (status != TextToSpeech.SUCCESS) {
                    ttsReady = false
                    ttsLangStatus = "engine_error"
                } else {
                    val r = tts!!.setLanguage(Locale("ar"))
                    ttsReady = true
                    ttsLangStatus = if (r == TextToSpeech.LANG_MISSING_DATA || r == TextToSpeech.LANG_NOT_SUPPORTED) "no_arabic" else "ok"
                    val pending = ttsPendingText
                    ttsPendingText = null
                    if (pending != null && ttsLangStatus == "ok") speakChunks(pending)
                }
            }
            result.success("starting")
        } else if (!ttsReady) {
            result.success(ttsLangStatus)
        } else if (ttsLangStatus != "ok") {
            result.success(ttsLangStatus)
        } else {
            speakChunks(text)
            result.success("ok")
        }
    }
    private var initialExternalFile: Map<String, String>? = null
    private val REQUEST_PICK_FOLDER = 9411
    private var pendingFolderResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine
            .platformViewsController
            .registry
            .registerViewFactory(
                "com.rukn.app/native_editor",
                RuknNativeEditorFactory(flutterEngine.dartExecutor.binaryMessenger)
            )
        handleIncomingIntent(intent)

        bridgeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        bridgeChannel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "saveToDownloads" -> {
                    val fileName = call.argument<String>("fileName") ?: "rukn_file.txt"
                    val bytes = call.argument<ByteArray>("bytes")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    if (bytes == null) {
                        result.error("INVALID", "No bytes provided", null)
                    } else {
                        val savedPath = saveFileToDownloads(fileName, bytes, mimeType)
                        result.success(savedPath)
                    }
                }
                "writeExternalFile" -> {
                    val uriStr = call.argument<String>("uri")
                    val text = call.argument<String>("content")
                    if (uriStr == null || text == null) {
                        result.success("error")
                    } else {
                        try {
                            val os = contentResolver.openOutputStream(Uri.parse(uriStr), "wt")
                            if (os == null) {
                                result.success("readonly")
                            } else {
                                os.use { it.write(text.toByteArray(Charsets.UTF_8)) }
                                result.success("ok")
                            }
                        } catch (e: Exception) {
                            result.success("readonly")
                        }
                    }
                }
                "ttsSpeak" -> {
                    val text = call.argument<String>("text") ?: ""
                    if (text.isBlank()) result.success("empty") else startSpeaking(text, result)
                }
                "ttsStop" -> {
                    tts?.stop()
                    result.success("ok")
                }
                "ttsStatus" -> {
                    val speaking = try { tts?.isSpeaking == true } catch (e: Exception) { false }
                    result.success(if (speaking) "speaking" else ttsLangStatus)
                }
                "getInitialExternalFile" -> {
                    result.success(initialExternalFile)
                    initialExternalFile = null
                }
                "pickFolderPath" -> {
                    if (pendingFolderResult != null) {
                        try { pendingFolderResult?.success(null) } catch (_: Exception) {}
                        pendingFolderResult = null
                    }
                    try {
                        pendingFolderResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                            try {
                                putExtra("android.content.extra.SHOW_ADVANCED", true)
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    putExtra(
                                        DocumentsContract.EXTRA_INITIAL_URI,
                                        Uri.parse("content://com.android.externalstorage.documents/document/primary%3A")
                                    )
                                }
                            } catch (_: Exception) {}
                        }
                        startActivityForResult(intent, REQUEST_PICK_FOLDER)
                    } catch (_: Exception) {
                        try {
                            val basicIntent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                                )
                            }
                            startActivityForResult(basicIntent, REQUEST_PICK_FOLDER)
                        } catch (e2: Exception) {
                            pendingFolderResult = null
                            result.error("PICKER_UNAVAILABLE", e2.localizedMessage ?: "تعذر فتح منتقي المجلدات", null)
                        }
                    }
                }
                "getFolderDisplayName" -> {
                    val uriStr = call.argument<String>("uri") ?: ""
                    result.success(resolveTreeDisplayName(uriStr))
                }
                "listFolderTxtFiles" -> {
                    val uriStr = call.argument<String>("uri") ?: ""
                    result.success(listTxtDocumentsInTree(uriStr))
                }
                "writeTreeTextFile" -> {
                    val docUri = call.argument<String>("docUri")
                    val text = call.argument<String>("content")
                    result.success(writeDocUriText(docUri, text))
                }
                "createTreeTextFile" -> {
                    val treeUri = call.argument<String>("treeUri") ?: ""
                    val fileName = call.argument<String>("fileName") ?: "note.txt"
                    val text = call.argument<String>("content") ?: ""
                    result.success(createDocInTree(treeUri, fileName, text))
                }
                "renameTreeTextFile" -> {
                    val docUri = call.argument<String>("docUri") ?: ""
                    val newName = call.argument<String>("newName") ?: "note.txt"
                    result.success(renameDocInTree(docUri, newName))
                }
                "deleteTreeTextFile" -> {
                    val docUri = call.argument<String>("docUri") ?: ""
                    result.success(deleteDocInTree(docUri))
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_PICK_FOLDER) {
            val pending = pendingFolderResult
            pendingFolderResult = null
            if (pending == null) return
            val treeUri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (treeUri != null) {
                try {
                    val rwFlags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    contentResolver.takePersistableUriPermission(treeUri, rwFlags)
                } catch (_: Exception) {
                    try {
                        contentResolver.takePersistableUriPermission(treeUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    } catch (_: Exception) {}
                }
                pending.success(treeUri.toString())
            } else {
                pending.success(null)
            }
        }
    }

    private fun resolveTreeDisplayName(treeUriStr: String): String {
        return try {
            val treeUri = Uri.parse(treeUriStr)
            val docId = DocumentsContract.getTreeDocumentId(treeUri)
            val parts = docId.split(":")
            val tail = if (parts.size > 1) parts[1] else docId
            val seg = tail.trimEnd('/').substringAfterLast('/')
            if (seg.isNotBlank()) seg else "مجلد خارجي"
        } catch (_: Exception) {
            "مجلد خارجي"
        }
    }

    private fun listTxtDocumentsInTree(treeUriStr: String): List<Map<String, Any>> {
        val out = mutableListOf<Map<String, Any>>()
        try {
            val treeUri = Uri.parse(treeUriStr)
            val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
            val projection = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_MIME_TYPE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED
            )
            contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                val nameCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                val mimeCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)
                val modCol = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
                while (cursor.moveToNext()) {
                    val docId = cursor.getString(idCol) ?: continue
                    val name = cursor.getString(nameCol) ?: continue
                    val mime = cursor.getString(mimeCol) ?: ""
                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) continue
                    if (!name.lowercase(Locale.ROOT).endsWith(".txt")) continue
                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    val text = try {
                        contentResolver.openInputStream(docUri)?.use { inp ->
                            inp.readBytes().toString(Charsets.UTF_8)
                        } ?: ""
                    } catch (_: Exception) { "" }
                    val title = name.substring(0, name.length - 4)
                    val modifiedMs = try { cursor.getLong(modCol) } catch (_: Exception) { System.currentTimeMillis() }
                    out.add(
                        mapOf(
                            "docUri" to docUri.toString(),
                            "title" to title,
                            "fileName" to name,
                            "content" to text,
                            "modifiedMs" to modifiedMs
                        )
                    )
                }
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
        return out
    }

    private fun writeDocUriText(docUriStr: String?, text: String?): String {
        if (docUriStr.isNullOrBlank() || text == null) return "error"
        return try {
            val uri = Uri.parse(docUriStr)
            val os = contentResolver.openOutputStream(uri, "wt") ?: return "readonly"
            os.use { it.write(text.toByteArray(Charsets.UTF_8)) }
            "ok"
        } catch (_: Exception) {
            "readonly"
        }
    }

    private fun createDocInTree(treeUriStr: String, fileName: String, text: String): Map<String, String>? {
        return try {
            val treeUri = Uri.parse(treeUriStr)
            val parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
            val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
            val createdUri = DocumentsContract.createDocument(contentResolver, parentDocUri, "text/plain", fileName)
                ?: return null
            if (text.isNotEmpty()) {
                contentResolver.openOutputStream(createdUri, "wt")?.use {
                    it.write(text.toByteArray(Charsets.UTF_8))
                }
            }
            mapOf("docUri" to createdUri.toString())
        } catch (_: Exception) {
            null
        }
    }

    private fun renameDocInTree(docUriStr: String, newName: String): String? {
        return try {
            val renamed = DocumentsContract.renameDocument(contentResolver, Uri.parse(docUriStr), newName)
            renamed?.toString()
        } catch (_: Exception) {
            null
        }
    }

    private fun deleteDocInTree(docUriStr: String): Boolean {
        return try {
            DocumentsContract.deleteDocument(contentResolver, Uri.parse(docUriStr))
        } catch (_: Exception) {
            false
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIncomingIntent(intent)
        val pending = initialExternalFile
        if (pending != null) {
            bridgeChannel?.invokeMethod("externalFileOpened", pending)
            initialExternalFile = null
        }
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent?.action == Intent.ACTION_VIEW && intent.data != null) {
            val uri = intent.data!!
            try {
                val title = queryFileName(uri) ?: "ملف_خارجي"
                val inputStream = contentResolver.openInputStream(uri)
                val rawBytes = inputStream!!.use { it.readBytes() }
                val decoder = Charsets.UTF_8.newDecoder()
                    .onMalformedInput(java.nio.charset.CodingErrorAction.REPORT)
                    .onUnmappableCharacter(java.nio.charset.CodingErrorAction.REPORT)
                val content = decoder.decode(java.nio.ByteBuffer.wrap(rawBytes)).toString()
                initialExternalFile = mapOf("title" to title, "content" to content, "uri" to uri.toString())
            } catch (e: java.nio.charset.CharacterCodingException) {
                initialExternalFile = mapOf("error" to "الملف ليس بترميز UTF-8، لم يُفتح حتى لا يتلف عند الحفظ")
            } catch (e: Exception) {
                e.printStackTrace()
                initialExternalFile = mapOf("error" to "تعذر قراءة الملف من مكانه الأصلي")
            }
        }
    }

    private fun queryFileName(uri: Uri): String? {
        var name: String? = null
        contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) name = cursor.getString(idx)
            }
        }
        return name?.replace(".txt", "", ignoreCase = true)
    }

    private fun saveFileToDownloads(fileName: String, bytes: ByteArray, mimeType: String): String {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val resolver = contentResolver
                val contentValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                    put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Rukn")
                }
                val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                if (uri != null) {
                    resolver.openOutputStream(uri)?.use { it.write(bytes) }
                    "Downloads/Rukn/$fileName"
                } else {
                    ""
                }
            } else {
                val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Rukn")
                if (!dir.exists()) dir.mkdirs()
                val file = File(dir, fileName)
                FileOutputStream(file).use { it.write(bytes) }
                file.absolutePath
            }
        } catch (e: Exception) {
            e.printStackTrace()
            ""
        }
    }
}

class SelectionAwareEditText(context: Context) : EditText(context) {
    var selectionChangedCallback: ((Int, Int) -> Unit)? = null

    override fun onSelectionChanged(selStart: Int, selEnd: Int) {
        super.onSelectionChanged(selStart, selEnd)
        selectionChangedCallback?.invoke(selStart, selEnd)
    }
}

class RuknNativeEditorFactory(
    private val messenger: BinaryMessenger
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = args as? Map<*, *>
        return RuknNativeEditorView(context, messenger, viewId, params)
    }
}

class RuknNativeEditorView(
    private val context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    initialParams: Map<*, *>?
) : PlatformView {
    private val channel = MethodChannel(messenger, "com.rukn.app/native_editor_$viewId")
    private val editText = SelectionAwareEditText(context)
    private var suppressCallbacks = false

    init {
        val density = context.resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        editText.layoutParams = ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT
        )
        editText.background = null
        editText.gravity = Gravity.TOP or Gravity.RIGHT
        editText.textDirection = View.TEXT_DIRECTION_RTL
        editText.textAlignment = View.TEXT_ALIGNMENT_GRAVITY
        editText.inputType = InputType.TYPE_CLASS_TEXT or
            InputType.TYPE_TEXT_FLAG_MULTI_LINE or
            InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
        editText.isVerticalScrollBarEnabled = true
        editText.isHorizontalScrollBarEnabled = false
        editText.movementMethod = ArrowKeyMovementMethod.getInstance()
        editText.setPadding(dp(20), dp(10), dp(18), dp(72))

        applyStyle(initialParams)
        val initialText = (initialParams?.get("text") as? String) ?: ""
        suppressCallbacks = true
        editText.setText(initialText)
        val initBase = ((initialParams?.get("base") as? Number)?.toInt() ?: initialText.length)
            .coerceIn(0, initialText.length)
        val initExtent = ((initialParams?.get("extent") as? Number)?.toInt() ?: initBase)
            .coerceIn(0, initialText.length)
        editText.setSelection(initBase, initExtent)
        suppressCallbacks = false

        editText.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
            override fun afterTextChanged(s: Editable?) {
                if (suppressCallbacks) return
                channel.invokeMethod(
                    "onChanged",
                    mapOf(
                        "text" to (s?.toString() ?: ""),
                        "base" to editText.selectionStart,
                        "extent" to editText.selectionEnd
                    )
                )
            }
        })

        editText.selectionChangedCallback = { selStart, selEnd ->
            if (!suppressCallbacks) {
                channel.invokeMethod(
                    "onSelection",
                    mapOf("base" to selStart, "extent" to selEnd)
                )
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setValue" -> {
                    val newText = call.argument<String>("text") ?: ""
                    val reqBase = call.argument<Int>("base") ?: newText.length
                    val reqExtent = call.argument<Int>("extent") ?: reqBase
                    suppressCallbacks = true
                    try {
                        if (editText.text?.toString() != newText) {
                            editText.setText(newText)
                        }
                        val len = editText.text?.length ?: 0
                        val b = reqBase.coerceIn(0, len)
                        val e = reqExtent.coerceIn(0, len)
                        if (editText.selectionStart != b || editText.selectionEnd != e) {
                            editText.setSelection(b, e)
                        }
                    } finally {
                        suppressCallbacks = false
                    }
                    result.success(null)
                }
                "setStyle" -> {
                    applyStyle(call.arguments as? Map<*, *>)
                    result.success(null)
                }
                "requestFocus" -> {
                    editText.requestFocus()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun applyStyle(params: Map<*, *>?) {
        if (params == null) return
        val fontSize = (params["fontSize"] as? Number)?.toFloat() ?: 18f
        editText.setTextSize(TypedValue.COMPLEX_UNIT_DIP, fontSize)

        val textColor = (params["textColor"] as? Number)?.toInt() ?: Color.BLACK
        editText.setTextColor(textColor)

        val hintColor = (params["hintColor"] as? Number)?.toInt() ?: Color.GRAY
        editText.setHintTextColor(hintColor)

        val selColor = (params["selectionColor"] as? Number)?.toInt() ?: 0x44172B4D
        editText.highlightColor = selColor

        val hintText = params["hintText"] as? String
        if (hintText != null) {
            editText.hint = hintText
        }

        val family = (params["fontFamily"] as? String) ?: "Tajawal"
        val assetPath = when (family) {
            "SegoeUICompat" -> "assets/fonts/SegoeUICompat-Regular.ttf"
            "ArialCompat" -> "assets/fonts/ArialCompat-Regular.ttf"
            "DroidArabicNaskh" -> "assets/fonts/DroidNaskh-Regular.ttf"
            "DroidArabicKufi" -> "assets/fonts/DroidKufi-Regular.ttf"
            else -> "assets/fonts/Tajawal-Regular.ttf"
        }
        try {
            val lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(assetPath)
            editText.typeface = Typeface.createFromAsset(context.assets, lookupKey)
        } catch (_: Exception) {
            editText.typeface = Typeface.DEFAULT
        }

        val variant = (params["variant"] as? String) ?: "hybrid"
        if (variant == "tlhc") {
            editText.includeFontPadding = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                editText.breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                editText.hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
            }
            editText.setLineSpacing(0f, 1.42f)
        } else {
            editText.includeFontPadding = true
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                editText.breakStrategy = Layout.BREAK_STRATEGY_HIGH_QUALITY
            }
            editText.setLineSpacing(0f, 1.48f)
        }
    }

    override fun getView(): View = editText

    override fun dispose() {
        editText.selectionChangedCallback = null
        channel.setMethodCallHandler(null)
    }
}
