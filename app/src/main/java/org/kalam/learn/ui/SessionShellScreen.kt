package org.kalam.learn.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import org.kalam.learn.KalamConstants

const val SESSION_SHELL_TEST_TAG = "session_shell"

data class SessionShellState(
    val groupName: String,
    val activityCount: Int,
    val totalMinutes: Int,
)

/**
 * The invariant from the spec: a session is 20 minutes and holds 4 to 6
 * activities. The numbers live in [KalamConstants]; never redeclare them here.
 */
fun SessionShellState.isWithinSessionBudget(): Boolean =
    totalMinutes <= KalamConstants.MAX_SESSION_MINUTES &&
        activityCount in KalamConstants.MIN_ACTIVITIES..KalamConstants.MAX_ACTIVITIES

@Composable
fun SessionShellScreen(
    state: SessionShellState,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .fillMaxSize()
            .testTag(SESSION_SHELL_TEST_TAG)
            .padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(text = "Kalam", style = MaterialTheme.typography.headlineLarge)
        Text(
            text = "${state.groupName} - ${state.activityCount} activities, ${state.totalMinutes} min",
            style = MaterialTheme.typography.bodyLarge,
        )
    }
}
