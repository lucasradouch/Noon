//
//  BackupsTab.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import SwiftUI

struct BackupsTab: View {
    @EnvironmentObject var backupStore: BackupStore
    @State private var showAlert = false
    @State private var backupToDelete: BackupItem?
    @State private var selectedBackup: BackupItem?
    @State private var showingAddBackupSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if backupStore.backupItems.isEmpty {
                Text("No backups yet.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(backupStore.backupItems) { item in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(statusColor(for: item))
                                .frame(width: 8, height: 8)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .lineLimit(1)
                                Text("\(pathName(item.sourcePath)) → \(pathName(item.destinationPath)) · \(scheduleText(for: item))")
                                    .font(.callout)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                    .help("\(item.sourcePath)\n\(item.destinationPath)")
                            }

                            Spacer(minLength: 8)

                            Text(statusText(for: item))
                                .foregroundColor(.secondary)
                                .lineLimit(1)

                            Button(action: { backupStore.runBackup(item) }) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            .buttonStyle(PlainButtonStyle())
                            .disabled(backupStore.runningBackupIDs.contains(item.id))
                            .help("Back up now")

                            Button(action: { selectedBackup = item }) {
                                Image(systemName: "gearshape")
                            }
                            .buttonStyle(PlainButtonStyle())
                            .help("Edit backup")

                            Button(action: {
                                backupToDelete = item
                                showAlert = true
                            }) {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundColor(.red)
                            }
                            .buttonStyle(PlainButtonStyle())
                            .help("Delete backup")
                        }
                        .padding(.vertical, 2)
                    }
                    .onMove(perform: moveBackup)
                }
            }

            HStack {
                Button(action: { showingAddBackupSheet = true }) {
                    Image(systemName: "plus")
                }
                .help("Add backup")
                Spacer()
            }
        }
        .padding(20)
        .alert(isPresented: $showAlert) {
            Alert(
                title: Text("Delete Backup"),
                message: Text("Are you sure you want to delete this backup?"),
                primaryButton: .destructive(Text("Delete")) {
                    if let item = backupToDelete, let index = backupStore.backupItems.firstIndex(where: { $0.id == item.id }) {
                        backupStore.backupItems.remove(at: index)
                    }
                },
                secondaryButton: .cancel()
            )
        }
        .sheet(isPresented: $showingAddBackupSheet) {
            BackupConfigView()
        }
        .sheet(item: $selectedBackup) { backup in
            BackupConfigView(backup: backup)
        }
    }

    private func moveBackup(from source: IndexSet, to destination: Int) {
        backupStore.backupItems.move(fromOffsets: source, toOffset: destination)
    }

    private func pathName(_ path: String) -> String {
        let name = (path as NSString).lastPathComponent
        return name.isEmpty ? path : name
    }

    private func scheduleText(for item: BackupItem) -> String {
        switch item.schedule.frequency {
        case .manual:
            return "Manual"
        case .daily:
            return "Daily"
        case .weekly:
            guard let weekday = item.schedule.daysOfWeek.sorted().first else { return "Weekly" }
            let formatter = DateFormatter()
            let symbols = formatter.weekdaySymbols ?? []
            let index = weekday - 1
            guard symbols.indices.contains(index) else { return "Weekly" }
            return symbols[index]
        }
    }

    private func statusColor(for item: BackupItem) -> Color {
        if backupStore.runningBackupIDs.contains(item.id) {
            return .blue
        }
        switch item.status {
        case .backedUp:
            return .green
        case .ready:
            return .yellow
        case .offline:
            return .red
        }
    }

    private func statusText(for item: BackupItem) -> String {
        if backupStore.runningBackupIDs.contains(item.id) {
            return "Running"
        }
        switch item.status {
        case .backedUp:
            return "Backed Up"
        case .ready:
            return "Ready"
        case .offline:
            return "Offline"
        }
    }
}

struct BackupsTab_Previews: PreviewProvider {
    static var previews: some View {
        BackupsTab()
            .environmentObject(BackupStore())
    }
}
