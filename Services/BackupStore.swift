//
//  BackupStore.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import AppKit
import Foundation
import SwiftUI
import UserNotifications

class BackupStore: ObservableObject {
    // Backups managed in the app
    @Published var backupItems: [BackupItem] = {
        if let data = UserDefaults.standard.data(forKey: "backupItems"),
           let savedBackups = try? JSONDecoder().decode([BackupItem].self, from: data) {
            return savedBackups
        } else {
            return []
        }
    }() {
        didSet {
            saveBackups()
            NotificationCenter.default.post(name: Notification.Name("BackupsUpdated"), object: nil)
        }
    }

    // Sound settings
    @Published var soundSettings: SoundSettings = {
        if let data = UserDefaults.standard.data(forKey: "soundSettings"),
           let savedSettings = try? JSONDecoder().decode(SoundSettings.self, from: data) {
            return savedSettings
        } else {
            return SoundSettings()
        }
    }() {
        didSet {
            saveSoundSettings()
        }
    }

    // Notification settings
    @Published var notificationSettings: NotificationSettings = {
        if let data = UserDefaults.standard.data(forKey: "notificationSettings"),
           let savedSettings = try? JSONDecoder().decode(NotificationSettings.self, from: data) {
            return savedSettings
        } else {
            return NotificationSettings()
        }
    }() {
        didSet {
            saveNotificationSettings()
        }
    }

    @Published var logEntries: [String] = []

    init() {
        if soundSettings.soundVolume <= 1 {
            soundSettings.soundVolume *= 100
        }
        logEntries = AppLog.load()
    }

    // Save backups to UserDefaults
    private func saveBackups() {
        if let backupsData = try? JSONEncoder().encode(backupItems) {
            UserDefaults.standard.set(backupsData, forKey: "backupItems")
        }
    }

    // Save sound settings to UserDefaults
    private func saveSoundSettings() {
        if let soundSettingsData = try? JSONEncoder().encode(soundSettings) {
            UserDefaults.standard.set(soundSettingsData, forKey: "soundSettings")
        }
    }

    // Save notification settings to UserDefaults
    private func saveNotificationSettings() {
        if let settingsData = try? JSONEncoder().encode(notificationSettings) {
            UserDefaults.standard.set(settingsData, forKey: "notificationSettings")
        }
    }

    // Load backups from a file
    func loadCommandsFromFile() -> ProfileResult {
        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false
        openPanel.canChooseFiles = true
        openPanel.prompt = "Import"

        guard openPanel.runModal() == .OK, let url = openPanel.url else { return .cancelled }
        do {
            let loadedData = try JSONDecoder().decode(SavedData.self, from: Data(contentsOf: url))
            backupItems = loadedData.backupItems
            soundSettings = loadedData.soundSettings
            notificationSettings = loadedData.notificationSettings
            return .success
        } catch {
            return .failed
        }
    }

