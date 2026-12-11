//
//  NoonApp.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import SwiftUI

@main
struct NoonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
