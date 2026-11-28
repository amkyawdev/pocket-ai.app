package dev.pocketai.app.ui.auth

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.Mail
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import coil.compose.AsyncImage
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.common.appContainer

private const val TIKTOK_HANDLE = "@amkyaw.dev1"
private const val TIKTOK_URL = "https://www.tiktok.com/@amkyaw.dev1"

// Remote background image (swap for your own link anytime).
private const val AUTH_BACKGROUND_URL =
    "https://images.unsplash.com/photo-1677442136019-21780ecad995?auto=format&fit=crop&w=1080&q=80"

@Composable
fun AuthScreen(onBack: (() -> Unit)?, container: AppContainer) {
    val vm: AuthViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                AuthViewModel(authRepository = c.authRepository, accountRepository = c.accountRepository)
            }
        },
    )
    val state by vm.state.collectAsState()
    val context = LocalContext.current
    val activity = context.findActivity()

    Box(Modifier.fillMaxSize()) {
        AuthBackground()
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            if (onBack != null) {
                IconButton(onClick = onBack) {
                    Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Back", tint = PocketColors.TextPrimary)
                }
            }
            Branding()
            state.message?.let {
                InfoBanner(message = it, tone = if (state.isError) InfoTone.ERROR else InfoTone.SUCCESS)
            }
            if (!state.configured) {
                InfoBanner(
                    message = "Email register/login works offline on this device. Google sign-in needs Firebase (google-services.json).",
                    tone = InfoTone.INFO,
                )
            }

            if (state.signedIn) {
                SignedInCard(
                    title = state.account?.nickname ?: state.firebaseUser?.label ?: "Signed in",
                    subtitle = state.account?.email ?: state.firebaseUser?.email,
                    uid = state.account?.email ?: state.firebaseUser?.uid,
                    onSignOut = vm::signOut,
                )
            } else {
                AuthModeTabs(mode = state.mode, onMode = vm::setMode)
                when (state.mode) {
                    AuthMode.REGISTER -> RegisterPanel(
                        email = state.email,
                        nickname = state.nickname,
                        password = state.password,
                        tiktok = state.tiktok,
                        loading = state.loading,
                        onEmail = vm::updateEmail,
                        onNickname = vm::updateNickname,
                        onPassword = vm::updatePassword,
                        onTiktok = vm::updateTiktok,
                        onCreate = vm::register,
                        onFollow = { openTikTok(context) },
                    )
                    AuthMode.LOGIN -> LoginPanel(
                        email = state.email,
                        password = state.password,
                        loading = state.loading,
                        activityAvailable = activity != null,
                        onEmail = vm::updateEmail,
                        onPassword = vm::updatePassword,
                        onLogin = vm::login,
                        onGoogle = { activity?.let(vm::loginWithGoogle) },
                    )
                }
            }
            TikTokFooter(onFollow = { openTikTok(context) })
            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun AuthBackground() {
    Box(Modifier.fillMaxSize()) {
        Box(
            Modifier
                .fillMaxSize()
                .background(Brush.verticalGradient(listOf(PocketColors.SurfaceElevated, PocketColors.Background))),
        )
        AsyncImage(
            model = AUTH_BACKGROUND_URL,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            alpha = 0.30f,
            modifier = Modifier.fillMaxSize(),
        )
        Box(
            Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        0f to PocketColors.Background.copy(alpha = 0.35f),
                        0.5f to PocketColors.Background.copy(alpha = 0.75f),
                        1f to PocketColors.Background.copy(alpha = 0.96f),
                    ),
                ),
        )
    }
}

@Composable
private fun Branding() {
    Column(
        modifier = Modifier.fillMaxWidth().padding(top = 18.dp, bottom = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = Modifier
                .size(64.dp)
                .background(PocketColors.AccentDim.copy(alpha = 0.5f), RoundedCornerShape(18.dp)),
            contentAlignment = Alignment.Center,
        ) {
            Text("PA", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, color = PocketColors.Accent)
        }
        Spacer(Modifier.height(10.dp))
        Text("Pocket AI", style = MaterialTheme.typography.headlineMedium, color = PocketColors.TextPrimary)
        Text(
            "Mobile AI development environment",
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
            textAlign = TextAlign.Center,
        )
    }
}

@Composable
private fun AuthModeTabs(mode: AuthMode, onMode: (AuthMode) -> Unit) {
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        SegmentedButton(
            selected = mode == AuthMode.REGISTER,
            onClick = { onMode(AuthMode.REGISTER) },
            shape = SegmentedButtonDefaults.itemShape(index = 0, count = 2),
        ) { Text("Register") }
        SegmentedButton(
            selected = mode == AuthMode.LOGIN,
            onClick = { onMode(AuthMode.LOGIN) },
            shape = SegmentedButtonDefaults.itemShape(index = 1, count = 2),
        ) { Text("Login") }
    }
}

