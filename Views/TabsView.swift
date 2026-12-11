//
//  TabsView.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import SwiftUI

struct TabsView: View {
    var body: some View {
        TabView {
            BackupsTab()
                .tabItem {
                    Label("Backups", systemImage: "externaldrive")
                }

            LogTab()
                .tabItem {
                    Label("Log", systemImage: "list.bullet.rectangle")
                }

            SettingsTab()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }

            InfoTab()
                .tabItem {
                    Label("Info", systemImage: "info.circle")
                }
        }
    }
}

struct TabsView_Previews: PreviewProvider {
    static var previews: some View {
        TabsView()
            .environmentObject(BackupStore())
    }
}
