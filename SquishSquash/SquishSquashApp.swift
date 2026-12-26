//
//  SquishSquashApp.swift
//  SquishSquash
//
//  Created by Jack Rohloff on 3/11/26.
//

import SwiftUI

@main
struct SquishSquashApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appModel)
                .onChange(of: scenePhase) { _, newPhase in
                    appModel.handleScenePhase(newPhase)
                }
        }
    }
}
