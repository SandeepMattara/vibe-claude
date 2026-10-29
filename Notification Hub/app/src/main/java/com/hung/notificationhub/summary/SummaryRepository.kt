package com.hung.notificationhub.summary

import com.hung.notificationhub.data.SummaryCacheDao
import com.hung.notificationhub.data.SummaryCacheEntity
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit

class SummaryRepository(private val dao: SummaryCacheDao) {

    suspend fun cached(ids: List<String>): Map<String, String> =
        if (ids.isEmpty()) emptyMap() else dao.get(ids).associate { it.id to it.summary }

    /**
     * Chỉ gọi summarizer cho cuộc chat chưa có trong cache (nội dung không đổi thì không gọi lại).
     * Chia lô nhỏ, chạy song song tối đa [PARALLEL] lô; lô nào xong thì lưu ngay và báo [onProgress].
     * Trả về danh sách lỗi của các lô thất bại.
     */
    suspend fun summarize(
        batches: List<ConversationBatch>,
        summarizer: Summarizer,
        onProgress: suspend (done: Int, total: Int) -> Unit,
    ): List<String> = coroutineScope {
        val cached = cached(batches.map { it.id })
        val chunks = batches.filter { it.id !in cached }.chunked(CHUNK_SIZE)
        if (chunks.isEmpty()) return@coroutineScope emptyList()
        val gate = Semaphore(PARALLEL)
        val done = AtomicInteger(0)
        onProgress(0, chunks.size)
        chunks.map { chunk ->
            async {
                gate.withPermit {
                    val error = try {
                        val fresh = summarizer.summarize(chunk)
                        val now = System.currentTimeMillis()
                        dao.upsert(fresh.map { SummaryCacheEntity(it.key, it.value, now) })
                        null
                    } catch (e: CancellationException) {
                        throw e
                    } catch (e: Exception) {
                        e.message ?: e.toString()
                    }
                    onProgress(done.incrementAndGet(), chunks.size)
                    error
                }
            }
        }.awaitAll().filterNotNull().distinct()
    }

    private companion object {
        const val CHUNK_SIZE = 5
        const val PARALLEL = 3
    }

    suspend fun purgeOlderThan(days: Int) =
        dao.deleteOlderThan(System.currentTimeMillis() - TimeUnit.DAYS.toMillis(days.toLong()))

    suspend fun deleteAll() = dao.deleteAll()
}
