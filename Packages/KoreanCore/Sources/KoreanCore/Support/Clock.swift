import Foundation

/// Source of the current time.
///
/// Everything that needs "now" takes a `Clock` or a `Date` parameter. The two clocks in this
/// file that wrap the system time are the only places allowed to call `Date()` (R12.2).
public protocol Clock: Sendable {
    func now() -> Date
}

/// The real time.
public struct SystemClock: Clock {
    public init() {}
    public func now() -> Date { Date() }
}

/// A clock that stands still until it is moved. For tests and previews.
public final class FixedClock: Clock, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Date

    public init(_ date: Date) {
        storage = date
    }

    public var date: Date {
        get { lock.withLock { storage } }
        set { lock.withLock { storage = newValue } }
    }

    public func now() -> Date { date }

    public func advance(by interval: TimeInterval) {
        lock.withLock { storage = storage.addingTimeInterval(interval) }
    }
}

/// A base clock plus an adjustable offset. Used by the DEBUG time travel (R12.1).
public final class OffsetClock: Clock, @unchecked Sendable {
    private let lock = NSLock()
    private let base: any Clock
    private var storage: TimeInterval

    public init(base: any Clock = SystemClock(), offset: TimeInterval = 0) {
        self.base = base
        storage = offset
    }

    public var offset: TimeInterval {
        get { lock.withLock { storage } }
        set { lock.withLock { storage = newValue } }
    }

    public func now() -> Date { base.now().addingTimeInterval(offset) }

    public func advance(by interval: TimeInterval) {
        lock.withLock { storage += interval }
    }

    /// Back to the base clock's time.
    public func reset() {
        offset = 0
    }
}
