/// Pages of the wheel: a page shows at most `Settings.slicesPerPage` windows, the rest go to further pages.
///
/// Windows are known here only by their index in the list (0 = the most recent) and the list's `count`.
/// Tab and the arrows step through the whole list, so the page simply follows the chosen window:
/// `page(of:)`. The digit keys pick within the page on screen.
/// The look spec is prototype/roundel-prototype.html, variant A2 (`PER_PAGE`, `choose()`, the digit keys).
enum WheelPaging {
    /// How many pages `count` windows need; none for an empty list.
    static func pageCount(count: Int) -> Int {
        guard count > 0 else { return 0 }
        return (count + Settings.slicesPerPage - 1) / Settings.slicesPerPage
    }

    /// The page that shows the window at `index`.
    static func page(of index: Int) -> Int {
        index / Settings.slicesPerPage
    }

    /// The indexes of the windows on `page`, in slice order; empty when there is no such page.
    static func items(onPage page: Int, count: Int) -> Range<Int> {
        guard page >= 0, page < pageCount(count: count) else { return 0..<0 }

        let first = page * Settings.slicesPerPage
        return first..<min(first + Settings.slicesPerPage, count)
    }

    /// The window a digit key picks: key 1 is the page's first slice, key 9 its ninth.
    /// Nil when the key is not 1…9 or the page has no slice there.
    static func index(forDigit digit: Int, onPage page: Int, count: Int) -> Int? {
        guard (1...9).contains(digit) else { return nil }

        let index = page * Settings.slicesPerPage + digit - 1
        return items(onPage: page, count: count).contains(index) ? index : nil
    }

    /// The window `by` steps away from `from`, wrapping over the whole list
    /// (forward from the last is the first, back from the first is the last). Nil for an empty list.
    static func step(from index: Int, by offset: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }

        // Swift's % keeps the sign of the left side, so a step back needs the second wrap.
        let wrapped = (index + offset) % count
        return wrapped >= 0 ? wrapped : wrapped + count
    }
}
