//
//  StatusBarMenu.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import AppKit
import SwiftUI

class StatusBarMenu: NSObject {
    let statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let backupStore: BackupStore
    private var preferencesWindow: NSWindow?
    private var baseIcon: NSImage?
    private var flashToken = 0

    init(backupStore: BackupStore) {
        self.backupStore = backupStore
        super.init()
        setupStatusBarButton()
        setupMenu()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(setupMenu),
            name: Notification.Name("BackupsUpdated"),
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(backupActivityChanged(_:)),
            name: Notification.Name("BackupActivityChanged"),
            object: nil
        )
    }

    private func setupStatusBarButton() {
        guard let button = statusBarItem.button else { return }
        baseIcon = Self.menuIcon(named: "MenuBarIcon", fallback: "clock")
        button.image = baseIcon
        button.imagePosition = .imageOnly
    }

    static func menuIcon(named name: String, fallback symbol: String) -> NSImage? {
        let icon = NSImage(named: name) ?? NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon?.isTemplate = true
        icon?.size = NSSize(width: 18, height: 18)
        return icon
    }

    static func tinted(_ image: NSImage, color: NSColor) -> NSImage {
        let result = NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        result.isTemplate = false
        return result
    }

    @objc private func setupMenu() {
        let menu = NSMenu()

        let statusItem = NSMenuItem(title: statusTitle(), action: nil, keyEquivalent: "")
        statusItem.isEnabled = false
        menu.addItem(statusItem)

        if !backupStore.backupItems.isEmpty {
            menu.addItem(NSMenuItem.separator())
        }

        for backup in backupStore.backupItems {
            let menuItem = NSMenuItem(title: backup.name, action: #selector(executeBackup(_:)), keyEquivalent: "")
            menuItem.representedObject = backup.id
            menuItem.target = self
            menuItem.isEnabled = !backupStore.runningBackupIDs.contains(backup.id)
            menu.addItem(menuItem)
        }

        menu.addItem(NSMenuItem.separator())

        let prefsItem = NSMenuItem(title: "Settings…", action: #selector(openPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        let quitItem = NSMenuItem(title: "Quit", action: #selector(NSApplication.shared.terminate), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusBarItem.menu = menu
    }

    private func statusTitle() -> String {
        if !backupStore.runningBackupIDs.isEmpty {
            return "Backing up…"
        }
        switch determineOverallStatus() {
        case .allBackedUp:
            return "All backed up"
        case .needsBackup:
            return "Backup due"
        case .hasErrors:
            return "A backup is offline"
        case .noBackups:
            return "No backups"
        }
    }

    @objc private func executeBackup(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let backup = backupStore.backupItems.first(where: { $0.id == id }) else { return }
        backupStore.runBackup(backup)
    }

    @objc private func backupActivityChanged(_ notification: Notification) {
        setupMenu()
        if !backupStore.runningBackupIDs.isEmpty {
            showRunning()
            return
        }
        if let signal = notification.userInfo?["signal"] as? String {
            blink(signal)
        }
    }

    private func showRunning() {
        flashToken += 1
        paint(.controlAccentColor)
    }

    private func blink(_ signal: String) {
        let color: NSColor
        switch signal {
        case "success": color = .systemGreen
        case "warning": color = .systemYellow
        default: color = .systemRed
        }
        flashToken += 1
        let token = flashToken
        paint(color)
        let steps: [(TimeInterval, Bool)] = [(0.16, false), (0.34, true), (1.15, false)]
        for step in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + step.0) { [weak self] in
                guard let self, self.flashToken == token else { return }
                if step.1 {
                    self.paint(color)
                } else if self.backupStore.runningBackupIDs.isEmpty {
                    self.restoreIcon()
                }
            }
        }
    }

    private func paint(_ color: NSColor) {
        guard let button = statusBarItem.button, let baseIcon else { return }
        button.image = Self.tinted(baseIcon, color: color)
        button.contentTintColor = color
    }

    private func restoreIcon() {
        statusBarItem.button?.contentTintColor = nil
        statusBarItem.button?.image = baseIcon
    }

    private enum OverallStatus {
        case allBackedUp
        case needsBackup
        case hasErrors
        case noBackups
    }

    private func determineOverallStatus() -> OverallStatus {
        guard !backupStore.backupItems.isEmpty else { return .noBackups }

        let enabledBackups = backupStore.backupItems.filter { $0.isEnabled }
        guard !enabledBackups.isEmpty else { return .noBackups }

        if enabledBackups.contains(where: { $0.status == .offline }) {
            return .hasErrors
        }
        return enabledBackups.allSatisfy { $0.status == .backedUp } ? .allBackedUp : .needsBackup
    }

    @objc private func openPreferences() {
        if let existingWindow = preferencesWindow {
            existingWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: AppConfig.preferencesWindowRect,
            styleMask: AppConfig.windowStyleMask,
            backing: .buffered,
            defer: false
        )
        window.title = AppConfig.windowTitle
        AppWindow.configure(window)
        window.contentView = NSHostingView(rootView: TabsView().environmentObject(backupStore))
        window.center()
        preferencesWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

enum AppWindow {
    static func configure(_ window: NSWindow) {
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.titlebarSeparatorStyle = .automatic
        if #available(macOS 26.0, *) {
            window.titlebarAppearsTransparent = true
            window.backgroundColor = .windowBackgroundColor
        }
    }
}
