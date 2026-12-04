package com.jackque.solitaire.engine.stats

import com.jackque.solitaire.engine.DrawMode
import com.jackque.solitaire.engine.Scoring
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Mirrors the iOS LeaderboardTests so both platforms rank identically. */
class LeaderboardTest {

    private fun game(
        won: Boolean,
        moves: Int,
        seconds: Long,
        at: Long = 1_700_000_000_000,
    ) = CompletedGame(
        timestampMillis = at,
        seed = moves.toLong(),
        drawMode = DrawMode.DRAW_THREE,
        won = won,
        moves = moves,
        durationSeconds = seconds,
        gameScore = if (won) Scoring.WIN_NET else -52,
        bankAfter = 0,
    )

    /** History is newest-first, the way [Statistics.gameCompleted] builds it. */
    private fun statistics(games: List<CompletedGame>): Statistics =
        games.reversed().fold(Statistics()) { stats, game -> stats.gameCompleted(game) }

    @Test
    fun `fastest wins are ranked by duration and capped at five`() {
        val stats = statistics(
            listOf(
                game(won = true, moves = 150, seconds = 400),
                game(won = true, moves = 120, seconds = 100),
                game(won = true, moves = 130, seconds = 250),
                game(won = true, moves = 140, seconds = 900),
                game(won = true, moves = 110, seconds = 320),
                game(won = true, moves = 160, seconds = 180),
                game(won = true, moves = 170, seconds = 600),
            ),
        )
        val fastest = stats.fastestWins()
        assertEquals(5, fastest.size, "the board shows the top five")
        assertEquals(listOf(100L, 180L, 250L, 320L, 400L), fastest.map { it.durationSeconds })
    }

    @Test
    fun `fewest-move wins are ranked by move count`() {
        val stats = statistics(
            listOf(
                game(won = true, moves = 150, seconds = 400),
                game(won = true, moves = 98, seconds = 1000),
                game(won = true, moves = 220, seconds = 90),
            ),
        )
        assertEquals(listOf(98, 150, 220), stats.fewestMoveWins().map { it.moves })
    }

    @Test
    fun `lost games never appear on either board`() {
        val stats = statistics(
            listOf(
                game(won = false, moves = 3, seconds = 5),
                game(won = true, moves = 120, seconds = 300),
                game(won = false, moves = 1, seconds = 1),
            ),
        )
        assertEquals(listOf(120), stats.fastestWins().map { it.moves })
        assertEquals(listOf(120), stats.fewestMoveWins().map { it.moves })
    }

    @Test
    fun `ties keep the older record first`() {
        val stats = statistics(
            listOf(
                game(won = true, moves = 100, seconds = 200, at = 2_000),
                game(won = true, moves = 100, seconds = 200, at = 1_000),
            ),
        )
        assertEquals(listOf(1_000L, 2_000L), stats.fastestWins().map { it.timestampMillis })
        assertEquals(listOf(1_000L, 2_000L), stats.fewestMoveWins().map { it.timestampMillis })
    }

    @Test
    fun `empty and limit edge cases`() {
        assertTrue(Statistics().fastestWins().isEmpty())
        assertTrue(Statistics().fewestMoveWins().isEmpty())

        val stats = statistics(listOf(game(won = true, moves = 100, seconds = 100)))
        assertEquals(1, stats.fastestWins(limit = 3).size, "fewer wins than the limit is fine")
        assertTrue(stats.fastestWins(limit = 0).isEmpty())
    }

    @Test
    fun `boards survive a statistics round trip`() {
        val stats = statistics(
            listOf(
                game(won = true, moves = 111, seconds = 222),
                game(won = true, moves = 99, seconds = 333),
            ),
        )
        val decoded = checkNotNull(StatisticsCodec.decode(StatisticsCodec.encode(stats)))
        assertEquals(listOf(222L, 333L), decoded.fastestWins().map { it.durationSeconds })
        assertEquals(listOf(99, 111), decoded.fewestMoveWins().map { it.moves })
    }
}
