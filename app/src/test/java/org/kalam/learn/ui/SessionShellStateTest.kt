package org.kalam.learn.ui

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SessionShellStateTest {

    @Test
    fun sessionOfExactlyTwentyMinutesIsWithinBudget() {
        val state = SessionShellState(groupName = "g_41", activityCount = 5, totalMinutes = 20)
        assertTrue(state.isWithinSessionBudget())
    }

    @Test
    fun sessionOverTwentyMinutesIsRejected() {
        val state = SessionShellState(groupName = "g_41", activityCount = 6, totalMinutes = 24)
        assertFalse(state.isWithinSessionBudget())
    }

    @Test
    fun sessionWithFourActivitiesIsWithinBudget() {
        val state = SessionShellState(groupName = "g_41", activityCount = 4, totalMinutes = 20)
        assertTrue(state.isWithinSessionBudget())
    }

    @Test
    fun sessionWithSixActivitiesIsWithinBudget() {
        val state = SessionShellState(groupName = "g_41", activityCount = 6, totalMinutes = 20)
        assertTrue(state.isWithinSessionBudget())
    }

    @Test
    fun sessionWithFewerThanFourActivitiesIsRejected() {
        val state = SessionShellState(groupName = "g_41", activityCount = 3, totalMinutes = 12)
        assertFalse(state.isWithinSessionBudget())
    }

    @Test
    fun sessionWithMoreThanSixActivitiesIsRejected() {
        val state = SessionShellState(groupName = "g_41", activityCount = 7, totalMinutes = 18)
        assertFalse(state.isWithinSessionBudget())
    }
}
