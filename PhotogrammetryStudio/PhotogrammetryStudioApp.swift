import SwiftUI

//@main
//struct PhotogrammetryStudioApp: App {
//    var body: some Scene {
//        WindowGroup("Photogrammetry Studio") {
//            ContentView()
//        }
//        .windowResizability(.contentSize)
//        .defaultSize(width: 640, height: 680)
//    }
//}
@main
struct PhotogrammetryStudioApp: App {
    var body: some Scene {
        WindowGroup("Photogrammetry Studio") {
            ContentView()
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 640, height: 680)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Photogrammetry Studio") {
                    NSApplication.shared.orderFrontStandardAboutPanel(
                        options: [
                            .applicationName: "Photogrammetry Studio",
                            .credits: NSAttributedString(
                                string: "A macOS app for reconstructing 3D USDZ models from photo sets, with GLB export and web embed generation.\n\nBuilt with RealityKit Object Capture.",
                                attributes: [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)]
                            )
                        ]
                    )
                }

                Divider()

                Button("Visit Website") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio")!)
                }

                Button("Report an Issue") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio/issues")!)
                }

                Button("Contact") {
                    NSWorkspace.shared.open(URL(string: "mailto:support@jadownes.com")!)
                }

                Divider()

                Button("Acknowledgements") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio#acknowledgements")!)
                }
            }
            CommandGroup(replacing: .help) {
                Button("Photogrammetry Studio Help") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio#readme")!)
                }
                
                Button("Quick Start Guide") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio#quick-start")!)
                }
                
                Divider()
                
                Button("How to Capture Good Photos") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio#capturing-photos")!)
                }
                
                Button("Choosing Detail Level") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio#detail-levels")!)
                }
                
                Button("Web Embedding Guide") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio#web-embedding")!)
                }
                
                Divider()
                
                Button("View Changelog") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio/blob/main/CHANGELOG.md")!)
                }
                
                Button("Check for Updates") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/Willow-Walker/PhotogrammetryStudio/releases")!)
                }
            }
        }
    }
}
