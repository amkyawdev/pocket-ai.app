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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Phone
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.appContainer

private const val TIKTOK_HANDLE = "@amkyaw.dev1"
private const val TIKTOK_URL = "https://www.tiktok.com/@amkyaw.dev1"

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

    ScreenScaffold(title = "Account", onBack = onBack) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            if (!state.configured) {
                InfoBanner(
                    message = "Firebase isn't configured. Add app/google-services.json and enable the Phone provider to use phone sign-in.",
                    tone = InfoTone.WARNING,
                )
            }
            state.message?.let {
                InfoBanner(message = it, tone = if (state.isError) InfoTone.ERROR else InfoTone.SUCCESS)
            }

            if (state.signedIn) {
                SignedInCard(
                    title = state.account?.nickname ?: state.firebaseUser?.label ?: "Signed in",
                    subtitle = state.account?.phone ?: state.firebaseUser?.email,
                    uid = state.account?.phone ?: state.firebaseUser?.uid,
                    onSignOut = vm::signOut,
                )
            } else {
                AuthModeTabs(mode = state.mode, onMode = vm::setMode)
                when (state.mode) {
                    AuthMode.REGISTER -> when (state.stage) {
                        RegisterStage.PHONE -> RegisterPhone(
                            phone = state.phone,
                            loading = state.loading,
                            activityAvailable = activity != null,
                            onPhone = vm::updatePhone,
                            onSend = { activity?.let(vm::sendCode) },
                        )
                        RegisterStage.CODE -> RegisterCode(
                            phone = state.phone,
                            code = state.code,
                            loading = state.loading,
                            onCode = vm::updateCode,
                            onVerify = vm::verifyCode,
                            onEdit = vm::editPhone,
                        )
                        RegisterStage.PROFILE -> ProfileSetup(
                            nickname = state.nickname,
                            password = state.password,
                            tiktok = state.tiktok,
                            loading = state.loading,
                            onNickname = vm::updateNickname,
                            onPassword = vm::updatePassword,
                            onTiktok = vm::updateTiktok,
                            onSave = vm::saveProfile,
                            onFollow = { openTikTok(context) },
                        )
                    }
                    AuthMode.LOGIN -> LoginPanel(
                        phone = state.phone,
                        password = state.password,
                        loading = state.loading,
                        activityAvailable = activity != null,
                        onPhone = vm::updatePhone,
                        onPassword = vm::updatePassword,
                        onLogin = vm::loginWithPassword,
                        onGoogle = { activity?.let(vm::loginWithGoogle) },
                    )
                }
            }

            TikTokCard(onFollow = { openTikTok(context) })
        }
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
private fun StepIndicator(active: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        listOf("Mobile", "Code", "Profile").forEachIndexed { index, label ->
            val done = index <= active
            Box(
                modifier = Modifier
                    .size(22.dp)
                    .background(if (done) PocketColors.Accent else PocketColors.SurfaceRaised, CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                Text("${index + 1}", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextPrimary)
            }
            Text(
                label,
                style = MaterialTheme.typography.labelSmall,
                color = if (done) PocketColors.TextPrimary else PocketColors.TextMuted,
            )
            if (index < 2) Spacer(Modifier.width(6.dp))
        }
    }
}

