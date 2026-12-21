package website.favs.app

import android.app.Application
import website.favs.app.data.AppState
import website.favs.app.data.CatalogRepository
import website.favs.app.data.FavoritesStore

/** Holds the app-wide stores; screens reach them through [FavsApplication.instance]. */
class FavsApplication : Application() {
    lateinit var catalog: CatalogRepository
        private set
    lateinit var favorites: FavoritesStore
        private set
    lateinit var state: AppState
        private set

    override fun onCreate() {
        super.onCreate()
        instance = this
        catalog = CatalogRepository(this)
        favorites = FavoritesStore(this)
        state = AppState(this)
    }

    companion object {
        lateinit var instance: FavsApplication
            private set
    }
}
