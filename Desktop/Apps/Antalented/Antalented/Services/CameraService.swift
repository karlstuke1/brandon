import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@MainActor
final class CameraService: ObservableObject {
    @Published var capturedImage: UIImage?
    @Published var isAuthorized: Bool = true

    func requestAuthorization() async {
        isAuthorized = true
    }
}
