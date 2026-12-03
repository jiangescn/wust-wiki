package com.wustacm.wiki

import org.junit.Assert.*
import org.junit.Test

class RefreshRatePolicyTest {
    private fun mode(id: Int, rate: Float, width: Int = 1080, height: Int = 2400) =
        RefreshRatePolicy.Mode(id, width, height, rate)

    @Test fun automaticSelectsHighestRateWithoutChangingResolution() {
        val current = mode(1, 60f)
        val modes = listOf(current, mode(2, 90f), mode(3, 120f), mode(4, 144f, 1440, 3200))
        assertEquals(RefreshRatePolicy.Preference(0, 120f), RefreshRatePolicy.select(36, current, modes))
        assertEquals(RefreshRatePolicy.Preference(3, 120f), RefreshRatePolicy.select(33, current, modes))
    }

    @Test fun sixtyHzAndUnsupportedModesRemainValid() {
        val current = mode(1, 60f)
        assertEquals(RefreshRatePolicy.Preference(0, 60f), RefreshRatePolicy.select(36, current, listOf(current)))
        assertNull(RefreshRatePolicy.select(36, current, listOf(mode(2, Float.NaN), mode(3, 0f))))
        assertEquals(RefreshRatePolicy.Preference(0, 0f), RefreshRatePolicy.select(36, current, emptyList(), -1f))
    }

    @Test fun unchangedSurfaceDoesNotResubmitOnEveryLayout() {
        val vote = SurfaceRateVote()
        val submitted = mutableListOf<Float>()
        repeat(120) { vote.apply(120f, true) { submitted.add(it) } }
        assertEquals(listOf(120f), submitted)
        vote.invalidate()
        vote.apply(120f, false) { submitted.add(it) }
        assertNull(vote.appliedRate)
        vote.apply(120f, true) { submitted.add(it) }
        vote.apply(0f, true) { submitted.add(it) }
        assertEquals(listOf(120f, 120f, 0f), submitted)
    }

    @Test fun rejectedRequestCanBeRetriedAfterLifecycleChange() {
        val vote = SurfaceRateVote()
        try {
            vote.apply(120f, true) { throw IllegalStateException("surface destroyed") }
            fail("Submission should fail")
        } catch (_: IllegalStateException) { }
        assertNull(vote.appliedRate)
        assertTrue(vote.apply(120f, true) { })
        assertEquals(120f, vote.appliedRate)
    }
}
