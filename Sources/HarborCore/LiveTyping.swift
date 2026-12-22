/// Dictation typed into a session while speaking goes on. Each new draft keeps what it shares with
/// the text already typed, erases the rest and types its own ending.
public enum LiveTyping {
    public static func edit(from typed: String, to next: String) -> (erase: Int, insert: String) {
        let old = Array(typed), new = Array(next)
        var shared = 0
        while shared < old.count, shared < new.count, old[shared] == new[shared] { shared += 1 }
        return (old.count - shared, String(new[shared...]))
    }
}
