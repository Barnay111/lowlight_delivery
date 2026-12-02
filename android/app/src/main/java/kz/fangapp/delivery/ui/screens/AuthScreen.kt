package kz.fangapp.delivery.ui.screens

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.DeliveryDining
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusDirection
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.*
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import kotlinx.coroutines.launch
import kz.fangapp.delivery.BuildConfig
import kz.fangapp.delivery.R
import kz.fangapp.delivery.data.state.AuthManager
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.theme.*

/** Passwords: 8–64 printable ASCII characters (Latin letters, digits, symbols), no spaces/Cyrillic/emoji. */
object PasswordRules {
    const val MIN = 8
    const val MAX = 64

    fun isAllowed(c: Char) = c in '!'..'~'

    /** Drops forbidden characters and anything past MAX; reports why input was rejected. */
    fun accept(raw: String, set: (value: String, errorKey: String?) -> Unit) {
        val allowed = raw.filter(::isAllowed)
        when {
            allowed.length != raw.length -> set(allowed.take(MAX), "auth_err_password_chars")
            allowed.length > MAX -> set(allowed.take(MAX), "auth_err_password_long")
            else -> set(allowed, null)
        }
    }

    fun validate(p: String): String? {
        if (p.length !in MIN..MAX) return "auth_err_password"
        if (!p.all(::isAllowed)) return "auth_err_password_chars"
        if ((p.none { it in 'a'..'z' || it in 'A'..'Z' } || p.none { it.isDigit() })) return "auth_err_password_weak"
        return null
    }
}

private enum class AuthMethod { PHONE, EMAIL }

