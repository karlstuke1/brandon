import SwiftUI
import UIKit

struct RemoteGIFViewWithFallback: View {
    let remoteURL: URL
    let fallbackAssetName: String

    var body: some View {
        AsyncImage(url: remoteURL) { phase in
            switch phase {
            case let .success(image):
                image
                    .resizable()
            default:
                GIFView(assetName: fallbackAssetName)
            }
        }
    }
}

struct GIFView: View {
    let assetName: String

    var body: some View {
        if UIImage(named: assetName) != nil {
            Image(assetName)
                .resizable()
        } else {
            Image("Screenshot 2025-02-09 at 16.16.49")
                .resizable()
        }
    }
}
