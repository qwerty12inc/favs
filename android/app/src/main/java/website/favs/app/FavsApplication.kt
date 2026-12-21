package website.favs.app

import android.app.Application
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import website.favs.app.data.AppState
import website.favs.app.data.AuthStore
import website.favs.app.data.CatalogRepository
import website.favs.app.data.FavoritesStore
import website.favs.app.data.VisitsStore

/** Holds the app-wide stores; screens reach them through [FavsApplication.instance]. */
class FavsApplication : Application() {
    lateinit var catalog: CatalogRepository
        private set
    lateinit var favorites: FavoritesStore
        private set
    lateinit var state: AppState
        private set
    lateinit var visits: VisitsStore
        private set
    lateinit var auth: AuthStore
        private set
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    override fun onCreate() {
        super.onCreate()
        instance = this
        catalog = CatalogRepository(this)
        favorites = FavoritesStore(this)
        state = AppState(this)
        visits = VisitsStore(this)
        auth = AuthStore(this)
        scope.launch { auth.user.collect { favorites.bind(it?.uid) } }
    }

    companion object {
        lateinit var instance: FavsApplication
            private set
    }
}
