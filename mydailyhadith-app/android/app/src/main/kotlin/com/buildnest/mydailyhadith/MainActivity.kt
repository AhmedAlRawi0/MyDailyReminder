package com.buildnest.mydailyhadith

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.mutableStateOf
import com.buildnest.mydailyhadith.daily.DailyJobs
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.ui.Root
import java.time.LocalDate

internal data class OpenHadith(val id: Int, val request: Long = System.nanoTime())

class MainActivity : ComponentActivity() {
    private val open = mutableStateOf<OpenHadith?>(null)
    private val date = mutableStateOf(LocalDate.now())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (savedInstanceState == null) readIntent(intent)
        val repository = AppRepository.get(this)
        setContent {
            Root(repository, date.value, open.value) {
                if (open.value == it) open.value = null
            }
        }
    }

    override fun onResume() {
        super.onResume()
        date.value = LocalDate.now()
        DailyJobs.refresh(this)
        DailyJobs.ensureReminder(this, AppRepository.get(this).settings.value)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        readIntent(intent)
    }

    private fun readIntent(intent: Intent) {
        intent.getIntExtra(EXTRA_HADITH, -1).takeIf { it > 0 }?.let { open.value = OpenHadith(it) }
    }

    companion object {
        private const val EXTRA_HADITH = "hadith_id"

        internal fun readerIntent(context: Context, id: Int) = Intent(context, MainActivity::class.java)
            .setAction("com.buildnest.mydailyhadith.READ")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .putExtra(EXTRA_HADITH, id)
    }
}
