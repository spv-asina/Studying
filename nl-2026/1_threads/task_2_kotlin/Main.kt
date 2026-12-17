import java.util.concurrent.CountDownLatch
import java.util.concurrent.locks.ReentrantReadWriteLock
import kotlin.concurrent.read
import kotlin.concurrent.thread
import kotlin.concurrent.write
import kotlin.system.exitProcess

fun main() {
    try {
        val tokens = System.`in`.bufferedReader().readText().trim().split(Regex("\\s+"))
        require(tokens.size == 3) { "expected updates, readers, checks_per_reader" }
        val values = tokens.map { it.toLongOrNull() ?: error("invalid integer: $it") }
        require(values[0] in 0L..1_000_000L) { "updates must be 0..1000000" }
        require(values[1] in 1L..32L) { "readers must be 1..32" }
        require(values[2] in 0L..1_000_000L) { "checks_per_reader must be 0..1000000" }
        val updates = values[0].toInt()
        val readers = values[1].toInt()
        val checksPerReader = values[2].toInt()
        var first = 0L
        var second = 0L
        val lock = ReentrantReadWriteLock(true)
        val gate = CountDownLatch(1)
        val checks = LongArray(readers)
        val violations = LongArray(readers)
        val writer = thread(name = "writer") {
            gate.await()
            repeat(updates) {
                lock.write {
                    first += 1
                    second = first * 2
                }
            }
        }
        val readerThreads = (0 until readers).map { index ->
            thread(name = "reader-$index") {
                gate.await()
                repeat(checksPerReader) {
                    val snapshot = lock.read { first to second }
                    checks[index] = checks[index] + 1L
                    if (snapshot.second != 2 * snapshot.first) {
                        violations[index] = violations[index] + 1L
                    }
                }
            }
        }
        gate.countDown()
        writer.join()
        readerThreads.forEach { it.join() }
        check(first == updates.toLong() && checks.all { it == checksPerReader.toLong() }) {
            "a worker did not finish"
        }
        println("readers=$readers")
        println("updates=$updates")
        println("checks=${checks.sum()}")
        println("violations=${violations.sum()}")
        println("final=$first $second")
        check(violations.sum() == 0L) { "inconsistent snapshot detected" }
    } catch (e: Exception) {
        System.err.println("error: ${e.message}")
        exitProcess(2)
    }
}
