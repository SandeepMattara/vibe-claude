package com.hung.vibefood

import android.app.Application
import com.hung.vibefood.data.AppDatabase
import com.hung.vibefood.data.Repository
import com.hung.vibefood.data.SettingsRepo
import com.hung.vibefood.location.LocationHelper
import com.hung.vibefood.net.GoogleApi

class VibeFoodApp : Application() {
    lateinit var repo: Repository
    lateinit var location: LocationHelper

    override fun onCreate() {
        super.onCreate()
        repo = Repository(this, AppDatabase.create(this), GoogleApi(this), SettingsRepo(this))
        location = LocationHelper(this)
    }
}
