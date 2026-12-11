//
//  LogTab.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import SwiftUI

struct LogEntry: Identifiable, Hashable {
    let id = UUID()
    let backup: String
    let status: String
    let time: String
    let error: String
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: LogEntry, rhs: LogEntry) -> Bool {
        lhs.id == rhs.id
    }
}

struct LogTab: View {
    @EnvironmentObject var backupStore: BackupStore
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if backupStore.logEntries.isEmpty {
                Text("No entries yet.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(parseLogEntries(), id: \.self) { entry in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(entry.time)
                                .frame(width: 128, alignment: .leading)
                                .lineLimit(1)
                                .foregroundColor(.secondary)
                            Text(entry.backup)
                                .frame(width: 120, alignment: .leading)
                                .lineLimit(1)
                            Text(entry.status)
                                .frame(width: 64, alignment: .leading)
                                .foregroundColor(entry.status == "Success" ? .green : .red)
                                .lineLimit(1)
                            Text(entry.error == "No error" ? "" : entry.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            HStack {
                Button("Clear") {
                    backupStore.clearLog()
                }
                .disabled(backupStore.logEntries.isEmpty)
                Spacer()
            }
        }
        .padding(20)
    }
    
    private func parseLogEntries() -> [LogEntry] {
        return backupStore.logEntries.map { logString in
            let components = logString.components(separatedBy: " - ")
            let timeComponent = components.first ?? ""
            let remainingText = components.dropFirst().joined(separator: " - ")
            
            if remainingText.contains("Successfully executed") {
                let backupName = remainingText.replacingOccurrences(of: "Successfully executed: ", with: "")
                return LogEntry(backup: backupName, status: "Success", time: timeComponent, error: "No error")
            } else {
                let errorComponents = remainingText.components(separatedBy: ": ")
                let backupName = errorComponents.count > 1 ? errorComponents[1] : "Unknown"
                let errorMessage = errorComponents.count > 2 ? errorComponents[2] : errorComponents[0]
                return LogEntry(backup: backupName, status: "Failed", time: timeComponent, error: errorMessage)
            }
        }
    }
}

struct LogTab_Previews: PreviewProvider {
    static var previews: some View {
        LogTab()
            .environmentObject(BackupStore())
    }
}
