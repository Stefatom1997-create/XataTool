name: Build TrollStore IPA

on:
  push:
    branches: [ main, master ]
  workflow_dispatch:

jobs:
  build:
    runs-on: macos-14
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Install xcodegen & ldid
        run: |
          brew install xcodegen ldid

      - name: Generate Xcode project
        run: xcodegen generate

      - name: Build unsigned app
        run: |
          xcodebuild -project XataTool.xcodeproj \
            -scheme XataTool \
            -configuration Release \
            -sdk iphoneos \
            -derivedDataPath build \
            CODE_SIGNING_ALLOWED=NO \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGN_IDENTITY=""

      - name: Sign with entitlements & Package IPA
        run: |
          mkdir -p Payload
          cp -r build/Build/Products/Release-iphoneos/XataTool.app Payload/
          ldid -Sentitlements.plist Payload/XataTool.app/XataTool
          zip -vr XataTool.ipa Payload

      - name: Upload IPA Artifact
        uses: actions/upload-artifact@v4
        with:
          name: XataTool-TrollStore
          path: XataTool.ipaimport SwiftUI
import UniformTypeIdentifiers
import Darwin

@main
struct XataToolApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.06, blue: 0.10), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                TelegramBanner()
                    .padding(.horizontal)
                    .padding(.top, 8)

                Picker("Раздел", selection: $selectedTab) {
                    Text("Инфо").tag(0)
                    Text("Питание").tag(1)
                    Text("Файлы").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                TabView(selection: $selectedTab) {
                    DeviceInfoView().tag(0)
                    PowerMenuView().tag(1)
                    FileToolsView().tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
    }
}

struct TelegramBanner: View {
    @Environment(\.openURL) var openURL

    var body: some View {
        Button {
            if let tgURL = URL(string: "tg://resolve?domain=xataiphone"),
               UIApplication.shared.canOpenURL(tgURL) {
                openURL(tgURL)
            } else if let webURL = URL(string: "https://t.me") {
                openURL(webURL)
            }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 44, height: 44)
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("@xataiphone")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Telegram-канал • Нажми, чтобы открыть")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.75))
                }

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.footnote.bold())
                    .foregroundColor(.cyan)
                    .padding(8)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Circle())
            }
            .padding(14)
            .background(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(LinearGradient(colors: [.cyan.opacity(0.6), .purple.opacity(0.3)], startPoint: .leading, endPoint: .trailing), lineWidth: 1)
            )
            .cornerRadius(18)
        }
    }
}

struct DeviceInfoView: View {
    @State private var copied = false
    let info = SystemInfoHelper.collectAll()

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(info, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(section.title, systemImage: section.icon)
                            .font(.subheadline.bold())
                            .foregroundColor(.cyan)

                        ForEach(section.items, id: \.0) { key, value in
                            HStack {
                                Text(key)
                                    .font(.caption)
                                    .foregroundColor(.gray)Spacer()
                                Text(value)
                                    .font(.caption.monospaced())
                                    .foregroundColor(.white)
                                    .multilineTextAlignment(.trailing)
                            }
                            if key != section.items.last?.0 {
                                Divider().background(Color.white.opacity(0.08))
                            }
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(16)
                }

                Button {
                    let report = info.flatMap { sec in
                        ["[" + sec.title + "]"] + sec.items.map { $0.0 + ": " + $0.1 }
                    }.joined(separator: "\n")
                    UIPasteboard.general.string = report
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                } label: {
                    Label(copied ? "Скопировано в буфер!" : "Скопировать весь отчет", systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.cyan.opacity(0.2))
                        .foregroundColor(.cyan)
                        .cornerRadius(14)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }
}

struct PowerMenuView: View {
    @State private var pendingAction: PowerAction?
    @State private var statusMessage = ""

    enum PowerAction: String, Identifiable {
        case respring = "Respring (SpringBoard)"
        case backboard = "Перезапуск Backboardd"
        case ldrestart = "LDRestart (Мягкий ребут)"
        case userspace = "Userspace Reboot"
        case uicache = "Обновить UICache"
        case safemode = "Safe Mode (Безопасный режим)"
        case reboot = "Полная перезагрузка (Reboot)"

        var id: String { rawValue }

        var subtitle: String {
            switch self {
            case .respring: return "Быстрый перезапуск рабочего стола (2 сек)"
            case .backboard: return "Перезапуск графической подсистемы и тача"
            case .ldrestart: return "Перезапуск всех демонов без слета джейлбрейка"
            case .userspace: return "Глубокий ребут пространства пользователя"
            case .uicache: return "Фикс пропавших или белых иконок TrollStore/Sileo"
            case .safemode: return "Запуск без твиков, если что-то лагает"
            case .reboot: return "Полное выключение и включение (слетит Dopamine)"
            }
        }

        var icon: String {
            switch self {
            case .respring: return "arrow.clockwise.circle.fill"
            case .backboard: return "display"
            case .ldrestart: return "bolt.circle.fill"
            case .userspace: return "cpu.fill"
            case .uicache: return "square.grid.2x2.fill"
            case .safemode: return "shield.lefthalf.filled"
            case .reboot: return "power.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .reboot: return .red
            case .safemode, .userspace, .ldrestart: return .orange
            default: return .cyan
            }
        }
    }

    let actions: [PowerAction] = [.respring, .backboard, .ldrestart, .userspace, .uicache, .safemode, .reboot]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundColor(.yellow)
                        .padding(10)
                        .frame(maxWidth: .infinity).background(Color.yellow.opacity(0.15))
                        .cornerRadius(12)
                }

                ForEach(actions) { action in
                    Button {
                        pendingAction = action
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: action.icon)
                                .font(.title2)
                                .foregroundColor(action.color)
                                .frame(width: 36)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(action.rawValue)
                                    .font(.subheadline.bold())
                                    .foregroundColor(.white)
                                Text(action.subtitle)
                                    .font(.caption2)
                                    .foregroundColor(.gray)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        .padding()
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(16)
                    }
                }
            }
            .padding(.horizontal)
        }
        .alert(item: $pendingAction) { action in
            Alert(
                title: Text("Выполнить " + action.rawValue + "?"),
                message: Text(action.subtitle),
                primaryButton: .destructive(Text("Запустить")) {
                    executePowerAction(action)
                },
                secondaryButton: .cancel(Text("Отмена"))
            )
        }
    }

    func executePowerAction(_ action: PowerAction) {
        let jb = FileManager.default.fileExists(atPath: "/var/jb/usr/bin") ? "/var/jb" : ""
