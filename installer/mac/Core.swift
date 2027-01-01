// The work of the installer, without the window: see windows/arcanum-setup.iss,
// which does the same and keeps the same files in <game>/arcanum-setup:
//   files.txt     files it put into the game folder ("/" at the end: a bundle)
//   backup/       what these files replaced, put back on uninstall
//   versions.ini  what is installed
import AppKit
import CryptoKit
import Foundation

let ukrainian = (ProcessInfo.processInfo.environment["SETUP_LANG"] ?? Locale.preferredLanguages.first ?? "en").hasPrefix("uk")
func L(_ en: String, _ uk: String) -> String { ukrainian ? uk : en }

struct Failure: LocalizedError {
    let text: String
    init(_ text: String) { self.text = text }
    var errorDescription: String? { text }
}

struct Parts {
    var engine = true
    var ua = ukrainian
    var aid = false
    var hd = false
}

struct Asset {
    let name, url, sha, version: String
}

/// Text of the step and how much of it is done, nil when unknown.
typealias Progress = (String, Double?) -> Void

let engineApp = "Arcanum Community Edition.app"
private let fm = FileManager.default

func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }

func isDirectory(_ url: URL) -> Bool {
    var dir: ObjCBool = false
    return fm.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
}

func isGame(_ url: URL) -> Bool {
    exists(url.appendingPathComponent("arcanum1.dat")) && exists(url.appendingPathComponent("tig.dat"))
}

func findGame() -> URL? {
    let home = fm.homeDirectoryForCurrentUser
    return [URL(fileURLWithPath: "/Applications/Arcanum"), home.appendingPathComponent("Applications/Arcanum"),
            home.appendingPathComponent("Games/Arcanum")].first(where: isGame)
}

@discardableResult
func run(_ tool: String, _ args: [String]) throws -> String {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = args
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let text = String(decoding: data, as: UTF8.self)
    if process.terminationStatus != 0 {
        throw Failure("\((tool as NSString).lastPathComponent): \(text.suffix(600))")
    }
    return text
}

func needSpace(_ dir: URL, _ megabytes: Int64) throws {
    let values = try? dir.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    if let free = values?.volumeAvailableCapacityForImportantUsage, free > 0, free < megabytes * 1_048_576 {
        throw Failure(L("Not enough free disk space: \(megabytes) MB needed.", "Замало місця на диску: потрібно \(megabytes) МБ."))
    }
}

// MARK: - GitHub

final class Downloader: NSObject, URLSessionDownloadDelegate {
    private let target: URL
    private let report: (Double?) -> Void
    private var result: Result<Void, Error>?
    private let done = DispatchSemaphore(value: 0)

    private init(_ target: URL, _ report: @escaping (Double?) -> Void) {
        self.target = target
        self.report = report
    }

    static func get(_ url: String, to target: URL, _ report: @escaping (Double?) -> Void) throws {
        let me = Downloader(target, report)
        let session = URLSession(configuration: .ephemeral, delegate: me, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        session.downloadTask(with: URL(string: url)!).resume()
        me.done.wait()
        try me.result!.get()
    }

    func urlSession(_: URLSession, downloadTask _: URLSessionDownloadTask, didWriteData _: Int64, totalBytesWritten done: Int64, totalBytesExpectedToWrite all: Int64) {
        report(all > 0 ? Double(done) / Double(all) : nil)
    }

    func urlSession(_: URLSession, downloadTask task: URLSessionDownloadTask, didFinishDownloadingTo file: URL) {
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 403 || status == 429 {
            result = .failure(Failure(L("GitHub allows a limited number of requests an hour from one internet address, and they have run out. Try again in an hour.",
                                        "GitHub дозволяє обмежену кількість запитів на годину з однієї інтернет-адреси, і вона вичерпана. Спробуйте ще раз за годину.")))
        } else if status != 200 {
            result = .failure(Failure("GitHub: \(status)"))
        } else {
            result = Result {
                try? fm.removeItem(at: target)
                try fm.moveItem(at: file, to: target)
            }
        }
    }

    func urlSession(_: URLSession, task _: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            result = .failure(Failure(L("Could not download from GitHub: ", "Не вдалося завантажити з GitHub: ") + error.localizedDescription))
        }
        done.signal()
    }
}

