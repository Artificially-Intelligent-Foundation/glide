import ApplicationServices
import Foundation

/// Bumps an epoch whenever the focused app's accessibility tree changes, so a
/// snapshot can be reused instead of walking the tree again.
final class AXInvalidation {
    private let lock = NSLock()
    private var epoch: UInt64 = 0
    private var observer: AXObserver?
    private var observedPID: pid_t = 0

    var current: UInt64 {
        lock.lock(); defer { lock.unlock() }
        return epoch
    }

    func bump() {
        lock.lock(); epoch &+= 1; lock.unlock()
    }

    /// Only watches the frontmost app; switching apps installs a fresh observer.
    func observe(pid: pid_t) {
        lock.lock(); defer { lock.unlock() }
        guard pid != observedPID, pid > 0 else { return }

        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer),
                                  .defaultMode)
        }
        observer = nil
        observedPID = pid

        var created: AXObserver?
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard AXObserverCreate(pid, axObserverCallback, &created) == .success,
              let created else { return }

        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        let notes: [String] = [
            kAXFocusedWindowChangedNotification,
            kAXFocusedUIElementChangedNotification,
            kAXWindowCreatedNotification,
            kAXUIElementDestroyedNotification,
            kAXLayoutChangedNotification,
            kAXValueChangedNotification,
            kAXTitleChangedNotification,
            kAXSelectedTextChangedNotification,
            kAXSelectedChildrenChangedNotification,
        ]
        for note in notes {
            AXObserverAddNotification(created, app, note as CFString, refcon)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .defaultMode)
        observer = created
        epoch &+= 1
    }
}

private let axObserverCallback: AXObserverCallback = { _, _, _, refcon in
    guard let refcon else { return }
    Unmanaged<AXInvalidation>.fromOpaque(refcon).takeUnretainedValue().bump()
}