    func saveCommandsToFile() -> ProfileResult {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.json]
        savePanel.nameFieldStringValue = "noon_profile.json"
        savePanel.prompt = "Export"
        guard savePanel.runModal() == .OK, let url = savePanel.url else { return .cancelled }
        let savedData = SavedData(backupItems: backupItems, soundSettings: soundSettings, notificationSettings: notificationSettings)
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(savedData).write(to: url)
            return .success
        } catch {
            return .failed
        }
    }

    // Add a new log entry
    func addToLog(backupName: String, success: Bool, error: String? = nil) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MM/dd/yy HH:mm:ss"
        let timestamp = dateFormatter.string(from: Date())
        let logEntry: String
        
        if success {
            logEntry = "\(timestamp) - Successfully executed: \(backupName)"
        } else {
            logEntry = "\(timestamp) - Failed to execute: \(backupName): \(error ?? "Unknown error")"
        }
        
        logEntries.append(logEntry)
        AppLog.keep(&logEntries)
        if soundSettings.playSounds {
            SystemFeedback.play(success: success)
        }
        AppNotifications.post(
            enabled: notificationSettings.showNotifications,
            title: success ? "Backup finished" : "Backup failed",
            body: success ? backupName : (error ?? backupName)
        )
    }

    // Clear all log entries
    func clearLog() {
        logEntries.removeAll()
        AppLog.save(logEntries)
    }

    private func reportActivity(_ signal: String) {
        NotificationCenter.default.post(
            name: Notification.Name("BackupActivityChanged"),
            object: nil,
            userInfo: ["signal": signal]
        )
    }

    @Published private(set) var runningBackupIDs: Set<UUID> = []
    private var statusRefreshGeneration = 0

    func runBackup(_ backup: BackupItem) {
        guard !runningBackupIDs.contains(backup.id) else { return }

        if let problem = accessProblem(for: backup) {
            addToLog(backupName: backup.name, success: false, error: problem)
            setStatus(.offline, for: backup.id)
            reportActivity("failure")
            return
        }

        let destinationURL = URL(fileURLWithPath: backup.destinationPath)

        runningBackupIDs.insert(backup.id)
        NotificationCenter.default.post(name: Notification.Name("BackupActivityChanged"), object: nil)

        let sourcePath = backup.sourcePath.hasSuffix("/") ? backup.sourcePath : backup.sourcePath + "/"
        let sourceFolderName = URL(fileURLWithPath: backup.sourcePath).lastPathComponent
        let destPath = destinationURL.appendingPathComponent("\(sourceFolderName) (Noon Backup)").path + "/"
        let backupName = backup.name
        let backupID = backup.id

        DispatchQueue.global(qos: .utility).async {
            let outcome = BackupStore.copyWithRsync(from: sourcePath, to: destPath)
            DispatchQueue.main.async {
                self.runningBackupIDs.remove(backupID)
                if outcome.success {
                    self.addToLog(backupName: backupName, success: true)
                    self.updateLastBackupDate(for: backupID)
                } else {
                    self.addToLog(backupName: backupName, success: false, error: outcome.message)
                    if let item = self.backupItems.first(where: { $0.id == backupID }),
                       self.accessProblem(for: item) != nil {
                        self.setStatus(.offline, for: backupID)
                    }
                }
                self.updateBackupStatuses()
                self.reportActivity(outcome.success ? "success" : "failure")
            }
        }
    }

    private static func copyWithRsync(from source: String, to destination: String) -> (success: Bool, message: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/rsync")
        process.arguments = ["-av", "--delete", source, destination]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            let outputData = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                return (true, "")
            }
            let output = String(data: outputData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let detail = output.isEmpty ? "exit code \(process.terminationStatus)" : output
            return (false, "rsync failed (\(detail))")
        } catch {
            return (false, "Failed to execute rsync: \(error.localizedDescription)")
        }
    }

    func accessProblem(for backup: BackupItem) -> String? {
        if folderProblem(backup.sourcePath, writable: false) != nil {
            return "Source folder isn't accessible."
        }
        if folderProblem(backup.destinationPath, writable: true) != nil {
            return "Destination folder isn't accessible."
        }
        return nil
    }

    private func folderProblem(_ path: String, writable: Bool) -> String? {
        guard !path.isEmpty else { return "missing" }
        var isDirectory: ObjCBool = false
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return "missing"
        }
        guard fileManager.isReadableFile(atPath: path) else { return "unreadable" }
        if writable && !fileManager.isWritableFile(atPath: path) {
            return "unwritable"
        }
        return nil
    }

    func validateBackupPaths(_ backup: BackupItem) -> Bool {
        accessProblem(for: backup) == nil
    }

    // Add method to update backup's last backup date
    func updateLastBackupDate(for backupId: UUID) {
        if let index = backupItems.firstIndex(where: { $0.id == backupId }) {
            var updatedBackup = backupItems[index]
            updatedBackup.lastBackupDate = Date()
            backupItems[index] = updatedBackup
        }
    }

    // Add method to validate backup before running
    func validateBackup(_ backup: BackupItem) -> Bool {
        guard !backup.sourcePath.isEmpty && !backup.destinationPath.isEmpty else {
            return false
        }
        
        return validateBackupPaths(backup)
    }

    private func setStatus(_ status: BackupStatus, for id: UUID) {
        statusRefreshGeneration += 1
        guard let index = backupItems.firstIndex(where: { $0.id == id }) else { return }
        guard backupItems[index].status != status else { return }
        backupItems[index].status = status
    }

    func updateBackupStatuses() {
        statusRefreshGeneration += 1
        let generation = statusRefreshGeneration
        let snapshot = backupItems

        DispatchQueue.global(qos: .utility).async {
            let updates = snapshot.map { backup -> (UUID, BackupStatus) in
                (backup.id, self.status(for: backup))
            }

            DispatchQueue.main.async {
                guard generation == self.statusRefreshGeneration else { return }
                var items = self.backupItems
                var changed = false
                for (id, status) in updates {
                    guard let index = items.firstIndex(where: { $0.id == id }) else { continue }
                    if items[index].status != status {
                        items[index].status = status
                        changed = true
                    }
                }
                if changed {
                    self.backupItems = items
                }
            }
        }
    }

    private func status(for backup: BackupItem) -> BackupStatus {
        guard validateBackup(backup) else { return .offline }
        let sourceURL = URL(fileURLWithPath: backup.sourcePath)
        let destinationURL = URL(fileURLWithPath: backup.destinationPath)
        return checkIfSynced(sourceURL: sourceURL, destinationURL: destinationURL) ? .backedUp : .ready
    }

    func checkIfSynced(sourceURL: URL, destinationURL: URL) -> Bool {
        let fileManager = FileManager.default
        
        // Check if both directories exist
        guard fileManager.fileExists(atPath: sourceURL.path) else {
            return false
        }
        
        // Use the proper backup destination structure
        let sourceFolderName = sourceURL.lastPathComponent
        let backupFolderName = "\(sourceFolderName) (Noon Backup)"
        let actualDestinationURL = destinationURL.appendingPathComponent(backupFolderName)
        
        guard fileManager.fileExists(atPath: actualDestinationURL.path) else {
            return false
        }
        
        do {
            // Get the contents of both directories recursively
            let sourceFiles = try getAllFiles(in: sourceURL)
            let destinationFiles = try getAllFiles(in: actualDestinationURL)
            
            // Check if the number of files is the same
            if sourceFiles.count != destinationFiles.count {
                return false
            }
            
            // Compare each file in the source with the destination
            for sourceFile in sourceFiles {
                let relativePath = sourceFile.path.replacingOccurrences(of: sourceURL.path + "/", with: "")
                let destinationFile = actualDestinationURL.appendingPathComponent(relativePath)
                
                // Check if the file exists in the destination
                guard fileManager.fileExists(atPath: destinationFile.path) else {
                    return false
                }
                
                // Compare file attributes (modification date and size)
                let sourceAttributes = try fileManager.attributesOfItem(atPath: sourceFile.path)
                let destinationAttributes = try fileManager.attributesOfItem(atPath: destinationFile.path)
                
                // Check file size first (faster than date comparison)
                if let sourceSize = sourceAttributes[.size] as? Int64,
                   let destinationSize = destinationAttributes[.size] as? Int64 {
                    if sourceSize != destinationSize {
                        return false
                    }
                }
                
                // Compare modification dates
                if let sourceModificationDate = sourceAttributes[.modificationDate] as? Date,
                   let destinationModificationDate = destinationAttributes[.modificationDate] as? Date {
                    // Allow for small time differences (1 second tolerance)
                    let timeDifference = abs(sourceModificationDate.timeIntervalSince(destinationModificationDate))
                    if timeDifference > 1.0 {
                        return false
                    }
                }
            }
            
            return true // All files are synced
        } catch {
            print("Error checking sync status: \(error)")
            return false
        }
    }
    
    private func getAllFiles(in directory: URL) throws -> [URL] {
        let fileManager = FileManager.default
        var allFiles: [URL] = []
        
        let enumerator = fileManager.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        
        while let fileURL = enumerator?.nextObject() as? URL {
            let resourceValues = try fileURL.resourceValues(forKeys: [.isRegularFileKey])
            if resourceValues.isRegularFile == true {
                allFiles.append(fileURL)
            }
        }
        
        return allFiles
    }
    
}