func sha256(_ url: URL) throws -> String {
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    var hash = SHA256()
    while try autoreleasepool(invoking: {
        guard let data = try file.read(upToCount: 8 << 20), !data.isEmpty else { return false }
        hash.update(data: data)
        return true
    }) {}
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
}

// MARK: - Installing

final class Installer {
    let game: URL
    let temp: URL
    let archives: URL?
    let report: Progress
    private var owned = Set<String>()

    private var state: URL { game.appendingPathComponent("arcanum-setup") }
    private var backup: URL { state.appendingPathComponent("backup") }
    private var config: URL { game.appendingPathComponent("HighRes/config.ini") }

    /// `archives`: a folder with release archives to use instead of downloading.
    init(game: URL, archives: URL? = nil, report: @escaping Progress) {
        self.game = game
        self.archives = archives
        self.report = report
        temp = fm.temporaryDirectory.appendingPathComponent("arcanum-setup-\(UUID().uuidString)")
        if let text = try? String(contentsOf: state.appendingPathComponent("files.txt"), encoding: .utf8) {
            owned = Set(text.split(whereSeparator: \.isNewline).map(String.init))
        }
    }

    deinit { try? fm.removeItem(at: temp) }

    var isInstalled: Bool { exists(state.appendingPathComponent("versions.ini")) }
    var hasUap: Bool { exists(game.appendingPathComponent("Arcanum5.dat")) }

    func version(_ key: String) -> String {
        let text = (try? String(contentsOf: state.appendingPathComponent("versions.ini"), encoding: .utf8)) ?? ""
        for line in text.split(whereSeparator: \.isNewline) where line.hasPrefix(key + "=") {
            return String(line.dropFirst(key.count + 1))
        }
        return ""
    }

    private func setVersion(_ key: String, _ value: String) throws {
        let file = state.appendingPathComponent("versions.ini")
        var lines = ((try? String(contentsOf: file, encoding: .utf8)) ?? "[installed]").split(whereSeparator: \.isNewline).map(String.init)
        lines.removeAll { $0.hasPrefix(key + "=") }
        lines.append("\(key)=\(value)")
        try fm.createDirectory(at: state, withIntermediateDirectories: true)
        try (lines.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    private func saveOwned() throws {
        try fm.createDirectory(at: state, withIntermediateDirectories: true)
        try (owned.sorted().joined(separator: "\n") + "\n").write(to: state.appendingPathComponent("files.txt"), atomically: true, encoding: .utf8)
    }

    func checkNotRunning() throws {
        let root = game.resolvingSymlinksInPath().path + "/"
        for app in NSWorkspace.shared.runningApplications {
            if let path = app.executableURL?.resolvingSymlinksInPath().path, path.hasPrefix(root) {
                throw Failure(L("The game is running. Close it and try again.", "Гра запущена. Закрийте її та спробуйте ще раз."))
            }
        }
    }

    // MARK: Copying with a way back

    private func copyOver(_ source: URL, _ target: URL) throws {
        do {
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if exists(target) {
                try fm.removeItem(at: target)
            }
            try fm.copyItem(at: source, to: target)
        } catch {
            throw Failure(L("Could not write ", "Не вдалося записати ") + target.path + ": " + error.localizedDescription)
        }
    }

    /// Keeps the player's own file, once: what we put there ourselves is not it.
    private func backUp(_ rel: String) throws {
        let name = rel.hasSuffix("/") ? String(rel.dropLast()) : rel
        let file = game.appendingPathComponent(name)
        let copy = backup.appendingPathComponent(name)
        if exists(file), !owned.contains(rel), !exists(copy) {
            try copyOver(file, copy)
        }
    }

    private func install(_ source: URL, _ rel: String) throws {
        try backUp(rel)
        // Listed first: a file that was interrupted halfway is ours too.
        owned.insert(rel)
        try copyOver(source, game.appendingPathComponent(rel))
    }

    private func installTree(_ source: URL, _ rel: String) throws {
        for item in try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
            let name = rel + "/" + item.lastPathComponent
            if item.lastPathComponent == ".DS_Store" { continue }
            if isDirectory(item) {
                try installTree(item, name)
            } else {
                try install(item, name)
            }
        }
    }

    /// Game folders go where they belong, notes and licenses to our own folder.
    private func installPackage(_ source: URL) throws {
        for item in try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
            let name = item.lastPathComponent
            if name == ".DS_Store" || name == "no-UAP" || name == "AID" { continue }
            if name.hasSuffix(".app") {
                // Whole: two versions mixed in one bundle break its signature.
                try install(item, name + "/")
            } else if name == "licenses" {
                try installTree(item, "arcanum-setup/licenses")
            } else if isDirectory(item) {
                try installTree(item, name)
            } else {
                try install(item, "arcanum-setup/" + name)
            }
        }
    }