@Composable
fun AuthScreen() {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    val context = LocalContext.current
    val focus = LocalFocusManager.current
    val scope = rememberCoroutineScope()

    var method by rememberSaveable { mutableStateOf(AuthMethod.PHONE) }
    var isRegister by rememberSaveable { mutableStateOf(false) }
    var email by rememberSaveable { mutableStateOf("") }
    var phoneDigits by rememberSaveable { mutableStateOf("") } // 10 digits after +7
    var password by rememberSaveable { mutableStateOf("") }
    var confirmPassword by rememberSaveable { mutableStateOf("") }
    var consentAccepted by rememberSaveable { mutableStateOf(false) }
    var showPassword by remember { mutableStateOf(false) }
    var loading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }   // localization key
    var info by remember { mutableStateOf<String?>(null) }    // localization key

    fun validate(): String? {
        when (method) {
            AuthMethod.EMAIL -> if (!android.util.Patterns.EMAIL_ADDRESS.matcher(email.trim()).matches()) return "auth_err_email"
            AuthMethod.PHONE -> if (phoneDigits.length != 10) return "auth_err_phone"
        }
        // Rules are shown only while creating a password; at sign-in a bad password is just "wrong"
        if (isRegister) PasswordRules.validate(password)?.let { return it }
        if (isRegister && !consentAccepted) return "auth_err_consent"
        else if (password.isEmpty()) return "auth_err_enter_password"
        if (isRegister && confirmPassword != password) return "auth_err_password_mismatch"
        return null
    }

    fun submit() {
        focus.clearFocus()
        error = validate()
        if (error != null) return
        val isPhone = method == AuthMethod.PHONE
        val id = if (isPhone) "+7$phoneDigits" else email.trim().lowercase()
        loading = true
        scope.launch {
            error = if (isRegister) AuthManager.signUp(id, password, isPhone)
            else AuthManager.signIn(id, password, isPhone)
            loading = false
        }
    }

    fun googleSignIn() {
        error = null; info = null
        val clientId = BuildConfig.GOOGLE_WEB_CLIENT_ID
        if (clientId.isBlank()) { info = "auth_google_not_configured"; return }
        val activity = context.findActivity() ?: return
        loading = true
        scope.launch {
            try {
                val request = GetCredentialRequest.Builder()
                    .addCredentialOption(
                        // Button flow: shows Google's sign-in sheet and lets the user add an account
                        GetSignInWithGoogleOption.Builder(clientId).build()
                    ).build()
                val cred = CredentialManager.create(activity).getCredential(activity, request).credential
                if (cred is CustomCredential && cred.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                    val g = GoogleIdTokenCredential.createFrom(cred.data)
                    error = AuthManager.signInWithGoogle(g.idToken, g.id, g.displayName)
                } else error = "auth_google_failed"
            } catch (e: GetCredentialCancellationException) {
                // user closed the sheet
            } catch (e: GetCredentialException) {
                error = "auth_google_failed"
            } finally {
                loading = false
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(BackgroundLight)
            .statusBarsPadding()
            .imePadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 20.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Spacer(Modifier.height(32.dp))
        Box(
            Modifier.size(84.dp).clip(RoundedCornerShape(22.dp)).background(PrimaryOrange),
            contentAlignment = Alignment.Center
        ) {
            Icon(Icons.Default.DeliveryDining, null, tint = CardWhite, modifier = Modifier.size(52.dp))
        }
        Spacer(Modifier.height(12.dp))
        Text(stringResource(R.string.app_name), fontSize = 26.sp, fontWeight = FontWeight.ExtraBold, color = TextDark)
        Spacer(Modifier.height(20.dp))
        Text(
            tr(if (isRegister) "auth_register_title" else "auth_welcome"),
            fontSize = 18.sp, fontWeight = FontWeight.Bold, color = TextDark, textAlign = TextAlign.Center
        )
        Spacer(Modifier.height(6.dp))
        Text(tr("auth_subtitle"), fontSize = 14.sp, color = TextGray, textAlign = TextAlign.Center)
        Spacer(Modifier.height(20.dp))

        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(containerColor = CardWhite),
            elevation = CardDefaults.cardElevation(defaultElevation = 2.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(Modifier.padding(16.dp)) {
                // Phone / Email switch
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(BackgroundLight).padding(4.dp)
                ) {
                    AuthMethod.values().forEach { m ->
                        val selected = m == method
                        Box(
                            Modifier.weight(1f).clip(RoundedCornerShape(10.dp))
                                .background(if (selected) CardWhite else BackgroundLight)
                                .clickable { method = m; error = null }
                                .padding(vertical = 10.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                tr(if (m == AuthMethod.PHONE) "auth_tab_phone" else "auth_tab_email"),
                                fontSize = 14.sp,
                                fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                color = if (selected) TextDark else TextGray
                            )
                        }
                    }
                }
                Spacer(Modifier.height(14.dp))

                if (method == AuthMethod.EMAIL) {
                    AuthField(email, { email = it.trim(); error = null }, tr("auth_email"), "name@mail.kz",
                        KeyboardOptions(keyboardType = KeyboardType.Email, imeAction = ImeAction.Next),
                        KeyboardActions(onNext = { focus.moveFocus(FocusDirection.Down) }))
                } else {
                    PhoneField(phoneDigits, { phoneDigits = it; error = null },
                        KeyboardActions(onNext = { focus.moveFocus(FocusDirection.Down) }))
                }
                Spacer(Modifier.height(10.dp))

                AuthField(
                    password, { if (isRegister) PasswordRules.accept(it) { v, e -> password = v; error = e } else { password = it.take(PasswordRules.MAX); error = null } }, tr("auth_password"), "",
                    KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = if (isRegister) ImeAction.Next else ImeAction.Done),
                    KeyboardActions(onNext = { focus.moveFocus(FocusDirection.Down) }, onDone = { submit() }),
                    visual = if (showPassword) VisualTransformation.None else PasswordVisualTransformation(),
                    trailing = {
                        IconButton(onClick = { showPassword = !showPassword }) {
                            Icon(if (showPassword) Icons.Default.VisibilityOff else Icons.Default.Visibility, null, tint = TextGray)
                        }
                    }
                )
                AnimatedVisibility(isRegister) {
                    Column {
                        Spacer(Modifier.height(10.dp))
                        AuthField(
                            confirmPassword, { PasswordRules.accept(it) { v, e -> confirmPassword = v; error = e } }, tr("auth_password_confirm"), "",
                            KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = ImeAction.Done),
                            KeyboardActions(onDone = { submit() }),
                            visual = if (showPassword) VisualTransformation.None else PasswordVisualTransformation()
                        )
                    }
                }
                if (isRegister) {
                    Text(tr("auth_password_hint"), fontSize = 12.sp, color = TextGray, modifier = Modifier.padding(top = 6.dp, start = 4.dp))
                }

                if (isRegister) {
                    Row(
                        Modifier.fillMaxWidth().padding(top = 10.dp),
                        verticalAlignment = Alignment.Top
                    ) {
                        Checkbox(
                            checked = consentAccepted,
                            onCheckedChange = { consentAccepted = it; if (error == "auth_err_consent") error = null },
                            colors = CheckboxDefaults.colors(checkedColor = PrimaryOrange),
                            modifier = Modifier.offset(x = (-12).dp, y = (-10).dp)
                        )
                        LegalText(
                            tr("auth_consent_checkbox"),
                            fontSize = 13,
                            modifier = Modifier.offset(x = (-12).dp).weight(1f),
                            onPlainClick = { consentAccepted = !consentAccepted; if (error == "auth_err_consent") error = null }
                        )
                    }
                }

                error?.let {
                    Text(tr(it), fontSize = 13.sp, color = Color(0xFFE53935), modifier = Modifier.padding(top = 10.dp, start = 4.dp))
                }

                Spacer(Modifier.height(14.dp))
                Button(
                    onClick = { submit() },
                    enabled = !loading && (!isRegister || consentAccepted),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange, disabledContainerColor = PrimaryOrange.copy(alpha = 0.5f)),
                    modifier = Modifier.fillMaxWidth().height(52.dp)
                ) {
                    if (loading) CircularProgressIndicator(color = CardWhite, strokeWidth = 2.dp, modifier = Modifier.size(22.dp))
                    else Text(tr(if (isRegister) "auth_register_btn" else "auth_login_btn"), fontSize = 16.sp, fontWeight = FontWeight.Bold)
                }

                Row(
                    Modifier.fillMaxWidth().padding(top = 12.dp),
                    horizontalArrangement = Arrangement.Center
                ) {
                    Text(tr(if (isRegister) "auth_have_account" else "auth_no_account"), fontSize = 14.sp, color = TextGray)
                    Spacer(Modifier.width(4.dp))
                    Text(
                        tr(if (isRegister) "auth_sign_in_link" else "auth_sign_up_link"),
                        fontSize = 14.sp, fontWeight = FontWeight.Bold, color = PrimaryOrange,
                        modifier = Modifier.clickable { isRegister = !isRegister; error = null }
                    )
                }

                Row(Modifier.fillMaxWidth().padding(vertical = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                    HorizontalDivider(Modifier.weight(1f), color = DividerGray)
                    Text(tr("auth_or_via"), fontSize = 13.sp, color = TextGray, modifier = Modifier.padding(horizontal = 10.dp))
                    HorizontalDivider(Modifier.weight(1f), color = DividerGray)
                }

                SocialButton(R.drawable.ic_apple, "Apple ID", enabled = !loading) {
                    error = null; info = "auth_apple_unavailable"
                }
                Spacer(Modifier.height(10.dp))
                SocialButton(R.drawable.ic_google, "Google", enabled = !loading) { googleSignIn() }

                info?.let {
                    Text(tr(it), fontSize = 13.sp, color = TextGray, textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
                }
            }
        }

        Spacer(Modifier.height(16.dp))
        // Sign-in and Google/Apple: acceptance by continuing; sign-up uses the explicit checkbox above
        if (!isRegister) LegalText(tr("auth_terms"), fontSize = 12, center = true)
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun AuthField(
    value: String,
    onChange: (String) -> Unit,
    label: String,
    placeholder: String,
    keyboard: KeyboardOptions,
    actions: KeyboardActions,
    visual: VisualTransformation = VisualTransformation.None,
    trailing: (@Composable () -> Unit)? = null
) {
    OutlinedTextField(
        value = value,
        onValueChange = onChange,
        label = { Text(label) },
        placeholder = if (placeholder.isNotEmpty()) ({ Text(placeholder, color = TextMuted) }) else null,
        singleLine = true,
        keyboardOptions = keyboard,
        keyboardActions = actions,
        visualTransformation = visual,
        trailingIcon = trailing,
        shape = RoundedCornerShape(14.dp),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = PrimaryOrange, focusedLabelColor = PrimaryOrange, cursorColor = PrimaryOrange,
            unfocusedBorderColor = DividerGray
        ),
        modifier = Modifier.fillMaxWidth()
    )
}

