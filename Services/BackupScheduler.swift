//
//  BackupScheduler.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import Foundation

class BackupScheduler {
    private var timer: Timer?
    private weak var backupStore: BackupStore?
    private weak var statusBarMenu: StatusBarMenu?
    private var lastBackupTimes: [UUID: Date] = [:]
    
    init(backupStore: BackupStore, statusBarMenu: StatusBarMenu) {
        self.backupStore = backupStore
        self.statusBarMenu = statusBarMenu
        startScheduler()
    }
    
    func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    private func startScheduler() {
        // Check every minute for backups that need to run and update status
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.performMinuteCheck()
        }
        timer?.tolerance = 1
        
        // Also check status immediately on startup
        updateBackupStatuses()
    }
    
    private func performMinuteCheck() {
        updateBackupStatuses()
        checkScheduledBackups()
    }
    
    private func checkScheduledBackups() {
        guard let backupStore = backupStore else { return }
        
        let now = Date()
        let calendar = Calendar.current
        
        for backup in backupStore.backupItems {
            guard backup.isEnabled else { continue }
            
            switch backup.schedule.frequency {
            case .manual:
                continue // Skip manual backups
                
            case .daily:
                if shouldRunDailyBackup(backup, now: now, calendar: calendar) {
                    if shouldRunBackupNow(backup, now: now) {
                        performBackup(backup)
                    }
                }
                
            case .weekly:
                if shouldRunWeeklyBackup(backup, now: now, calendar: calendar) {
                    if shouldRunBackupNow(backup, now: now) {
                        performBackup(backup)
                    }
                }
            }
        }
    }
    
    private func shouldRunDailyBackup(_ backup: BackupItem, now: Date, calendar: Calendar) -> Bool {
        let scheduleComponents = calendar.dateComponents([.hour, .minute], from: backup.schedule.time)
        let nowComponents = calendar.dateComponents([.hour, .minute], from: now)
        
        return scheduleComponents.hour == nowComponents.hour &&
               scheduleComponents.minute == nowComponents.minute
    }
    
    private func shouldRunWeeklyBackup(_ backup: BackupItem, now: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: now)
        
        guard backup.schedule.daysOfWeek.contains(weekday) else { 
            return false 
        }
        
        return shouldRunDailyBackup(backup, now: now, calendar: calendar)
    }
    
    private func shouldRunBackupNow(_ backup: BackupItem, now: Date) -> Bool {
        // Check if we've already run this backup in the last minute
        if let lastRun = lastBackupTimes[backup.id] {
            let timeSinceLastRun = now.timeIntervalSince(lastRun)
            if timeSinceLastRun < 60 { // Less than 60 seconds ago
                return false
            }
        }
        
        // Record this run time
        lastBackupTimes[backup.id] = now
        return true
    }
    
    private func performBackup(_ backup: BackupItem) {
        backupStore?.runBackup(backup)
    }
    
    private func updateBackupStatuses() {
        backupStore?.updateBackupStatuses()
    }
    
    deinit {
        stop()
    }
} 