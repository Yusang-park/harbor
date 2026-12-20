/// Five columns per tab. A column can be cut into an upper and a lower half. Sessions fill the slots
/// in reading order without gaps, so free slots are always at the end.
public struct TabLayout: Codable, Equatable {
    public static let columnCount = 5

    public struct Slot: Equatable {
        public let column: Int
        public let row: Int
        public let rows: Int
    }

    public enum Direction { case left, right, up, down }

    public private(set) var splits: [Bool]
    public private(set) var sessions: [String]

    public init(sessions: [String] = []) {
        splits = Array(repeating: false, count: Self.columnCount)
        self.sessions = []
        sessions.forEach { append($0) }
    }

    public var slots: [Slot] {
        splits.enumerated().flatMap { column, isSplit in
            isSplit ? [Slot(column: column, row: 0, rows: 2), Slot(column: column, row: 1, rows: 2)]
                    : [Slot(column: column, row: 0, rows: 1)]
        }
    }

    public var isFull: Bool { sessions.count == Self.columnCount * 2 }

    /// Takes the first free slot. With no free slot, the last whole column is cut in half.
    @discardableResult
    public mutating func append(_ session: String) -> Bool { insert(session, at: sessions.count) }

    @discardableResult
    public mutating func insert(_ session: String, at index: Int) -> Bool {
        guard !isFull else { return false }
        if sessions.count == slots.count, let column = splits.lastIndex(of: false) { splits[column] = true }
        sessions.insert(session, at: index)
        return true
    }

    /// Two sessions trade places.
    public mutating func swap(_ first: String, _ second: String) {
        guard let a = sessions.firstIndex(of: first), let b = sessions.firstIndex(of: second) else { return }
        sessions.swapAt(a, b)
    }

    /// The session goes to the first free slot after the others.
    public mutating func moveToEnd(_ session: String) {
        guard sessions.contains(session) else { return }
        remove(session)
        append(session)
    }

    /// Cuts the session's column in half and puts the new session in the lower half.
    @discardableResult
    public mutating func split(_ session: String, adding new: String) -> Bool {
        guard let index = sessions.firstIndex(of: session), slots[index].rows == 1 else { return false }
        splits[slots[index].column] = true
        sessions.insert(new, at: index + 1)
        return true
    }

    /// Later sessions move forward. A cut column that loses a session becomes whole again, so the
    /// session left in it takes the full height instead of leaving an empty half.
    public mutating func remove(_ session: String) {
        guard let index = sessions.firstIndex(of: session) else { return }
        let column = slots[index].column
        sessions.remove(at: index)
        splits[column] = false
        tidy()
    }

    /// Cut columns holding one session or none become whole. Ten sessions still keep the cuts they need.
    public mutating func tidy() {
        let used = slots.prefix(sessions.count).map(\.column)
        for column in splits.indices where used.filter({ $0 == column }).count < 2 { splits[column] = false }
        while sessions.count > slots.count, let whole = splits.lastIndex(of: false) { splits[whole] = true }
    }

    public func neighbor(of session: String, _ direction: Direction) -> String? {
        guard let index = sessions.firstIndex(of: session) else { return nil }
        let current = slots[index]
        let occupied = Array(zip(slots, sessions))
        switch direction {
        case .up, .down:
            return occupied.first { $0.0.column == current.column && $0.0.row == current.row + (direction == .down ? 1 : -1) }?.1
        case .left, .right:
            let candidates = occupied.filter { $0.0.column == current.column + (direction == .right ? 1 : -1) }
            return candidates.first { $0.0.row == current.row }?.1 ?? candidates.first?.1
        }
    }
}