/** +7 (7XX) XXX-XX-XX; keeps only the 10 national digits in state. */
@Composable
private fun PhoneField(digits: String, onChange: (String) -> Unit, actions: KeyboardActions) {
    OutlinedTextField(
        value = TextFieldValue(digits, TextRange(digits.length)),
        onValueChange = { v ->
            var d = v.text.filter { it.isDigit() }
            if (d.length == 11 && (d.startsWith("7") || d.startsWith("8"))) d = d.drop(1) // pasted full number
            onChange(d.take(10))
        },
        label = { Text(tr("auth_phone")) },
        placeholder = { Text("(700) 000-00-00", color = TextMuted) },
        leadingIcon = {
            Row(Modifier.padding(start = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("🇰🇿", fontSize = 18.sp)
                Spacer(Modifier.width(6.dp))
                Text("+7", fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
            }
        },
        singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone, imeAction = ImeAction.Next),
        keyboardActions = actions,
        visualTransformation = PhoneMask,
        shape = RoundedCornerShape(14.dp),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = PrimaryOrange, focusedLabelColor = PrimaryOrange, cursorColor = PrimaryOrange,
            unfocusedBorderColor = DividerGray
        ),
        modifier = Modifier.fillMaxWidth()
    )
}

private object PhoneMask : VisualTransformation {
    // digit index -> formatted index for "(XXX) XXX-XX-XX"
    private fun format(d: String): String = buildString {
        d.forEachIndexed { i, c ->
            when (i) { 0 -> append('('); 3 -> append(") "); 6, 8 -> append('-') }
            append(c)
        }
    }

