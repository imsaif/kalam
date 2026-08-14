package org.kalam.learn

import org.junit.Assert.assertEquals
import org.junit.Test

class KalamConstantsTest {

    @Test
    fun sessionBudgetIsTwentyMinutes() {
        assertEquals(20, KalamConstants.MAX_SESSION_MINUTES)
    }

    @Test
    fun planHoldsFourToSixActivities() {
        assertEquals(4, KalamConstants.MIN_ACTIVITIES)
        assertEquals(6, KalamConstants.MAX_ACTIVITIES)
    }

    @Test
    fun groupIsFiveChildren() {
        assertEquals(5, KalamConstants.CHILDREN_PER_GROUP)
    }
}
