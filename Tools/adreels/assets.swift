// The decoded assets an advert scene needs, loaded once per advert rather than per frame.

import CoreGraphics

public struct AdAssets {
    public let shot: CGImage?        // the primary app screenshot
    public let badge: CGImage?       // Apple's App Store badge, white lockup
    public let screens: [CGImage]    // extra captures, for scenes that cycle the screen
    public init(shot: CGImage?, badge: CGImage?, screens: [CGImage]) {
        self.shot = shot; self.badge = badge; self.screens = screens
    }
}
