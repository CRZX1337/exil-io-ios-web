import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showSettings = false
    @State private var showAbout = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        ZStack {
            ArenaBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    header
                    nameBlock
                    skinsBlock
                    playButton
                    offlineBlock
                    statsRow
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 28)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showAbout) { AboutView() }
        .task {
            await model.refreshStatus()
            await model.refreshCareer()
        }
        .onAppear {
            Task {
                await model.refreshStatus()
                await model.refreshCareer()
            }
            // simulator screenshots drive the sheets with launch arguments
            if ProcessInfo.processInfo.arguments.contains("-openSettings") { showSettings = true }
            if ProcessInfo.processInfo.arguments.contains("-openAbout") { showAbout = true }
            if ProcessInfo.processInfo.arguments.contains("-autoPlay") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { model.startGame() }
            }
            if ProcessInfo.processInfo.arguments.contains("-offline") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { model.startOffline() }
            }
        }
    }

    // MARK: - pieces

    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                GameMark(size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text("exil-io")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.ember)
                    Text("ONLINE ARENA")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2.4)
                        .foregroundStyle(Palette.dim)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
                Text(model.online.label)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Palette.dim)
                if !model.online.isReady {
                    Button("Retry") { Task { await model.refreshStatus() } }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Palette.orange)
                        .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var statusColor: Color {
        switch model.online {
        case .ready: return Palette.pink
        case .offline: return Color(hex: 0x8B3A4A)
        case .unknown: return Palette.dim.opacity(0.6)
        }
    }

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("NICKNAME")
            HStack(spacing: 10) {
                TextField("Your name", text: $model.playerName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Button {
                    model.playerName = Names.randomName()
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "die.face.5.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Palette.gold)
                        .frame(width: 50, height: 50)
                        .background(panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .accessibilityLabel("Random nickname")
            }
        }
    }

    private var skinsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("SKIN")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                ForEach(Skin.all) { skin in
                    Button {
                        model.skinID = skin.id
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        SkinDot(skin: skin)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(
                                Circle().stroke(Color.white.opacity(model.skinID == skin.id ? 0.95 : 0),
                                                 lineWidth: 2.5)
                            )
                            .overlay(
                                Circle().stroke(Color.black.opacity(0.25), lineWidth: 1)
                            )
                            .padding(3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(skin.name)
                    .accessibilityAddTraits(model.skinID == skin.id ? [.isSelected] : [])
                }
            }
        }
    }

    private var playButton: some View {
        Button {
            nameFocused = false
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            model.startGame()
        } label: {
            HStack(spacing: 10) {
                Text("PLAY")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .tracking(1.2)
                Image(systemName: "arrow.right")
                    .font(.system(size: 16, weight: .bold))
            }
            .foregroundStyle(Color(hex: 0x1A0710))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 19)
            .background(Palette.ember, in: Capsule())
            .shadow(color: Palette.pink.opacity(0.35), radius: 22, y: 10)
        }
        .buttonStyle(.plain)
        .disabled(!model.online.isReady && model.online != .unknown)
        .opacity(model.online == .offline ? 0.55 : 1)
    }

    private var offlineBlock: some View {
        VStack(spacing: 7) {
            Button {
                nameFocused = false
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                model.startOffline()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.gold)
                    Text("Play offline")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(Palette.text)
                    Text("60 computer snakes")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.dim)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(panel, in: Capsule())
                .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Text(model.online == .offline
                 ? "No connection to the server — this run stays on your iPhone."
                 : "Same game, simulated on this iPhone: no internet needed.")
                .font(.system(size: 11))
                .foregroundStyle(Palette.dim)
                .multilineTextAlignment(.center)
        }
    }

    private var careerLine: some View {
        let c = model.career
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Lv \(c.level) · \(c.rank)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.text)
                if c.pending > 0 {
                    Text(c.pending == 1 ? "1 run waiting" : "\(c.pending) runs waiting")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.gold)
                }
                Spacer(minLength: 8)
                Text(c.barText)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Palette.dim)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(Palette.ember)
                        .frame(width: CGFloat(c.progress) * geo.size.width)
                }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Career level \(c.level), \(c.rank), \(c.isMax ? "max level" : "\(c.xpInto) of \(c.xpToNext) experience to next level")")
    }

    private var statsRow: some View {
        VStack(spacing: 12) {
            careerLine
            HStack(spacing: 10) {
                statTile(value: "\(model.bestLength)", label: "BEST LENGTH")
                statTile(value: "\(model.bestKills)", label: "KILLS")
                statTile(value: "\(model.games)", label: "RUNS")
            }
        }
    }

    private func statTile(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.text)
            Text(label)
                .font(.system(size: 9.5, weight: .bold))
                .tracking(1.1)
                .foregroundStyle(Palette.dim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var footer: some View {
        HStack(spacing: 10) {
            footerButton("Settings", icon: "slider.horizontal.3") { showSettings = true }
            footerButton("About", icon: "info.circle") { showAbout = true }
        }
    }

    private func footerButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                Text(title).font(.system(size: 13.5, weight: .semibold))
            }
            .foregroundStyle(Palette.dim)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var panel: Color { Palette.panel }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .tracking(2)
            .foregroundStyle(Palette.dim)
    }
}

/// A skin swatch: the diagonal two-tone stripes the web client paints.
struct SkinDot: View {
    let skin: Skin

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            context.fill(Path(ellipseIn: CGRect(origin: .zero, size: size)), with: .color(skin.a))
            let band = max(3, w * 0.22)
            var x = -h
            while x < w + h {
                var stripes = Path()
                stripes.move(to: CGPoint(x: x, y: h))
                stripes.addLine(to: CGPoint(x: x + h, y: 0))
                stripes.addLine(to: CGPoint(x: x + h + band, y: 0))
                stripes.addLine(to: CGPoint(x: x + band, y: h))
                stripes.closeSubpath()
                context.fill(stripes, with: .color(skin.b))
                x += band * 2
            }
        }
        .clipShape(Circle())
    }
}

/// The mark from the web page: an ember arc with the snake's head at its end.
struct GameMark: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.14, to: 0.96)
                .rotation(.degrees(112))
                .stroke(Palette.ember,
                        style: StrokeStyle(lineWidth: size * 0.155, lineCap: .round))
            Circle()
                .fill(Palette.gold)
                .frame(width: size * 0.30, height: size * 0.30)
                .offset(x: -size * 0.225, y: -size * 0.255)
            Circle()
                .fill(Palette.groundDeep)
                .frame(width: size * 0.085, height: size * 0.085)
                .offset(x: -size * 0.195, y: -size * 0.285)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Plum ground with two slow ember glows — static shapes, no animation loop.
struct ArenaBackground: View {
    var body: some View {
        ZStack {
            Palette.ground
            RadialGradient(colors: [Palette.pink.opacity(0.18), .clear],
                           center: UnitPoint(x: 0.15, y: 0.05), startRadius: 10, endRadius: 420)
            RadialGradient(colors: [Palette.orange.opacity(0.16), .clear],
                           center: UnitPoint(x: 0.92, y: 0.78), startRadius: 10, endRadius: 460)
            LinearGradient(colors: [.clear, Palette.groundDeep],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}
