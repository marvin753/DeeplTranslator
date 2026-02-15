//
//  TestApp.swift - Minimal test to isolate crash
//  DeeplTranslator
//

import SwiftUI

struct MinimalTestView: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("✅ App Structure Works!")
                .font(.largeTitle)
            Text("The crash is in MainWindowView or AppState")
                .foregroundColor(.secondary)
        }
        .frame(width: 400, height: 300)
        .padding()
    }
}

#Preview {
    MinimalTestView()
}
