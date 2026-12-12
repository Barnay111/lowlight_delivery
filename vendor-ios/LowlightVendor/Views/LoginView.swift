import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: Session
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Image(systemName: "storefront.fill")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 88, height: 88)
                        .background(PColor.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    Text("Lowlight Vendor")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(PColor.text)
                    Text("Приложение для заведений: принимайте заказы\nи управляйте меню")
                        .font(.system(size: 15))
                        .foregroundStyle(PColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 48)

                VStack(spacing: 12) {
                    field("Почта", text: $email, secure: false)
                    field("Пароль", text: $password, secure: true)

                    if let error {
                        Text(error)
                            .font(.system(size: 14))
                            .foregroundStyle(PColor.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button {
                        Task { await signIn() }
                    } label: {
                        if busy { ProgressView().tint(.white) } else { Text("Войти") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(busy || email.isEmpty || password.isEmpty)
                    .opacity(email.isEmpty || password.isEmpty ? 0.6 : 1)

                    Button("Посмотреть демо без входа") { session.startDemo() }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .padding(20)
                .background(PColor.card)
                .clipShape(RoundedRectangle(cornerRadius: 20))

                Text("Аккаунт заведения выдаёт команда Lowlight после проверки документов.")
                    .font(.system(size: 13))
                    .foregroundStyle(PColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .background(PColor.background.ignoresSafeArea())
    }

    private func field(_ title: String, text: Binding<String>, secure: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(PColor.textSecondary)
            Group {
                if secure { SecureField("", text: text) } else {
                    TextField("", text: text)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .font(.system(size: 17))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).stroke(PColor.divider, lineWidth: 1.5))
    }

    private func signIn() async {
        busy = true
        defer { busy = false }
        do {
            try await session.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}
