import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class Model: ObservableObject {
    @Published var game: URL? = ProcessInfo.processInfo.environment["SETUP_GAME"].map { URL(fileURLWithPath: $0) } ?? findGame()
    @Published var parts = Parts()
    @Published var busy = false
    @Published var step = ""
    @Published var fraction: Double?
    @Published var message = ""
    @Published var failed = false
    @Published var installed = false

    init() { look() }

    func look() {
        guard let game = game else { installed = false; return }
        let installer = Installer(game: game) { _, _ in }
        installed = installer.isInstalled
        if installed {
            // What is there gets updated unless told otherwise.
            parts.ua = !installer.version("ua").isEmpty
            parts.aid = exists(game.appendingPathComponent("arcanum-setup/LICENSE-AID.txt"))
            parts.hd = !installer.version("hd").isEmpty
        }
    }

    private func work(_ done: String, _ job: @escaping (@escaping Progress) throws -> String?) {
        busy = true
        failed = false
        message = ""
        let report: Progress = { text, part in
            DispatchQueue.main.async {
                self.step = text
                self.fraction = part
            }
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try job(report) }
            DispatchQueue.main.async {
                self.busy = false
                switch result {
                case let .success(warning):
                    self.message = warning ?? done
                    self.failed = warning != nil
                case let .failure(error):
                    self.message = error.localizedDescription
                    self.failed = true
                }
                self.look()
            }
        }
    }

    func chooseGame() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = L("Choose the folder with arcanum1.dat", "Виберіть теку, де лежить arcanum1.dat")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if isGame(url) {
            game = url
            message = ""
            look()
        } else {
            message = L("Arcanum is not in this folder.", "У цій теці немає Arcanum.")
            failed = true
        }
    }

    func chooseSetup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "exe") ?? .data]
        panel.message = L("Choose the GOG installer: setup_arcanum….exe. Its .bin files, if any, must lie next to it.",
                          "Виберіть інсталятор GOG: setup_arcanum….exe. Якщо до нього є файли .bin, вони мають лежати поруч.")
        guard panel.runModal() == .OK, let setup = panel.url else { return }
        let target = URL(fileURLWithPath: "/Applications/Arcanum")
        work(L("The game is unpacked. Now choose what to add.", "Гру розпаковано. Тепер виберіть, що додати.")) { report in
            try Installer.unpackGame(setup, to: target, report: report)
            DispatchQueue.main.async { self.game = target }
            return nil
        }
    }

    func install() {
        guard let game = game else { return }
        let parts = self.parts
        if !Installer(game: game, report: { _, _ in }).hasUap {
            let alert = NSAlert()
            alert.messageText = L("The Unofficial Arcanum Patch is not installed here", "Тут не встановлено Unofficial Arcanum Patch")
            alert.informativeText = L("The engine and the translation work without it, but it fixes many things in the game.",
                                      "Рушій і переклад працюють і без нього, але він виправляє багато чого в самій грі.")
            alert.addButton(withTitle: L("Continue", "Продовжити"))
            alert.addButton(withTitle: L("Cancel", "Скасувати"))
            if alert.runModal() != .alertFirstButtonReturn { return }
        }
        work(L("Done. Have a good game!", "Готово. Гарної гри!")) { report in
            try Installer(game: game, report: report).install(parts)
        }
    }

    func uninstall() {
        guard let game = game else { return }
        let alert = NSAlert()
        alert.messageText = L("Remove everything this program installed?", "Прибрати все, що поставила ця програма?")
        alert.informativeText = L("The files it replaced are put back. The game and the saves stay.", "Замінені файли повернуться на місце. Гра й збереження лишаться.")
        alert.addButton(withTitle: L("Remove", "Прибрати"))
        alert.addButton(withTitle: L("Cancel", "Скасувати"))
        if alert.runModal() != .alertFirstButtonReturn { return }
        work(L("Removed.", "Прибрано.")) { report in
            try Installer(game: game, report: report).uninstall()
            return nil
        }
    }

    var canPlay: Bool { game.map { exists($0.appendingPathComponent(engineApp)) } ?? false }

    func play() {
        guard let game = game else { return }
        NSWorkspace.shared.openApplication(at: game.appendingPathComponent(engineApp), configuration: .init()) { _, _ in }
    }
}

