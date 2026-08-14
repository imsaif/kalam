package org.kalam.learn

/**
 * Session invariants from the design spec. Every component that reasons about
 * plan shape reads them from here, so there is exactly one place to change.
 */
object KalamConstants {
    /** A session is 20 minutes. This is fixed; the activity count is what varies. */
    const val MAX_SESSION_MINUTES = 20

    /** A plan holds 4 to 6 activities whose durations sum to MAX_SESSION_MINUTES or fewer. */
    const val MIN_ACTIVITIES = 4
    const val MAX_ACTIVITIES = 6

    /** One teen, one phone, five children. All five take part in every activity. */
    const val CHILDREN_PER_GROUP = 5
}
