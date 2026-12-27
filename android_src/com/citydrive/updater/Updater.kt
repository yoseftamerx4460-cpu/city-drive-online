package com.citydrive.updater

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.os.Build
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.io.File

/**
 * Installs an APK the game has already downloaded.
 *
 * Android will not install silently without this path: a plain file:// intent is
 * refused since Android 7, and a content:// intent needs a FileProvider declared
 * in the manifest. Writing the bytes straight into a PackageInstaller session
 * avoids both, and it is also what allows the no-dialog path on Android 12+ when
 * the user has granted "install unknown apps" and the session asks for no user
 * action.
 *
 * GDScript side:
 *   var u = Engine.get_singleton("Updater")
 *   u.canInstall()          -> true when the unknown-sources grant is in place
 *   u.install("/path.apk")  -> "started", or a short reason
 *   u.connect("install_result", ...)  -> (status: int, message: String)
 */
class Updater(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val ACTION = "com.citydrive.updater.RESULT"
    }

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null) return
            val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, -1)
            val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
            emitSignal("install_result", status, message)
        }
    }

    override fun getPluginName(): String = "Updater"

    override fun getPluginSignals(): Set<SignalInfo> =
        setOf(SignalInfo("install_result", Int::class.javaObjectType, String::class.java))

    override fun onGodotSetupCompleted() {
        try {
            val ctx = activity ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                ctx.registerReceiver(receiver, IntentFilter(ACTION), Context.RECEIVER_NOT_EXPORTED)
            } else {
                @Suppress("UnspecifiedRegisterReceiverFlag")
                ctx.registerReceiver(receiver, IntentFilter(ACTION))
            }
        } catch (e: Exception) {
            // a receiver that will not register is not fatal: install() still
            // commits, the result signal is just lost
        }
    }

    /** True when this app is allowed to install packages on this device. */
    @UsedByGodot
    fun canInstall(): Boolean {
        val ctx = activity ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            ctx.packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    /** Open the system screen where he grants "install unknown apps" for this app. */
    @UsedByGodot
    fun openInstallSettings() {
        val ctx = activity ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val i = Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                i.data = android.net.Uri.parse("package:" + ctx.packageName)
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                ctx.startActivity(i)
            } catch (e: Exception) {
            }
        }
    }

    /** Commit an install session for the APK at this path. */
    @UsedByGodot
    fun install(apkPath: String): String {
        val ctx = activity ?: return "no-activity"
        val file = File(apkPath)
        if (!file.isFile) return "missing-file"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !ctx.packageManager.canRequestPackageInstalls()) {
            return "no-permission"
        }
        return try {
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
            val installer = ctx.packageManager.packageInstaller
            val sessionId = installer.createSession(params)
            val session = installer.openSession(sessionId)
            file.inputStream().use { input ->
                session.openWrite("citydrive.apk", 0, file.length()).use { out ->
                    input.copyTo(out)
                    session.fsync(out)
                }
            }
            val intent = Intent(ACTION).setPackage(ctx.packageName)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
            val pending = PendingIntent.getBroadcast(ctx, sessionId, intent, flags)
            session.commit(pending.intentSender)
            session.close()
            "started"
        } catch (e: Exception) {
            "error:" + (e.message ?: e.javaClass.simpleName)
        }
    }
}