@Composable
private fun RegisterPanel(
    email: String,
    nickname: String,
    password: String,
    tiktok: String,
    loading: Boolean,
    onEmail: (String) -> Unit,
    onNickname: (String) -> Unit,
    onPassword: (String) -> Unit,
    onTiktok: (String) -> Unit,
    onCreate: () -> Unit,
    onFollow: () -> Unit,
) {
    GlowCard(glow = true) {
        Text("Create your account", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = email,
            onValueChange = onEmail,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Email") },
            placeholder = { Text("you@example.com") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
            singleLine = true,
            leadingIcon = { Icon(Icons.Outlined.Mail, contentDescription = null, tint = PocketColors.Accent) },
        )
        Spacer(Modifier.height(8.dp))
        OutlinedTextField(
            value = nickname,
            onValueChange = onNickname,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Nickname") },
            singleLine = true,
            leadingIcon = { Icon(Icons.Outlined.Person, contentDescription = null, tint = PocketColors.Accent) },
        )
        Spacer(Modifier.height(8.dp))
        OutlinedTextField(
            value = password,
            onValueChange = onPassword,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Password (min 6)") },
            singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
            visualTransformation = PasswordVisualTransformation(),
            leadingIcon = { Icon(Icons.Outlined.Lock, contentDescription = null, tint = PocketColors.Accent) },
        )
        Spacer(Modifier.height(8.dp))
        OutlinedTextField(
            value = tiktok,
            onValueChange = onTiktok,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("TikTok") },
            singleLine = true,
            leadingIcon = { Icon(Icons.Outlined.Public, contentDescription = null, tint = PocketColors.Accent) },
        )
        TextButton(onClick = onFollow) { Text("Follow $TIKTOK_HANDLE →", color = PocketColors.Accent) }
        PrimaryButton(
            text = "Create account",
            loading = loading,
            enabled = email.contains("@") && nickname.isNotBlank() && password.length >= 6,
            onClick = onCreate,
        )
    }
}

@Composable
private fun LoginPanel(
    email: String,
    password: String,
    loading: Boolean,
    activityAvailable: Boolean,
    onEmail: (String) -> Unit,
    onPassword: (String) -> Unit,
    onLogin: () -> Unit,
    onGoogle: () -> Unit,
) {
    GlowCard(glow = true) {
        Text("Welcome back", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = email,
            onValueChange = onEmail,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Email") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
            singleLine = true,
            leadingIcon = { Icon(Icons.Outlined.Mail, contentDescription = null, tint = PocketColors.Accent) },
        )
        Spacer(Modifier.height(8.dp))
        OutlinedTextField(
            value = password,
            onValueChange = onPassword,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Password") },
            singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
            visualTransformation = PasswordVisualTransformation(),
            leadingIcon = { Icon(Icons.Outlined.Lock, contentDescription = null, tint = PocketColors.Accent) },
        )
        Spacer(Modifier.height(12.dp))
        PrimaryButton(
            text = "Login",
            loading = loading,
            enabled = email.contains("@") && password.isNotBlank(),
            onClick = onLogin,
        )
        Spacer(Modifier.height(10.dp))
        Text("— or —", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted, modifier = Modifier.align(Alignment.CenterHorizontally))
        Spacer(Modifier.height(10.dp))
        OutlinedButton(onClick = onGoogle, enabled = !loading && activityAvailable, modifier = Modifier.fillMaxWidth()) {
            Icon(Icons.Outlined.Public, contentDescription = null, tint = PocketColors.Accent, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(8.dp))
            Text("Continue with Google")
        }
    }
}

@Composable
private fun SignedInCard(title: String, subtitle: String?, uid: String?, onSignOut: () -> Unit) {
    GlowCard(glow = true) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.CheckCircle, contentDescription = null, tint = PocketColors.StatusOnline)
            Spacer(Modifier.width(8.dp))
            Text("Signed in", style = MaterialTheme.typography.labelSmall, color = PocketColors.StatusOnline)
        }
        Spacer(Modifier.height(6.dp))
        Text(title, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        subtitle?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextSecondary) }
        uid?.let { Text("ID: $it", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted) }
        Spacer(Modifier.height(12.dp))
        OutlinedButton(onClick = onSignOut, modifier = Modifier.fillMaxWidth()) {
            Text("Sign out", color = PocketColors.Accent)
        }
    }
}

@Composable
private fun TikTokFooter(onFollow: () -> Unit) {
    GlowCard(onClick = onFollow) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.Public, contentDescription = null, tint = PocketColors.Accent)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text("Follow $TIKTOK_HANDLE", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary, fontWeight = FontWeight.SemiBold)
                Text("Updates & new skills on TikTok", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
            }
            Text("Open →", color = PocketColors.Accent, style = MaterialTheme.typography.labelMedium)
        }
    }
}

@Composable
private fun PrimaryButton(text: String, loading: Boolean, enabled: Boolean, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled && !loading,
        modifier = Modifier.fillMaxWidth().height(44.dp),
    ) {
        if (loading) {
            CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = PocketColors.TextOnAccent)
        } else {
            Text(text)
        }
    }
}

private fun openTikTok(context: Context) {
    runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(TIKTOK_URL))) }
}

private fun Context.findActivity(): Activity? {
    var ctx: Context? = this
    while (ctx is ContextWrapper) {
        if (ctx is Activity) return ctx
        ctx = ctx.baseContext
    }
    return null
}