// Models
struct BackupItem: Identifiable, Codable {
    let id: UUID
    var name: String
    var sourcePath: String
    var destinationPath: String
    var schedule: BackupSchedule
    var lastBackupDate: Date?
    var isEnabled: Bool
    var status: BackupStatus
    
    init(name: String = "New Backup",
         sourcePath: String = "",
         destinationPath: String = "",
         schedule: BackupSchedule = BackupSchedule(),
         isEnabled: Bool = true,
         status: BackupStatus = .ready) {
        self.id = UUID()
        self.name = name
        self.sourcePath = sourcePath
        self.destinationPath = destinationPath
        self.schedule = schedule
        self.isEnabled = isEnabled
        self.status = status
    }
}

struct SoundSettings: Codable {
    var playSounds: Bool = true
    var soundVolume: Double = 50
}

struct NotificationSettings: Codable {
    var showNotifications: Bool = true
}

struct SavedData: Codable {
    let backupItems: [BackupItem]
    let soundSettings: SoundSettings
    var notificationSettings: NotificationSettings

    init(backupItems: [BackupItem], soundSettings: SoundSettings, notificationSettings: NotificationSettings = NotificationSettings()) {
        self.backupItems = backupItems
        self.soundSettings = soundSettings
        self.notificationSettings = notificationSettings
    }

