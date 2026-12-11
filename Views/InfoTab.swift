//
//  InfoTab.swift
//
//  Noon
//  Created by Lucas Radouch
//  lucasradouch.com
//

import SwiftUI

struct InfoTab: View {
    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "Version \(version)"
    }

    var body: some View {
        VStack(spacing: 0) {
            Image("MenuBarIcon")
                .resizable()
                .interpolation(.high)
                .renderingMode(.template)
                .aspectRatio(contentMode: .fit)
                .frame(width: 88, height: 88)
                .foregroundColor(.primary)
                .padding(.top, 28)
                .accessibilityLabel("Noon")

            Text("Noon")
                .font(.title)
                .padding(.top, 20)
            Text(versionText)
                .foregroundColor(.secondary)
                .padding(.top, 6)
            Text("Built by Lucas Radouch")
                .padding(.top, 4)

            Text("Noon is a folder backup scheduling tool for macOS.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 48)
                .padding(.top, 20)

            Text("© \(String(Calendar.current.component(.year, from: Date())))")
                .foregroundColor(.secondary)
                .padding(.top, 16)

            Spacer()

            Image(systemName: "questionmark.circle")
                .font(.system(size: 22))
                .foregroundColor(Color.blue)
                .contentShape(Rectangle())
                .onTapGesture {
                    if let url = URL(string: "https://lucasradouch.com/noon") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .help("lucasradouch.com/noon")
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
    }
}

struct InfoTab_Previews: PreviewProvider {
    static var previews: some View {
        InfoTab()
    }
}