    /// The archives hold one folder with the version in its name.
    private func packageDir(_ dir: URL) throws -> URL {
        let inside = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        return inside.first { isDirectory($0) && $0.lastPathComponent != "__MACOSX" } ?? dir
    }

    // MARK: Releases

    private func release(_ repo: String, _ filter: String) throws -> [Asset] {
        let file = temp.appendingPathComponent(repo + ".json")
        report(L("Looking for the newest versions…", "Шукаємо останні версії…"), nil)
        try Downloader.get("https://api.github.com/repos/lu4nik/\(repo)/releases/latest", to: file) { _ in }
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
        let version = json?["tag_name"] as? String ?? "?"
        let found = (json?["assets"] as? [[String: Any]] ?? []).compactMap { a -> Asset? in
            guard let name = a["name"] as? String, name.contains(filter), name.hasSuffix(".zip"),
                  !name.contains("/"), !name.contains(".."),
                  let url = a["browser_download_url"] as? String, url.hasPrefix("https://github.com/lu4nik/\(repo)/releases/download/"),
                  let digest = a["digest"] as? String, digest.hasPrefix("sha256:") else { return nil }
            return Asset(name: name, url: url, sha: String(digest.dropFirst(7)), version: version)
        }
        if found.isEmpty {
            throw Failure(L("No files found in the newest release of ", "В останньому релізі немає потрібних файлів: ") + repo)
        }
        return found
    }

    private func fetch(_ asset: Asset) throws -> URL {
        if let local = archives?.appendingPathComponent(asset.name), exists(local), try sha256(local) == asset.sha {
            return local
        }
        let file = temp.appendingPathComponent(asset.name)
        let text = L("Downloading ", "Завантаження: ") + asset.name
        report(text, 0)
        try Downloader.get(asset.url, to: file) { self.report(text, $0) }
        report(L("Checking ", "Перевірка: ") + asset.name, nil)
        if try sha256(file) != asset.sha {
            throw Failure(asset.name + L(": the download is damaged. Try again.", ": файл завантажився з помилкою. Спробуйте ще раз."))
        }
        return file
    }

    private func unpack(_ archive: URL, _ dir: URL) throws {
        report(L("Unpacking ", "Розпакування: ") + archive.lastPathComponent, nil)
        try run("/usr/bin/ditto", ["-x", "-k", archive.path, dir.path])
    }

    // MARK: The parts

    private func installEngine(_ dir: URL, withUa: Bool) throws {
        // An update keeps the player's settings. So does the button chart,
        // which a translation replaces with its own.
        if exists(game.appendingPathComponent(engineApp)) {
            if exists(config) {
                try? fm.removeItem(at: dir.appendingPathComponent("HighRes/config.ini"))
            }
            if exists(game.appendingPathComponent("HighRes/gamepad.bmp")), !withUa {
                try? fm.removeItem(at: dir.appendingPathComponent("HighRes/gamepad.bmp"))
            }
        }
        try installPackage(dir)
        try run("/usr/bin/codesign", ["--verify", "--deep", game.appendingPathComponent(engineApp).path])
    }

