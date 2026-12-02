import SwiftUI

struct AuthScreen: View {
    private enum Method: CaseIterable { case phone, email }
    private enum Field: Hashable { case login, password, confirm }

    @ObservedObject private var auth = AuthManager.shared
    @ObservedObject private var localization = LocalizationManager.shared

    @State private var method: Method = .phone
    @State private var isRegister = false
    @State private var email = ""
    @State private var phoneDigits = ""   // 10 digits after +7
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var consentAccepted = false
    @State private var showPassword = false
    @State private var loading = false
    @State private var error: String?     // localization key
    @State private var info: String?      // localization key
    @FocusState private var focus: Field?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 22)
                    .fill(AppColor.primary)
                    .frame(width: 84, height: 84)
                    .overlay(Image(systemName: "scooter").font(.system(size: 40, weight: .semibold)).foregroundColor(.white))
                    .padding(.top, 28)
                Text("Lowlight")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(AppColor.textPrimary)
                    .padding(.top, 12)
                Text(tr(isRegister ? "auth_register_title" : "auth_welcome"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                    .padding(.top, 18)
                Text(tr("auth_subtitle"))
                    .font(.system(size: 14))
                    .foregroundColor(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                    .padding(.bottom, 20)

                card

                // Sign-in and Google/Apple: acceptance by continuing; sign-up uses the explicit checkbox
                Group {
                    if !isRegister {
                        Text(LegalDocs.attributed(tr("auth_terms"), linkColor: AppColor.primary))
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppColor.background.ignoresSafeArea())
    }

    private var card: some View {
        VStack(spacing: 0) {
            // Phone / Email switch
            HStack(spacing: 0) {
                ForEach(Method.allCases, id: \.self) { m in
                    let selected = m == method
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { method = m }
                        error = nil
                    } label: {
                        Text(tr(m == .phone ? "auth_tab_phone" : "auth_tab_email"))
                            .font(.system(size: 14, weight: selected ? .bold : .medium))
                            .foregroundColor(selected ? AppColor.textPrimary : AppColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? Color.white : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .shadow(color: selected ? .black.opacity(0.06) : .clear, radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(AppColor.searchBarBg)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.bottom, 14)

            VStack(spacing: 10) {
                if method == .email {
                    field(tr("auth_email")) {
                        TextField(text: $email, prompt: Text(verbatim: "name@mail.kz")) { EmptyView() }
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .login)
                            .submitLabel(.next)
                            .onSubmit { focus = .password }
                    }
                } else {
                    field(tr("auth_phone")) {
                        HStack(spacing: 6) {
                            Text("🇰🇿").font(.system(size: 18))
                            Text("+7").font(.system(size: 16, weight: .semibold)).foregroundColor(AppColor.textPrimary)
                            Rectangle().fill(AppColor.divider).frame(width: 1, height: 20).padding(.horizontal, 4)
                            TextField("(700) 000-00-00", text: Binding(
                                get: { Self.formatPhone(phoneDigits) },
                                set: { v in
                                    var d = v.filter(\.isNumber)
                                    if d.count == 11, d.hasPrefix("7") || d.hasPrefix("8") { d.removeFirst() }
                                    phoneDigits = String(d.prefix(10))
                                    error = nil
                                }
                            ))
                            .keyboardType(.phonePad)
                            .textContentType(.telephoneNumber)
                            .focused($focus, equals: .login)
                        }
                    }
                }

                field(tr("auth_password")) {
                    HStack {
                        Group {
                            if showPassword { TextField("", text: passwordBinding($password)) } else { SecureField("", text: passwordBinding($password)) }
                        }
                        .textContentType(isRegister ? .newPassword : .password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .password)
                        .submitLabel(isRegister ? .next : .go)
                        .onSubmit { if isRegister { focus = .confirm } else { submit() } }
                        Button { showPassword.toggle() } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye").foregroundColor(AppColor.textSecondary)
                        }
                    }
                }

                if isRegister {
                    field(tr("auth_password_confirm")) {
                        Group {
                            if showPassword { TextField("", text: passwordBinding($confirmPassword)) } else { SecureField("", text: passwordBinding($confirmPassword)) }
                        }
                        .textContentType(.newPassword)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit(submit)
                    }
                }
            }

            if isRegister {
                Text(tr("auth_password_hint"))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6).padding(.leading, 4)
            }
            if isRegister {
                HStack(alignment: .top, spacing: 10) {
                    Button {
                        consentAccepted.toggle()
                        if error == "auth_err_consent" { error = nil }
                    } label: {
                        Image(systemName: consentAccepted ? "checkmark.square.fill" : "square")
                            .font(.system(size: 22))
                            .foregroundColor(consentAccepted ? AppColor.primary : AppColor.textMuted)
                    }
                    .buttonStyle(.plain)
                    Text(LegalDocs.attributed(tr("auth_consent_checkbox"), linkColor: AppColor.primary))
                        .font(.system(size: 13))
                        .foregroundColor(AppColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)
            }
            if let error {
                Text(tr(error))
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: "#E53935"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10).padding(.leading, 4)
            }

            Button(action: submit) {
                ZStack {
                    if loading { ProgressView().tint(.white) }
                    else { Text(tr(isRegister ? "auth_register_btn" : "auth_login_btn")).font(.system(size: 16, weight: .bold)) }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppColor.primary.opacity(loading || (isRegister && !consentAccepted) ? 0.5 : 1))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .disabled(loading || (isRegister && !consentAccepted))
            .padding(.top, 14)

            HStack(spacing: 4) {
                Text(tr(isRegister ? "auth_have_account" : "auth_no_account")).foregroundColor(AppColor.textSecondary)
                Button(tr(isRegister ? "auth_sign_in_link" : "auth_sign_up_link")) {
                    withAnimation(.easeInOut(duration: 0.2)) { isRegister.toggle() }
                    error = nil
                }
                .fontWeight(.bold)
                .foregroundColor(AppColor.primary)
            }
            .font(.system(size: 14))
            .padding(.top, 12)

            HStack(spacing: 10) {
                Rectangle().fill(AppColor.divider).frame(height: 1)
                Text(tr("auth_or_via")).font(.system(size: 13)).foregroundColor(AppColor.textSecondary).fixedSize()
                Rectangle().fill(AppColor.divider).frame(height: 1)
            }
            .padding(.vertical, 16)

            socialButton(title: "Apple ID") {
                Image(systemName: "apple.logo").font(.system(size: 19)).foregroundColor(.black)
            } action: {
                error = nil; info = nil
                Task { error = await auth.signInWithApple() }
            }

            socialButton(title: "Google") {
                GoogleLogo().frame(width: 18, height: 18)
            } action: {
                error = nil; info = nil
                loading = true
                Task {
                    let r = await auth.signInWithGoogle()
                    if r == "auth_google_not_configured" { info = r } else { error = r }
                    loading = false
                }
            }
            .padding(.top, 10)

            if let info {
                Text(tr(info))
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
            }
        }
        .padding(16)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .cardShadow()
    }

    private func socialButton<Icon: View>(title: String, @ViewBuilder icon: () -> Icon, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon()
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(AppColor.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppColor.divider, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(loading)
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundColor(AppColor.textSecondary)
            content().font(.system(size: 16))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppColor.divider, lineWidth: 1))
    }

    /// Filters the typed password through PasswordRules and shows why characters were rejected
    private func passwordBinding(_ value: Binding<String>) -> Binding<String> {
        Binding(
            get: { value.wrappedValue },
            set: { raw in
                if isRegister {
                    let (clean, err) = PasswordRules.accept(raw)
                    value.wrappedValue = clean
                    error = err
                } else {
                    // Sign-in: no rule hints, just a sane length cap
                    value.wrappedValue = String(raw.prefix(PasswordRules.max))
                    error = nil
                }
            }
        )
    }

    private func validate() -> String? {
        switch method {
        case .email:
            let ok = email.trimmingCharacters(in: .whitespaces)
                .range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) != nil
            if !ok { return "auth_err_email" }
        case .phone:
            if phoneDigits.count != 10 { return "auth_err_phone" }
        }
        // Rules are shown only while creating a password; at sign-in a bad password is just "wrong"
        if isRegister { if let e = PasswordRules.validate(password) { return e } }
        if isRegister && !consentAccepted { return "auth_err_consent" }
        else if password.isEmpty { return "auth_err_enter_password" }
        if isRegister && confirmPassword != password { return "auth_err_password_mismatch" }
        return nil
    }

    private func submit() {
        focus = nil
        info = nil
        error = validate()
        guard error == nil else { return }
        let isPhone = method == .phone
        let id = isPhone ? "+7" + phoneDigits : email.trimmingCharacters(in: .whitespaces).lowercased()
        loading = true
        Task {
            error = isRegister
                ? await auth.signUp(identifier: id, password: password, isPhone: isPhone)
                : await auth.signIn(identifier: id, password: password, isPhone: isPhone)
            loading = false
        }
    }

    /// "7071234567" → "(707) 123-45-67"
    static func formatPhone(_ d: String) -> String {
        var out = ""
        for (i, c) in d.enumerated() {
            switch i { case 0: out += "("; case 3: out += ") "; case 6, 8: out += "-"; default: break }
            out.append(c)
        }
        return out
    }
}

/// Passwords: 8–64 printable ASCII characters (Latin letters, digits, symbols), no spaces/Cyrillic/emoji.
enum PasswordRules {
    static let min = 8
    static let max = 64

    static func isAllowed(_ c: Character) -> Bool {
        guard c.unicodeScalars.count == 1, let v = c.unicodeScalars.first?.value else { return false }
        return (0x21...0x7E).contains(v)
    }

    /// Drops forbidden characters and anything past `max`; returns the reason input was rejected.
    static func accept(_ raw: String) -> (String, String?) {
        let allowed = raw.filter(isAllowed)
        if allowed.count != raw.count { return (String(allowed.prefix(max)), "auth_err_password_chars") }
        if allowed.count > max { return (String(allowed.prefix(max)), "auth_err_password_long") }
        return (allowed, nil)
    }

    static func validate(_ p: String) -> String? {
        guard (min...max).contains(p.count) else { return "auth_err_password" }
        guard p.allSatisfy(isAllowed) else { return "auth_err_password_chars" }
        let hasLetter = p.contains { $0.isASCII && $0.isLetter }
        let hasDigit = p.contains { $0.isASCII && $0.isNumber }
        if !hasLetter || !hasDigit { return "auth_err_password_weak" }
        return nil
    }
}

/// Four-colour Google "G" (48×48 artwork scaled to the frame)
private struct GoogleLogo: View {
    var body: some View {
        Canvas { ctx, size in
            let s = size.width / 48
            func arc(_ color: String, _ from: Double, _ to: Double) {
                var p = Path()
                p.addArc(center: CGPoint(x: 24 * s, y: 24 * s), radius: 19 * s,
                         startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false)
                ctx.stroke(p, with: .color(Color(hex: color)), lineWidth: 9.5 * s)
            }
            arc("#EA4335", 200, 315)   // red, top
            arc("#FBBC05", 145, 210)   // yellow, left
            arc("#34A853", 40, 150)    // green, bottom
            arc("#4285F4", -5, 45)     // blue, right
            ctx.fill(Path(CGRect(x: 24 * s, y: 19.5 * s, width: 19.5 * s, height: 9 * s)), with: .color(Color(hex: "#4285F4")))
        }
    }
}
