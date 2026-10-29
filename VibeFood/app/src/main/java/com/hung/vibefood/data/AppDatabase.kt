package com.hung.vibefood.data

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(entities = [PlaceEntity::class, ScanLog::class, ManualPlace::class], version = 2)
abstract class AppDatabase : RoomDatabase() {
    abstract fun places(): PlaceDao
    abstract fun scanLog(): ScanLogDao
    abstract fun manual(): ManualPlaceDao

    companion object {
        fun create(context: Context): AppDatabase =
            Room.databaseBuilder(context, AppDatabase::class.java, "vibefood.db")
                // v1 chỉ có dữ liệu thử → tạo lại cho gọn
                .fallbackToDestructiveMigration(true)
                .build()
    }
}