struct ContentView: View {
    @StateObject private var model = Model()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Arcanum: lu4nik/arcanum-ce").font(.title2.bold())
            Text(L("The engine, the Ukrainian translation and HD graphics for your own copy of Arcanum. A free fan project made with AI (Claude by Anthropic).",
                   "Рушій, український переклад і HD-графіка для вашої копії Arcanum. Безкоштовний фанатський проєкт, зроблений за допомогою ШІ (Claude, Anthropic)."))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            GroupBox(label: Text(L("Game", "Гра"))) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(model.game?.path ?? L("Not found. You need your own copy: the folder of the installed game or the GOG installer for Windows.",
                                               "Не знайдено. Потрібна власна копія: тека встановленої гри або інсталятор GOG для Windows."))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button(L("Choose the game folder…", "Вибрати теку гри…"), action: model.chooseGame)
                        if model.game == nil {
                            Button(L("Unpack the GOG installer…", "Розпакувати інсталятор GOG…"), action: model.chooseSetup)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            GroupBox(label: Text(L("Install or update", "Встановити чи оновити"))) {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(L("Engine arcanum-ce", "Рушій arcanum-ce"), isOn: $model.parts.engine)
                    Toggle(L("Ukrainian translation (made with AI)", "Український переклад (зроблено ШІ)"), isOn: $model.parts.ua)
                    Toggle(L("Detailed item descriptions (in Ukrainian)", "Докладні описи предметів"), isOn: $model.parts.aid)
                        .disabled(!model.parts.ua)
                        .padding(.leading, 20)
                    Toggle(L("HD graphics (3.9 GB download)", "HD-графіка (завантаження 3,9 ГБ)"), isOn: $model.parts.hd)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            if model.busy {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.step).lineLimit(1).truncationMode(.middle)
                    if let fraction = model.fraction {
                        ProgressView(value: fraction)
                    } else {
                        ProgressView().progressViewStyle(.linear)
                    }
                }
            } else if !model.message.isEmpty {
                Label(model.message, systemImage: model.failed ? "exclamationmark.triangle" : "checkmark.circle")
                    .foregroundColor(model.failed ? .red : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }

            HStack {
                if model.installed {
                    Button(L("Uninstall…", "Видалити…"), action: model.uninstall)
                }
                Spacer()
                if model.canPlay {
                    Button(L("Play", "Грати"), action: model.play)
                }
                Button(L("Install", "Встановити"), action: model.install)
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.game == nil)
            }
        }
        .disabled(model.busy)
        .padding(20)
        .frame(width: 520)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { true }
}

struct SetupApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

@main
enum Main {
    /// Without a window, for tests:
    ///   --install engine,ua,aid,hd --game DIR [--archives DIR]
    ///   --uninstall --game DIR      --unpack SETUP.exe --game DIR
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--picture"), i + 1 < args.count {
            picture(args[i + 1])
            return
        }
        func value(_ name: String) -> String? {
            args.firstIndex(of: name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        }
        guard let dir = value("--game") else {
            SetupApp.main()
            return
        }
        let game = URL(fileURLWithPath: dir)
        var last = ""
        let report: Progress = { text, _ in
            if text != last { last = text; print(text) }
        }
        do {
            if let setup = value("--unpack") {
                try Installer.unpackGame(URL(fileURLWithPath: setup), to: game, report: report)
            } else if args.contains("--uninstall") {
                try Installer(game: game, report: report).uninstall()
            } else if let list = value("--install")?.split(separator: ",") {
                let parts = Parts(engine: list.contains("engine"), ua: list.contains("ua"), aid: list.contains("aid"), hd: list.contains("hd"))
                let installer = Installer(game: game, archives: value("--archives").map { URL(fileURLWithPath: $0) }, report: report)
                if let warning = try installer.install(parts) {
                    print("WARNING", warning)
                    exit(2)
                }
            }
            print("OK")
        } catch {
            print("ERROR", error.localizedDescription)
            exit(1)
        }
    }

    /// Draws the window into a PNG file, to look at it without a screen.
    @MainActor
    private static func picture(_ file: String) {
        _ = NSApplication.shared
        let view = NSHostingView(rootView: ContentView())
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: file))
    }
}