@Composable
private fun RegisterPhone(
    phone: String,
    loading: Boolean,
    activityAvailable: Boolean,
    onPhone: (String) -> Unit,
    onSend: () -> Unit,
) {
    GlowCard(glow = true) {
        StepIndicator(active = 0)
        Spacer(Modifier.height(10.dp))
        Text("Register with your phone", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = phone,
            onValueChange = onPhone,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Mobile number") },
            placeholder = { Text("+959123456789") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
            singleLine = true,
            leadingIcon = { Icon(Icons.Outlined.Phone, contentDescription = null, tint = PocketColors.Accent) },
        )
        Spacer(Modifier.height(12.dp))
        PrimaryButton(text = "Send code", loading = loading, enabled = phone.isNotBlank() && activityAvailable, onClick = onSend)
        if (!activityAvailable) {
            Text("Phone sign-in needs an Activity host (unavailable here).", style = MaterialTheme.typography.labelSmall, color = PocketColors.StatusPending)
        }
    }
}

@Composable
private fun RegisterCode(
    phone: String,
    code: String,
    loading: Boolean,
    onCode: (String) -> Unit,
    onVerify: () -> Unit,
    onEdit: () -> Unit,
) {
    GlowCard(glow = true) {
        StepIndicator(active = 1)
        Spacer(Modifier.height(10.dp))
        Text("Enter SMS code", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        Text("Sent to $phone", style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = code,
            onValueChange = onCode,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("6-digit code") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
            singleLine = true,
        )
        Spacer(Modifier.height(12.dp))
        PrimaryButton(text = "Verify code", loading = loading, enabled = code.isNotBlank(), onClick = onVerify)
        TextButton(onClick = onEdit, modifier = Modifier.align(Alignment.End)) {
            Text("Change number", color = PocketColors.Accent)
        }
    }
}

@Composable
private fun ProfileSetup(
    nickname: String,
    password: String,
    tiktok: String,
    loading: Boolean,
    onNickname: (String) -> Unit,
    onPassword: (String) -> Unit,
    onTiktok: (String) -> Unit,
    onSave: () -> Unit,
    onFollow: () -> Unit,
) {
    GlowCard(glow = true) {
        StepIndicator(active = 2)
        Spacer(Modifier.height(10.dp))
        Text("Create your profile", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        Spacer(Modifier.height(6.dp))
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
            label = { Text("Create password (min 6)") },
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
        Spacer(Modifier.height(6.dp))
        TextButton(onClick = onFollow) { Text("Follow $TIKTOK_HANDLE →", color = PocketColors.Accent) }
        Spacer(Modifier.height(6.dp))
        PrimaryButton(text = "Save profile", loading = loading, enabled = nickname.isNotBlank() && password.length >= 6, onClick = onSave)
    }
}

@Composable
private fun LoginPanel(
    phone: String,
    password: String,
    loading: Boolean,
    activityAvailable: Boolean,
    onPhone: (String) -> Unit,
    onPassword: (String) -> Unit,
    onLogin: () -> Unit,
    onGoogle: () -> Unit,
) {
    GlowCard(glow = true) {
        Text("Login", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        Spacer(Modifier.height(8.dp))
        OutlinedTextField(
            value = phone,
            onValueChange = onPhone,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("Mobile number") },
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
            singleLine = true,
            leadingIcon = { Icon(Icons.Outlined.Phone, contentDescription = null, tint = PocketColors.Accent) },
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
        PrimaryButton(text = "Login", loading = loading, enabled = phone.isNotBlank() && password.isNotBlank(), onClick = onLogin)
        Spacer(Modifier.height(10.dp))
        Text("— or —", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted, modifier = Modifier.align(Alignment.CenterHorizontally))
        Spacer(Modifier.height(10.dp))
        OutlinedButton(
            onClick = onGoogle,
            enabled = !loading && activityAvailable,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Icon(Icons.Outlined.Public, contentDescription = null, tint = PocketColors.Accent)
            Spacer(Modifier.width(8.dp))
            Text("Continue with Google")
        }
    }
}

@Composable
private fun SignedInWidget(title: String, subtitle: String?, uid: String?) {
    Column {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.CheckCircle, contentDescription = null, tint = PocketColors.StatusOnline)
            Spacer(Modifier.width(8.dp))
            Text("Signed in", style = MaterialTheme.typography.labelSmall, color = PocketColors.StatusOnline)
        }
        Spacer(Modifier.height(6.dp))
        Text(title, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
        subtitle?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextSecondary) }
        uid?.let { Text("ID: $it", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted) }
    }
}

@Composable
private fun SignedInCard(title: String, subtitle: String?, uid: String?, onSignOut: () -> Unit) {
    GlowCard(glow = true) {
        SignedInWidget(title = title, subtitle = subtitle, uid = uid)
        Spacer(Modifier.height(12.dp))
        OutlinedButton(onClick = onSignOut, modifier = Modifier.fillMaxWidth()) {
            Text("Sign out", color = PocketColors.Accent)
        }
    }
}

@Composable
private fun TikTokCard(onFollow: () -> Unit) {
    SectionHeader(title = "Community")
    GlowCard(onClick = onFollow) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.Public, contentDescription = null, tint = PocketColors.Accent)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text("Follow $TIKTOK_HANDLE", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary, fontWeight = FontWeight.SemiBold)
                Text("Get updates and new skills on TikTok", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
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
        modifier = Modifier.fillMaxWidth().height(42.dp),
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