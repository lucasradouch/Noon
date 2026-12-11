//
//  AppDelegate.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusBarMenu: StatusBarMenu?
    private var backupScheduler: BackupScheduler?
    var backupStore: BackupStore? {
        didSet {
            if let backupStore = backupStore {
                setupWithBackupStore(backupStore)
            }
        }
    }
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Set the app to run in the menu bar only
        NSApp.setActivationPolicy(.accessory)
        AppNotifications.prepare()
        
        // Initialize the backup store
        let store = BackupStore()
        backupStore = store
        
        // Initialize the menu bar
        statusBarMenu = StatusBarMenu(backupStore: store)
        
        // Initialize and start the backup scheduler
        if let statusBarMenu = statusBarMenu {
            backupScheduler = BackupScheduler(backupStore: store, statusBarMenu: statusBarMenu)
        }
    }
    
    private func setupWithBackupStore(_ backupStore: BackupStore) {
        // Any additional setup with the backup store can go here
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        backupScheduler?.stop()
    }
}

// Environment key for BackupStore
private struct BackupStoreKey: EnvironmentKey {
    static let defaultValue: BackupStore? = nil
}

extension EnvironmentValues {
    var backupStore: BackupStore? {
        get { self[BackupStoreKey.self] }
        set { self[BackupStoreKey.self] = newValue }
    }
}
