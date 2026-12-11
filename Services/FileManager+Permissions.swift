//
//  FileManager+Permissions.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import Foundation
import AppKit

extension FileManager {
    func requestAccessPermission(to url: URL) -> Bool {
        // Check if we already have access
        if url.startAccessingSecurityScopedResource() {
            defer { url.stopAccessingSecurityScopedResource() }
            return true
        }
        
        // Request access through open panel if needed
        let openPanel = NSOpenPanel()
        openPanel.message = "Please grant access to this folder"
        openPanel.prompt = "Grant Access"
        openPanel.directoryURL = url
        openPanel.canChooseDirectories = true
        openPanel.canChooseFiles = false
        openPanel.allowsMultipleSelection = false
        
        guard openPanel.runModal() == .OK,
              let selectedURL = openPanel.url else {
            return false
        }
        
        // Create and store a security-scoped bookmark
        do {
            let bookmarkData = try selectedURL.bookmarkData(
                options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(bookmarkData, forKey: "bookmark_\(url.path)")
            return true
        } catch {
            print("Failed to create bookmark: \(error)")
            return false
        }
    }
    
    func resolveBookmark(for url: URL) -> URL? {
        guard let bookmarkData = UserDefaults.standard.data(forKey: "bookmark_\(url.path)") else {
            return nil
        }
        
        var isStale = false
        do {
            let resolvedURL = try URL(
                resolvingBookmarkData: bookmarkData,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            
            if isStale {
                // Bookmark needs to be renewed
                if requestAccessPermission(to: url) {
                    return resolveBookmark(for: url)
                }
                return nil
            }
            
            return resolvedURL
        } catch {
            print("Failed to resolve bookmark: \(error)")
            return nil
        }
    }
} 