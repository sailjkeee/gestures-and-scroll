import AppKit
import ApplicationServices

struct DrawingApplication: Codable, Equatable {
    let url: URL
    let bundleIdentifier: String
    let name: String

    init?(url: URL) {
        let url = url.standardizedFileURL
        guard let bundle = Self.applicationBundle(at: url),
              let identifier = bundle.bundleIdentifier, !identifier.isEmpty else { return nil }
        self.url = url
        self.bundleIdentifier = identifier
        self.name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent
    }

    func resolvedURL(findApplication: (String) -> URL?) -> URL? {
        if Self.applicationBundle(at: url)?.bundleIdentifier == bundleIdentifier {
            return url
        }
        guard let registered = findApplication(bundleIdentifier),
              Self.applicationBundle(at: registered)?.bundleIdentifier == bundleIdentifier else { return nil }
        return registered
    }

    static func bringToFront(_ running: NSRunningApplication) {
        if running.isHidden { running.unhide() }
        let application = AXUIElementCreateApplication(running.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.2)
        if !running.isActive {
            running.activate(options: [])
            AXUIElementSetAttributeValue(application, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        }
        guard let window = preferredWindow(of: application) else { return }
        AXUIElementSetMessagingTimeout(window, 0.2)
        var minimized: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimized) == .success,
           (minimized as? Bool) == true {
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
    }

    private static func preferredWindow(of application: AXUIElement) -> AXUIElement? {
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(application, attribute as CFString, &value) == .success,
               let value, CFGetTypeID(value) == AXUIElementGetTypeID() {
                return (value as! AXUIElement)
            }
        }
        var windows: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString, &windows) == .success
        else { return nil }
        return (windows as? [AXUIElement])?.first
    }

    private static func applicationBundle(at url: URL) -> Bundle? {
        guard url.isFileURL, url.pathExtension.lowercased() == "app",
              FileManager.default.fileExists(atPath: url.path),
              let bundle = Bundle(url: url), bundle.executableURL != nil else { return nil }
        return bundle
    }
}

struct DrawingAssignment: Equatable {
    var action: GestureAction
    var application: DrawingApplication?

    var isConfigured: Bool {
        action != .openApplication || application != nil
    }
}