    override fun filter(text: androidx.compose.ui.text.AnnotatedString): TransformedText {
        val d = text.text
        val out = format(d)
        val mapping = object : OffsetMapping {
            override fun originalToTransformed(offset: Int): Int = if (offset == 0) 0 else format(d.take(offset)).length
            override fun transformedToOriginal(offset: Int): Int =
                out.take(offset).count { it.isDigit() }.coerceAtMost(d.length)
        }
        return TransformedText(androidx.compose.ui.text.AnnotatedString(out), mapping)
    }
}

@Composable
private fun SocialButton(icon: Int, title: String, enabled: Boolean, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick,
        enabled = enabled,
        shape = RoundedCornerShape(14.dp),
        border = BorderStroke(1.dp, DividerGray),
        colors = ButtonDefaults.outlinedButtonColors(containerColor = CardWhite, contentColor = TextDark),
        modifier = Modifier.fillMaxWidth().height(50.dp)
    ) {
        Image(painterResource(icon), null, modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(10.dp))
        Text(title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
    }
}

private fun Context.findActivity(): Activity? {
    var c: Context? = this
    while (c is ContextWrapper) {
        if (c is Activity) return c
        c = c.baseContext
    }
    return null
}

/** Text with {terms:…}/{privacy:…}/{consent:…} pieces rendered as links that open the documents. */
@Composable
fun LegalText(
    template: String,
    fontSize: Int,
    modifier: Modifier = Modifier,
    center: Boolean = false,
    onPlainClick: (() -> Unit)? = null
) {
    val context = LocalContext.current
    val pieces = remember(template) { kz.fangapp.delivery.data.state.LegalDocs.parse(template) }
    val text = buildAnnotatedString {
        pieces.forEach { (part, doc) ->
            if (doc == null) {
                withStyle(SpanStyle(color = TextGray)) { append(part) }
            } else {
                pushStringAnnotation("doc", doc.name)
                withStyle(SpanStyle(color = PrimaryOrange, fontWeight = FontWeight.SemiBold)) { append(part) }
                pop()
            }
        }
    }
    @Suppress("DEPRECATION")
    androidx.compose.foundation.text.ClickableText(
        text = text,
        style = androidx.compose.ui.text.TextStyle(
            fontSize = fontSize.sp,
            lineHeight = (fontSize + 6).sp,
            textAlign = if (center) TextAlign.Center else TextAlign.Start
        ),
        modifier = modifier
    ) { offset ->
        val hit = text.getStringAnnotations("doc", offset, offset).firstOrNull()
        if (hit != null) kz.fangapp.delivery.data.state.LegalDocs.open(context, kz.fangapp.delivery.data.state.LegalDocs.Doc.valueOf(hit.item))
        else onPlainClick?.invoke()
    }
}
