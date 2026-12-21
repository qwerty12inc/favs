package website.favs.app.data

import android.app.Activity
import android.content.Context
import android.util.Log
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.auth.AuthCredential
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.FirebaseAuthRecentLoginRequiredException
import com.google.firebase.auth.FirebaseUser
import com.google.firebase.auth.GoogleAuthProvider
import com.google.firebase.auth.OAuthProvider
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.tasks.await
import website.favs.app.BuildConfig

/**
 * Optional sign-in with Google or Apple through Firebase Auth (project favs-85f44, same accounts as iOS).
 * Firebase is set up in code, without google-services.json; the API key comes in at build time.
 */
class AuthStore(private val context: Context) {
    data class User(val uid: String, val name: String?, val email: String?, val provider: String?)

    private val auth: FirebaseAuth? = if (BuildConfig.FIREBASE_API_KEY.isBlank()) null else {
        val app = FirebaseApp.getApps(context).firstOrNull() ?: FirebaseApp.initializeApp(
            context,
            FirebaseOptions.Builder()
                .setApiKey(BuildConfig.FIREBASE_API_KEY)
                .setApplicationId(FIREBASE_APP_ID)
                .setProjectId(PROJECT_ID)
                .setGcmSenderId(SENDER_ID)
                .setStorageBucket("$PROJECT_ID.appspot.com")
                .build(),
        )
        FirebaseAuth.getInstance(app)
    }

    /** False when the build has no Firebase key: the Profile hides sign-in. */
    val isAvailable get() = auth != null

    private val _user = MutableStateFlow(auth?.currentUser?.toUser())
    val user: StateFlow<User?> = _user.asStateFlow()
    private val _working = MutableStateFlow(false)
    val working: StateFlow<Boolean> = _working.asStateFlow()
    private val _error = MutableStateFlow<String?>(null)
    val error: StateFlow<String?> = _error.asStateFlow()

    init {
        auth?.addAuthStateListener { _user.value = it.currentUser?.toUser() }
    }

    fun clearError() { _error.value = null }

    suspend fun signInWithGoogle(activity: Activity) = run {
        val credential = googleCredential(activity) ?: return@run
        auth!!.signInWithCredential(credential).await()
    }

    suspend fun signInWithApple(activity: Activity) = run {
        val provider = OAuthProvider.newBuilder("apple.com").setScopes(listOf("email", "name")).build()
        val pending = auth!!.pendingAuthResult
        if (pending != null) pending.await() else auth.startActivityForSignInWithProvider(activity, provider).await()
    }

    suspend fun signOut() {
        auth?.signOut()
        runCatching { CredentialManager.create(context).clearCredentialState(ClearCredentialStateRequest()) }
    }

    /** Deletes the saved places and the account; asks to sign in once more if Firebase wants a fresh login. */
    suspend fun deleteAccount(activity: Activity, deleteData: suspend (String) -> Unit) = run {
        val user = auth!!.currentUser ?: return@run
        try {
            deleteData(user.uid)
            user.delete().await()
        } catch (e: FirebaseAuthRecentLoginRequiredException) {
            if (user.providerData.any { it.providerId == "apple.com" }) {
                val provider = OAuthProvider.newBuilder("apple.com").build()
                user.startActivityForReauthenticateWithProvider(activity, provider).await()
            } else {
                val credential = googleCredential(activity) ?: return@run
                user.reauthenticate(credential).await()
            }
            user.delete().await()
        }
        runCatching { CredentialManager.create(context).clearCredentialState(ClearCredentialStateRequest()) }
    }

    private suspend fun googleCredential(activity: Activity): AuthCredential? {
        val option = GetSignInWithGoogleOption.Builder(WEB_CLIENT_ID).build()
        val result = try {
            CredentialManager.create(activity).getCredential(activity, GetCredentialRequest.Builder().addCredentialOption(option).build())
        } catch (_: GetCredentialCancellationException) {
            return null
        }
        val c = result.credential
        if (c !is CustomCredential || c.type != GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) return null
        return GoogleAuthProvider.getCredential(GoogleIdTokenCredential.createFrom(c.data).idToken, null)
    }

    private suspend fun run(block: suspend () -> Unit) {
        if (auth == null) return
        _working.value = true
        try {
            block()
        } catch (e: Exception) {
            if (e !is GetCredentialCancellationException && e.message?.contains("canceled", ignoreCase = true) != true) {
                Log.w("Favs", "auth", e)
                _error.value = e.localizedMessage ?: e.toString()
            }
        } finally {
            _working.value = false
        }
    }

    private fun FirebaseUser.toUser(): User {
        val provider = providerData.map { it.providerId }.firstOrNull { it != "firebase" }
        return User(uid, displayName?.takeIf { it.isNotBlank() }, email, when (provider) {
            "google.com" -> "Google"
            "apple.com" -> "Apple"
            else -> null
        })
    }

    companion object {
        const val PROJECT_ID = "favs-85f44"
        const val SENDER_ID = "1076432211496"
        const val FIREBASE_APP_ID = "1:1076432211496:android:99b69dd0207c89b1f4ef1d"
        /** OAuth web client of the Firebase Google provider: Credential Manager issues ID tokens for it. */
        const val WEB_CLIENT_ID = "1076432211496-f93a4j5ofqda6l3vbcq0eq4rrqo1tb0s.apps.googleusercontent.com"
    }
}