    private func installUa(_ dir: URL, aid: Bool) throws {
        let proto = game.appendingPathComponent("data/proto")
        if version("ua").isEmpty, exists(proto) {
            // The game keeps characters built from the English rules here. It
            // builds them anew, but the files of its own that the translation
            // replaces have to be kept first.
            for file in (try? fm.contentsOfDirectory(atPath: dir.appendingPathComponent("data/proto").path)) ?? [] {
                try backUp("data/proto/" + file)
            }
            try fm.removeItem(at: proto)
        }
        try installPackage(dir)
        if !hasUap {
            try installPackage(dir.appendingPathComponent("no-UAP"))
        }
        if aid {
            try installPackage(dir.appendingPathComponent("AID"))
        }
    }

    /// Sets the Lighting line of config.ini ("none" takes it out) and gives
    /// back what was there. Bytes, not text: there can be a path in the file.
    private func setLighting(_ value: String) throws -> String {
        guard let data = try? Data(contentsOf: config) else { return "" }
        let key = Data("Lighting=".utf8)
        let crlf = data.range(of: Data("\r\n".utf8)) != nil
        let end = Data((crlf ? "\r" : "").utf8)
        var lines = data.split(separator: 10, omittingEmptySubsequences: false).map { Data($0) }
        var was = "none"
        if let i = lines.firstIndex(where: { $0.starts(with: key) }) {
            was = String(decoding: lines[i].dropFirst(key.count), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if value == "none" {
                lines.remove(at: i)
            } else {
                lines[i] = key + Data(value.utf8) + end
            }
        } else if value != "none" {
            if lines.last?.isEmpty == true {
                lines.removeLast()
            } else if crlf, let last = lines.popLast() {
                lines.append(last + end)
            }
            lines.append(key + Data(value.utf8) + end)
            lines.append(Data())
        }
        try Data(lines.joined(separator: [10])).write(to: config)
        return was
    }

    private func installHd(_ assets: [Asset]) throws {
        let was = version("hd")
        let pack = game.appendingPathComponent("lit25d_hd")
        if was == assets[0].version, exists(pack.appendingPathComponent("sprites.dat")) {
            return
        }
        try needSpace(game, 6800)
        // A pack the player unpacked by hand stays when we are uninstalled.
        if was.isEmpty, exists(pack) || exists(game.appendingPathComponent("data/art/tween")) {
            try setVersion("hd-keep", "1")
        }
        // Marked before the work: uninstalling removes a half of it too.
        try setVersion("hd", "incomplete")
        for asset in assets {
            let archive = try fetch(asset)
            try unpack(archive, game)
            if archive.path.hasPrefix(temp.path) {
                try? fm.removeItem(at: archive)
            }
        }
        // HD is drawn with the lighting only. Once: later it is the player's.
        if was.isEmpty || was == "incomplete" {
            let light = try setLighting("1")
            if version("lighting").isEmpty {
                try setVersion("lighting", light)
            }
        }
        try setVersion("hd", assets[0].version)
    }

    /// Gives back a warning when everything but the HD pack is in place.
    func install(_ parts: Parts) throws -> String? {
        if !isGame(game) {
            throw Failure(L("Arcanum is not in this folder.", "У цій теці немає Arcanum."))
        }
        if !parts.engine, !parts.ua, !parts.hd {
            throw Failure(L("Choose at least one item.", "Виберіть хоча б щось одне."))
        }
        if parts.hd, !parts.engine, !exists(game.appendingPathComponent(engineApp)) {
            throw Failure(L("HD graphics works only with the arcanum-ce engine. Choose the engine too.", "HD-графіка працює лише з рушієм arcanum-ce. Виберіть і рушій."))
        }
        try checkNotRunning()
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)

        // Nothing in the game changes until all of this is here.
        var engine: (URL, String)?
        var ua: (URL, String)?
        var hd: [Asset] = []
        if parts.engine {
            let asset = try release("arcanum-ce", "arcanum-ce-macos")[0]
            let dir = temp.appendingPathComponent("engine")
            try unpack(try fetch(asset), dir)
            engine = (try packageDir(dir), asset.version)
        }
        if parts.ua {
            let asset = try release("arcanum-ua", "arcanum-ua-")[0]
            let dir = temp.appendingPathComponent("ua")
            try unpack(try fetch(asset), dir)
            ua = (try packageDir(dir), asset.version)
        }
        if parts.hd {
            hd = try release("arcanum-hd", "arcanum-hd-")
        }

        report(L("Copying files…", "Копіювання файлів…"), nil)
        do {
            defer { try? saveOwned() }
            if let (dir, version) = engine {
                try installEngine(dir, withUa: parts.ua)
                try setVersion("engine", version)
            }
            if let (dir, version) = ua {
                try installUa(dir, aid: parts.aid)
                try setVersion("ua", version)
            }
        }
        // Gigabytes: when they fail, the rest is still a finished installation.
        if parts.hd {
            do {
                try installHd(hd)
            } catch {
                return L("HD graphics was not installed: ", "HD-графіку не встановлено: ") + error.localizedDescription + "\n\n"
                    + L("Everything else is in place. Press Install again to retry.", "Усе інше вже на місці. Щоб спробувати ще раз, натисніть «Встановити».")
            }
        }
        return nil
    }

