import Foundation
import MachO
import UIKit

final class UnityRuntimeManager: ObservableObject {
    enum RuntimeState: Equatable {
        case idle
        case starting
        case running
        case failed
    }

    static let shared = UnityRuntimeManager()

    @Published private(set) var runtimeState: RuntimeState = .idle

    private let frameworkClassName = "UnityFramework"
    private let frameworkBundlePath = "Frameworks/UnityFramework.framework"
    private let fallbackDataBundleIdentifier = "com.unity3d.framework"

    private weak var hostView: UIView?
    private weak var embeddedUnityView: UIView?
    private weak var unityWindow: UIWindow?
    private var unityFramework: NSObject?

    private init() {}

    var isStarted: Bool {
        runtimeState == .running
    }

    func startIfNeeded() {
        runOnMain {
            switch runtimeState {
            case .running:
                attachUnityViewIfPossible()
                return
            case .starting:
                attachUnityViewIfPossible()
                return
            case .failed:
                return
            case .idle:
                break
            }

            runtimeState = .starting

            guard let framework = loadUnityFramework() else {
                runtimeState = .failed
                return
            }

            unityFramework = framework

            if callObjectMethod(on: framework, selectorName: "appController") == nil {
                let dataBundleIdentifier = Bundle.main.bundleIdentifier ?? fallbackDataBundleIdentifier

                callVoidCStringMethod(
                    on: framework,
                    selectorName: "setDataBundleId:",
                    value: dataBundleIdentifier
                )

                if let headerPointer = _dyld_get_image_header(0) {
                    callVoidPointerMethod(
                        on: framework,
                        selectorName: "setExecuteHeader:",
                        value: UnsafeMutableRawPointer(mutating: headerPointer)
                    )
                }

                callRunEmbedded(on: framework)
            }

            runtimeState = .running
            attachUnityViewIfPossible()
            DispatchQueue.main.async { [weak self] in
                self?.attachUnityViewIfPossible()
            }
        }
    }

    func transferHost(to hostView: UIView) {
        runOnMain {
            self.hostView = hostView
            startIfNeeded()
            attachUnityViewIfPossible()
        }
    }

    func detachHost(ifMatching hostView: UIView) {
        runOnMain {
            guard self.hostView === hostView else {
                return
            }

            if embeddedUnityView?.superview === hostView {
                embeddedUnityView?.removeFromSuperview()
            }

            self.hostView = nil
        }
    }

    func layoutIfNeeded() {
        runOnMain {
            attachUnityViewIfPossible()
        }
    }

    private func loadUnityFramework() -> NSObject? {
        if let existingFramework = unityFrameworkInstance() {
            return existingFramework
        }

        let absoluteFrameworkPath = (Bundle.main.bundlePath as NSString)
            .appendingPathComponent(frameworkBundlePath)

        guard let frameworkBundle = Bundle(path: absoluteFrameworkPath) else {
            return nil
        }

        guard frameworkBundle.isLoaded || frameworkBundle.load() else {
            return nil
        }

        return unityFrameworkInstance()
    }

    private func unityFrameworkInstance() -> NSObject? {
        guard let frameworkClass = NSClassFromString(frameworkClassName) as? NSObject.Type else {
            return nil
        }

        let selector = NSSelectorFromString("getInstance")
        guard frameworkClass.responds(to: selector) else {
            return nil
        }

        return frameworkClass.perform(selector)?.takeUnretainedValue() as? NSObject
    }