    enum CodingKeys: String, CodingKey {
        case backupItems, soundSettings, notificationSettings
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        backupItems = try container.decode([BackupItem].self, forKey: .backupItems)
        soundSettings = try container.decode(SoundSettings.self, forKey: .soundSettings)
        notificationSettings = try container.decodeIfPresent(NotificationSettings.self, forKey: .notificationSettings) ?? NotificationSettings()
    }
}

struct BackupSchedule: Codable {
    var frequency: BackupFrequency
    var time: Date
    var daysOfWeek: Set<Int>  // 1-7 representing Sunday-Saturday
    
    init(frequency: BackupFrequency = .daily,
         time: Date = Date(),
         daysOfWeek: Set<Int> = [2,3,4,5,6]) {  // Mon-Fri by default
        self.frequency = frequency
        self.time = time
        self.daysOfWeek = daysOfWeek
    }
}

enum BackupFrequency: String, Codable {
    case manual
    case daily
    case weekly
}

enum AppLog {
    static let limit = 300

    static func load() -> [String] {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8), !text.isEmpty else { return [] }
        return Array(text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init).suffix(limit))
    }

    static func save(_ entries: [String]) {
        let kept = entries.suffix(limit).joined(separator: "\n")
        try? kept.write(to: fileURL, atomically: true, encoding: .utf8)
    }

    static func keep(_ entries: inout [String]) {
        if entries.count > limit {
            entries.removeFirst(entries.count - limit)
        }
        save(entries)
    }

    private static var fileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Noon", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("log.txt")
    }
}

enum ProfileResult {
    case success
    case cancelled
    case failed
}

enum BackupStatus: String, Codable {
    case ready
    case backedUp
    case offline
}

enum SystemFeedback {
    static func play(success: Bool, volume: Float = 1) {
        let name = success ? "Glass" : "Basso"
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = min(max(volume, 0), 1)
        sound.play()
    }
}

enum NotificationAccess {
    case allowed
    case blocked
    case notDetermined
}

private final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}

enum AppNotifications {
    static func prepare() {
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
    }

    static func post(enabled: Bool, title: String, body: String) {
        guard enabled else { return }
        prepare()
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            let deliver = {
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            }
            switch access(from: settings) {
            case .allowed:
                deliver()
            case .notDetermined:
                DispatchQueue.main.async {
                    requestAccess { updated in
                        if updated == .allowed { deliver() }
                    }
                }
            case .blocked:
                break
            }
        }
    }

    static func requestAccess(completion: ((NotificationAccess) -> Void)? = nil) {
        let work = {
            prepare()
            let center = UNUserNotificationCenter.current()
            center.getNotificationSettings { settings in
                if access(from: settings) == .allowed {
                    DispatchQueue.main.async { completion?(.allowed) }
                    return
                }
                DispatchQueue.main.async {
                    let previous = NSApp.activationPolicy()
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                    center.requestAuthorization(options: [.alert, .sound]) { _, _ in
                        DispatchQueue.main.async {
                            if previous != .regular {
                                NSApp.setActivationPolicy(previous)
                            }
                            center.getNotificationSettings { updated in
                                let result = access(from: updated)
                                DispatchQueue.main.async { completion?(result) }
                            }
                        }
                    }
                }
            }
        }
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    static func askToEnable(completion: ((NotificationAccess) -> Void)? = nil) {
        currentAccess { before in
            if before == .allowed {
                openSystemSettings()
                completion?(.allowed)
                return
            }
            requestAccess { after in
                if after != .allowed {
                    openSystemSettings()
                }
                completion?(after)
            }
        }
    }

    static func currentAccess(completion: @escaping (NotificationAccess) -> Void) {
        prepare()
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async { completion(access(from: settings)) }
        }
    }

    static func access(from settings: UNNotificationSettings) -> NotificationAccess {
        if settings.authorizationStatus == .denied {
            return .blocked
        }
        let visible = settings.alertSetting == .enabled
            || settings.notificationCenterSetting == .enabled
            || settings.lockScreenSetting == .enabled
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return visible ? .allowed : .blocked
        case .notDetermined:
            return visible ? .allowed : .notDetermined
        case .denied:
            return .blocked
        @unknown default:
            return visible ? .allowed : .notDetermined
        }
    }

    static func openSystemSettings() {
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let encoded = bundleID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? bundleID
        let candidates = [
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(encoded)",
            "x-apple.systempreferences:com.apple.preference.notifications?id=\(encoded)",
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        ]
        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            if NSWorkspace.shared.open(url) { return }
        }
    }
} 