    // MARK: Uninstalling

    private func restore(_ rel: String) throws {
        for item in try fm.contentsOfDirectory(at: backup.appendingPathComponent(rel), includingPropertiesForKeys: nil) {
            let name = rel.isEmpty ? item.lastPathComponent : rel + "/" + item.lastPathComponent
            if isDirectory(item), !name.hasSuffix(".app") {
                try restore(name)
            } else {
                try copyOver(item, game.appendingPathComponent(name))
            }
        }
    }

    func uninstall() throws {
        try checkNotRunning()
        report(L("Removing…", "Видалення…"), nil)
        for rel in owned {
            let file = game.appendingPathComponent(rel)
            try? fm.removeItem(at: file)
            // Folders that are empty now; rmdir refuses the others.
            var dir = file.deletingLastPathComponent()
            while dir.path.count > game.path.count, rmdir(dir.path) == 0 {
                dir = dir.deletingLastPathComponent()
            }
        }
        if !version("hd").isEmpty, version("hd-keep").isEmpty {
            try? fm.removeItem(at: game.appendingPathComponent("lit25d_hd"))
            try? fm.removeItem(at: game.appendingPathComponent("data/art/tween"))
        }
        // A config.ini of the player's own is still here: only our line goes back.
        let light = version("lighting")
        if !light.isEmpty, light != "1" {
            _ = try setLighting(light)
        }
        // Characters built from the translated rules: the game builds them anew.
        if !version("ua").isEmpty {
            try? fm.removeItem(at: game.appendingPathComponent("data/proto"))
        }
        if exists(backup) {
            try restore("")
        }
        try fm.removeItem(at: state)
    }

    // MARK: The game itself

    /// Unpacks the game from the GOG installer for Windows.
    static func unpackGame(_ setup: URL, to game: URL, report: @escaping Progress) throws {
        if exists(game), !((try? fm.contentsOfDirectory(atPath: game.path))?.filter { $0 != ".DS_Store" }.isEmpty ?? false) {
            throw Failure(L("This folder is not empty: ", "Ця тека не порожня: ") + game.path)
        }
        let parent = game.deletingLastPathComponent()
        try needSpace(parent, 3000)
        guard let tool = Bundle.main.url(forResource: "innoextract", withExtension: nil) else {
            throw Failure("innoextract?")
        }
        report(L("Unpacking the game…", "Розпакування гри…"), nil)
        // Next to its place, so that the last step is only a rename.
        let work = parent.appendingPathComponent(".arcanum-setup-\(UUID().uuidString)")
        do {
            try fm.createDirectory(at: work, withIntermediateDirectories: true)
        } catch {
            throw Failure(L("Could not write to ", "Не вдалося записати в ") + parent.path + ": " + error.localizedDescription)
        }
        defer { try? fm.removeItem(at: work) }
        try run(tool.path, ["--silent", "--exclude-temp", "--output-dir", work.path, setup.path])
        guard let found = [work, work.appendingPathComponent("app"), work.appendingPathComponent("game")].first(where: isGame) else {
            throw Failure(L("There is no Arcanum in this installer.", "У цьому інсталяторі немає Arcanum."))
        }
        for junk in ["app", "tmp", "commonappdata", "__redist", "__support"] {
            try? fm.removeItem(at: found.appendingPathComponent(junk))
        }
        try? fm.removeItem(at: game)
        try fm.moveItem(at: found, to: game)
    }
}
