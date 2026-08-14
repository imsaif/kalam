package org.kalam.learn

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import org.kalam.learn.ui.SessionShellScreen
import org.kalam.learn.ui.SessionShellState

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface {
                    SessionShellScreen(
                        state = SessionShellState(
                            groupName = "g_41",
                            activityCount = 5,
                            totalMinutes = 20,
                        ),
                    )
                }
            }
        }
    }
}
