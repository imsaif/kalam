package org.kalam.learn

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.kalam.learn.ui.SESSION_SHELL_TEST_TAG

@RunWith(AndroidJUnit4::class)
class SmokeTest {

    @get:Rule
    val composeRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun appLaunchesAndShowsSessionShell() {
        composeRule.onNodeWithTag(SESSION_SHELL_TEST_TAG).assertIsDisplayed()
        composeRule.onNodeWithText("Kalam").assertIsDisplayed()
    }
}