    private func attachUnityViewIfPossible() {
        guard let hostView else {
            return
        }

        guard runtimeState == .running else {
            return
        }

        guard hostView.window != nil, hostView.bounds.width > 0, hostView.bounds.height > 0 else {
            return
        }

        guard let unityView = embeddedUnityView ?? resolveUnityView() else {
            return
        }

        hostView.clipsToBounds = true
        hostView.isUserInteractionEnabled = true

        if unityView.superview !== hostView {
            unityView.removeFromSuperview()
            hostView.addSubview(unityView)
        }

        unityView.frame = hostView.bounds
        unityView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        unityView.backgroundColor = .clear
        unityView.isOpaque = false
        unityView.isUserInteractionEnabled = true
        unityView.isMultipleTouchEnabled = true
        unityWindow?.isHidden = false
        unityWindow?.backgroundColor = .clear
        unityWindow?.isOpaque = false
        unityWindow?.isUserInteractionEnabled = false
    }

    private func resolveUnityView() -> UIView? {
        guard let framework = unityFramework,
              let appController = callObjectMethod(on: framework, selectorName: "appController") as? NSObject else {
            return nil
        }

        if let window = callObjectMethod(on: appController, selectorName: "window") as? UIWindow {
            unityWindow = window
            unityWindow?.isUserInteractionEnabled = false
            unityWindow?.backgroundColor = .clear
            unityWindow?.isOpaque = false
        }

        if let rootView = callObjectMethod(on: appController, selectorName: "rootView") as? UIView {
            embeddedUnityView = rootView
            rootView.isUserInteractionEnabled = true
            rootView.isMultipleTouchEnabled = true
            return rootView
        }

        if let rootViewController = callObjectMethod(on: appController, selectorName: "rootViewController") as? NSObject,
           let view = callObjectMethod(on: rootViewController, selectorName: "view") as? UIView {
            embeddedUnityView = view
            view.isUserInteractionEnabled = true
            view.isMultipleTouchEnabled = true
            return view
        }

        return nil
    }

    private func callObjectMethod(on target: NSObject, selectorName: String) -> AnyObject? {
        let selector = NSSelectorFromString(selectorName)
        guard target.responds(to: selector) else {
            return nil
        }

        return target.perform(selector)?.takeUnretainedValue()
    }

    private func callVoidCStringMethod(on target: NSObject, selectorName: String, value: String) {
        let selector = NSSelectorFromString(selectorName)
        guard target.responds(to: selector) else {
            return
        }

        typealias Method = @convention(c) (NSObject, Selector, UnsafePointer<CChar>?) -> Void
        let implementation = unsafeBitCast(target.method(for: selector), to: Method.self)
        value.withCString { cString in
            implementation(target, selector, cString)
        }
    }

    private func callVoidPointerMethod(
        on target: NSObject,
        selectorName: String,
        value: UnsafeMutableRawPointer?
    ) {
        let selector = NSSelectorFromString(selectorName)
        guard target.responds(to: selector) else {
            return
        }

        typealias Method = @convention(c) (NSObject, Selector, UnsafeMutableRawPointer?) -> Void
        let implementation = unsafeBitCast(target.method(for: selector), to: Method.self)
        implementation(target, selector, value)
    }

    private func callRunEmbedded(on target: NSObject) {
        let selector = NSSelectorFromString("runEmbeddedWithArgc:argv:appLaunchOpts:")
        guard target.responds(to: selector) else {
            return
        }

        typealias Method = @convention(c) (
            NSObject,
            Selector,
            Int32,
            UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?,
            NSDictionary?
        ) -> Void

        let implementation = unsafeBitCast(target.method(for: selector), to: Method.self)
        var arguments = CommandLine.arguments
        if arguments.isEmpty {
            arguments = [Bundle.main.bundlePath]
        }

        var cArguments = arguments.map { strdup($0) }
        defer {
            for pointer in cArguments {
                free(pointer)
            }
        }

        cArguments.append(nil)

        cArguments.withUnsafeMutableBufferPointer { buffer in
            implementation(target, selector, Int32(arguments.count), buffer.baseAddress, nil)
        }
    }

    private func runOnMain(_ block: () -> Void) {
        if Thread.isMainThread {
            block()
            return
        }

        DispatchQueue.main.sync(execute: block)
    }
}
