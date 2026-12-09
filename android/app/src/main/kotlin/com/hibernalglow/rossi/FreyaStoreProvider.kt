package com.hibernalglow.rossi

import android.content.ContentProvider
import android.content.ContentValues
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.os.Bundle
import org.json.JSONException
import org.json.JSONObject
import java.io.File

/**
 * Freya Android 共享存储：Rossi 持有 prefs / secrets，Venire 通过 call() 读写。
 * 注意：manifest 的 readPermission/writePermission 不作用于 call()，必须在这里手动校验。
 * 数据只经 call() 暴露；query/insert/update/delete 一律不支持。
 */
class FreyaStoreProvider : ContentProvider() {
    companion object {
        const val PERMISSION = "com.hibernalglow.freya.permission.SHARED_STORE"
        private val lock = Any()
    }

    private fun file(name: String) = File(File(context!!.filesDir, "freya"), name)

    private fun read(name: String): JSONObject {
        val f = file(name)
        if (!f.isFile) return JSONObject()
        val text = f.readText()
        return try {
            JSONObject(text)
        } catch (error: JSONException) {
            // 共享偏好被半截写入写坏时，先留现场再按空表继续：两个入口都不该因此起不来。
            runCatching {
                f.copyTo(File("${f.path}.corrupt-${f.lastModified()}"), overwrite = true)
            }
            JSONObject()
        }
    }

    private fun write(name: String, data: JSONObject) {
        val f = file(name)
        f.parentFile?.mkdirs()
        val tmp = File(f.path + ".tmp")
        tmp.writeText(data.toString())
        if (!tmp.renameTo(f)) throw IllegalStateException("rename failed: ${f.path}")
    }

    private fun enforce() {
        // 本进程（Rossi 自身）调用 checkCallingPermission 也会通过：Rossi 声明并持有该权限。
        val ctx = context!!
        if (ctx.checkCallingPermission(PERMISSION) != PackageManager.PERMISSION_GRANTED &&
            android.os.Binder.getCallingUid() != android.os.Process.myUid()
        ) {
            throw SecurityException("caller lacks $PERMISSION")
        }
    }

    override fun onCreate(): Boolean = true

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle {
        enforce()
        val out = Bundle()
        synchronized(lock) {
            when (method) {
                "ping" -> out.putInt("version", 1)
                // prefs：值为 {"t": valueType, "v": value} 的 JSON
                "prefs.getAll" -> out.putString("json", read("prefs.json").toString())
                "prefs.set" -> {
                    val key = arg ?: throw IllegalArgumentException("key required")
                    val entry = JSONObject(extras?.getString("json") ?: throw IllegalArgumentException("json required"))
                    val data = read("prefs.json"); data.put(key, entry); write("prefs.json", data)
                }
                "prefs.remove" -> {
                    val data = read("prefs.json"); data.remove(arg ?: ""); write("prefs.json", data)
                }
                "prefs.removeKeys" -> {
                    val keys = extras?.getStringArrayList("keys") ?: arrayListOf()
                    val data = read("prefs.json"); keys.forEach { data.remove(it) }; write("prefs.json", data)
                }
                "secrets.get" -> {
                    val data = read("secrets.json")
                    if (arg != null && data.has(arg)) out.putString("value", data.getString(arg))
                }
                "secrets.set" -> {
                    val key = arg ?: throw IllegalArgumentException("key required")
                    val value = extras?.getString("value").orEmpty()
                    val data = read("secrets.json")
                    if (value.isEmpty()) data.remove(key) else data.put(key, value)
                    write("secrets.json", data)
                }
                else -> throw IllegalArgumentException("unknown method $method")
            }
        }
        return out
    }

    override fun query(uri: Uri, p: Array<out String>?, s: String?, a: Array<out String>?, o: String?): Cursor? = null
    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw UnsupportedOperationException()
    override fun update(uri: Uri, v: ContentValues?, s: String?, a: Array<out String>?): Int = throw UnsupportedOperationException()
    override fun delete(uri: Uri, s: String?, a: Array<out String>?): Int = throw UnsupportedOperationException()
}
