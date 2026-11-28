package dev.pocketai.app

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import org.junit.Rule
import org.junit.Test

/**
 * On-device smoke test for key navigation flows. Requires an emulator/device
 * (`./gradlew :app:connectedDebugAndroidTest`) — cannot run on the JVM.
 */
class MainNavigationTest {

    @get:Rule
    val composeRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun dashboard_rendersQuickAccess() {
        composeRule.onNodeWithText("AI Playground").assertIsDisplayed()
        composeRule.onNodeWithText("MCP Manager").assertIsDisplayed()
    }

    @Test
    fun bottomNavigation_reachesMore() {
        composeRule.onNodeWithText("More").performClick()
        composeRule.onNodeWithText("CLI Skills").assertIsDisplayed()
        composeRule.onNodeWithText("Documentation").assertIsDisplayed()
    }
}