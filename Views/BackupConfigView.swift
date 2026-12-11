//
//  BackupConfigView.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import SwiftUI

struct BackupConfigView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var backupStore: BackupStore
    
    let existingBackup: BackupItem?
    @State private var name: String
    @State private var sourcePath: String
    @State private var destinationPath: String
    @State private var frequency: BackupFrequency
    @State private var scheduleTime: Date
    @State private var selectedDays: Set<Int>
    @State private var isEnabled: Bool
    @State private var showingSourcePicker = false
    @State private var showingDestPicker = false
    
    init(backup: BackupItem? = nil) {
        self.existingBackup = backup
        
        if let backup = backup {
            // Editing existing backup
            _name = State(initialValue: backup.name)
            _sourcePath = State(initialValue: backup.sourcePath)
            _destinationPath = State(initialValue: backup.destinationPath)
            _frequency = State(initialValue: backup.schedule.frequency)
            _scheduleTime = State(initialValue: backup.schedule.time)
            _selectedDays = State(initialValue: backup.schedule.daysOfWeek)
            _isEnabled = State(initialValue: backup.isEnabled)
        } else {
            // Creating new backup
            _name = State(initialValue: "")
            _sourcePath = State(initialValue: "")
            _destinationPath = State(initialValue: "")
            _frequency = State(initialValue: .daily)
            _scheduleTime = State(initialValue: Date())
            _selectedDays = State(initialValue: [2,3,4,5,6]) // Mon-Fri
            _isEnabled = State(initialValue: true)
        }
    }
    
    private func browseSource() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        
        if panel.runModal() == .OK {
            if let url = panel.url {
                sourcePath = url.path
            }
        }
    }
    
    private func browseDestination() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        
        if panel.runModal() == .OK {
            if let url = panel.url {
                destinationPath = url.path
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Backup Config")
                .font(.title)
                .padding(.top)
            
            Form {
                Section("Basic Settings") {
                    VStack(alignment: .leading) {
                        Text("Name")
                            .font(.headline)
                        TextField("Backup Name", text: $name)
                    }
                    
                    VStack(alignment: .leading) {
                        Text("Source")
                            .font(.headline)
                        HStack {
                            Text(sourcePath.isEmpty ? "No folder selected" : sourcePath)
                                .foregroundColor(sourcePath.isEmpty ? .secondary : .primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(4)
                            
                            Button("Browse") {
                                browseSource()
                            }
                        }
                    }
                    
                    VStack(alignment: .leading) {
                        Text("Destination")
                            .font(.headline)
                        HStack {
                            Text(destinationPath.isEmpty ? "No folder selected" : destinationPath)
                                .foregroundColor(destinationPath.isEmpty ? .secondary : .primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(4)
                            
                            Button("Browse") {
                                browseDestination()
                            }
                        }
                    }
                }
                
                Section("Schedule") {
                    Picker("Frequency", selection: $frequency) {
                        Text("Manual").tag(BackupFrequency.manual)
                        Text("Daily").tag(BackupFrequency.daily)
                        Text("Weekly").tag(BackupFrequency.weekly)
                    }
                    
                    if frequency != .manual {
                        DatePicker(
                            "Time",
                            selection: $scheduleTime,
                            displayedComponents: .hourAndMinute
                        )
                    }
                    
                    if frequency == .weekly {
                        Picker("Day of Week", selection: $selectedDays) {
                            Text("Sunday").tag(Set([1]))
                            Text("Monday").tag(Set([2]))
                            Text("Tuesday").tag(Set([3]))
                            Text("Wednesday").tag(Set([4]))
                            Text("Thursday").tag(Set([5]))
                            Text("Friday").tag(Set([6]))
                            Text("Saturday").tag(Set([7]))
                        }
                    }
                }
            }
            .padding()
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.escape)
                
                Button("Save") {
                    saveBackup()
                    dismiss()
                }
                .keyboardShortcut(.return)
                .disabled(name.isEmpty || sourcePath.isEmpty || destinationPath.isEmpty)
            }
            .padding(.bottom)
        }
        .frame(width: 500, height: 500)
    }
    
    private func saveBackup() {
        let schedule = BackupSchedule(
            frequency: frequency,
            time: scheduleTime,
            daysOfWeek: selectedDays
        )
        
        if let existingBackup = existingBackup,
           let index = backupStore.backupItems.firstIndex(where: { $0.id == existingBackup.id }) {
            // Update existing backup
            var updatedBackup = existingBackup
            updatedBackup.name = name
            updatedBackup.sourcePath = sourcePath
            updatedBackup.destinationPath = destinationPath
            updatedBackup.isEnabled = isEnabled
            updatedBackup.schedule = schedule
            backupStore.backupItems[index] = updatedBackup
        } else {
            // Create new backup
            let newBackup = BackupItem(
                name: name,
                sourcePath: sourcePath,
                destinationPath: destinationPath,
                schedule: schedule,
                isEnabled: isEnabled
            )
            backupStore.backupItems.append(newBackup)
        }
    }
} 