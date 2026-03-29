import SwiftUI

struct CameraPreview: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 18)
            .fill(Color.theme.graphite)
            .overlay(Image(systemName: "camera.viewfinder").font(.system(size: 40)).foregroundColor(.theme.ash))
    }
}
