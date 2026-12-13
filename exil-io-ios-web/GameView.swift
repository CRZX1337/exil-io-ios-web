import SwiftUI

struct GameView: View {
    @EnvironmentObject private var model: AppModel
    @State private var reloadToken = 0
    @State private var showJoinTimeout = false
    @State private var adminTaps = 0
    @State private var showAdmin = false
    @State private var showQuitConfirm = false

    var body: some View {
        ZStack {
            Palette.groundDeep.ignoresSafeArea()

            if let session = model.session {
                GameWebView(session: session, model: model, reloadToken: $reloadToken)
                    .ignoresSafeArea()
            }

            VStack {
                HStack {
                    Button {
                        if model.gameReady { showQuitConfirm = true } else { model.endGame() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold))
                            Text("Home").font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(Palette.text)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
                    }
                    .accessibilityLabel("Back to the start screen")

                    // next to Home, not on the right: the page's leaderboard lives there
                    if model.gameReady {
                        let offline = model.session?.isOffline ?? false
                        HStack(spacing: 6) {
                            Circle().fill(Palette.pink).frame(width: 6, height: 6)
                            Text(offline ? "Offline" : (model.playersInGame == 1 ? "1 player" : "\(model.playersInGame) players"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Palette.dim)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .contentShape(Capsule())
                        .onTapGesture { // seven taps: the server's admin password, then the panel opens in the arena
                            adminTaps += 1
                            if adminTaps >= 7 { adminTaps = 0; showAdmin = true }
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)

                Spacer()
            }
            .sheet(isPresented: $showAdmin) { AdminLoginView() }
            .confirmationDialog("Leave the arena?", isPresented: $showQuitConfirm, titleVisibility: .visible) {
                Button("Leave", role: .destructive) { model.endGame() }
                Button("Keep playing", role: .cancel) {}
            } message: {
                Text("This run ends and your snake leaves the world. Your best values are saved.")
            }
            .alert("Admin", isPresented: Binding(get: { model.adminNote != nil },
                                                 set: { if !$0 { model.adminNote = nil } })) {
                Button("OK", role: .cancel) { model.adminNote = nil }
            } message: { Text(model.adminNote ?? "") }

            if !model.gameReady && model.gameError == nil && showJoinTimeout {
                StatusOverlay(
                    title: (model.session?.isOffline ?? false) ? "The offline game did not start" : "Still connecting…",
                    message: (model.session?.isOffline ?? false)
                        ? "This build's page did not take over. Try again, or play online."
                        : "The server has not answered yet. The connection may be slow or blocked.",
                    primary: ("Try again", { retry() }),
                    secondary: ("Home", { model.endGame() })
                )
            } else if !model.gameReady && model.gameError == nil {
                JoiningOverlay()
            }

            if let error = model.gameError {
                StatusOverlay(
                    title: "Not in the game",
                    message: error,
                    primary: ("Try again", { retry() }),
                    secondary: ("Home", { model.endGame() })
                )
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .task(id: reloadToken) {
            showJoinTimeout = false
            let offline = model.session?.isOffline ?? false
            do { try await Task.sleep(for: .seconds(offline ? 30 : 25)) }
            catch { return }
            guard !Task.isCancelled else { return }
            if !model.gameReady && model.gameError == nil { showJoinTimeout = true }
        }
    }

    private func retry() {
        model.gameReady = false
        model.gameError = nil
        showJoinTimeout = false
        reloadToken += 1
    }
}

private struct JoiningOverlay: View {
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 18) {
            GameMark(size: 62)
                .scaleEffect(pulse ? 1.04 : 0.97)
                .opacity(pulse ? 1 : 0.75)
            Text("Joining the arena…")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.dim)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.groundDeep)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

struct StatusOverlay: View {
    let title: String
    let message: String
    var primary: (String, () -> Void)? = nil
    var secondary: (String, () -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.text)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Palette.dim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let primary {
                Button(action: primary.1) {
                    Text(primary.0)
                        .font(.system(size: 16, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Palette.ember, in: Capsule())
                        .foregroundStyle(Color(hex: 0x1A0710))
                }
                .padding(.top, 4)
            }
            if let secondary {
                Button(action: secondary.1) {
                    Text(secondary.0)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.dim)
                }
            }
        }
        .padding(26)
        .frame(maxWidth: 330)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Palette.line, lineWidth: 1))
        .padding(24)
    }
}
