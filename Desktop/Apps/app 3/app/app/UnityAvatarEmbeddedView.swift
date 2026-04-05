import SwiftUI
import UIKit

struct UnityAvatarEmbeddedView: UIViewRepresentable {
    func makeUIView(context: Context) -> UnityAvatarContainerView {
        let view = UnityAvatarContainerView()
        UnityRuntimeManager.shared.transferHost(to: view)
        return view
    }

    func updateUIView(_ uiView: UnityAvatarContainerView, context: Context) {
        UnityRuntimeManager.shared.transferHost(to: uiView)
    }

    static func dismantleUIView(_ uiView: UnityAvatarContainerView, coordinator: ()) {
        UnityRuntimeManager.shared.detachHost(ifMatching: uiView)
    }
}

final class UnityAvatarContainerView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        clipsToBounds = true
        isUserInteractionEnabled = true
        isMultipleTouchEnabled = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        UnityRuntimeManager.shared.layoutIfNeeded()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()

        if window == nil {
            UnityRuntimeManager.shared.detachHost(ifMatching: self)
            return
        }

        UnityRuntimeManager.shared.transferHost(to: self)
    }
}
