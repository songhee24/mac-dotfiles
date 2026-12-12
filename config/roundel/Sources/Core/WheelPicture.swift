import CoreGraphics

/// What the open wheel shows, worked out from the switcher's state: the App's views draw this and nothing else
/// (S5, 2026-12-12). The look spec is prototype/roundel-prototype.html, variant A2 (`wheelA2()`).
///
/// The wheel shows one page, the page of the chosen window (WheelPaging): one slice per window on it, slice 0 at the
/// top and the rest clockwise.
struct WheelPicture: Equatable {
    /// One slice of the page on screen.
    struct Slice: Equatable {
        /// The app whose icon the slice shows.
        let pid: pid_t
        /// The window whose picture the slice shows (decision 66; WindowPictures); nil for an app without windows.
        let windowID: CGWindowID?
        /// The slice's number: the window's place in the whole list, from 1, so the second page goes on at 13
        /// (the prototype's `page * PER_PAGE + i + 1`).
        let number: Int
        /// "n/m" when the app has more than one window in the whole list (WindowBadges); nil otherwise.
        let badge: String?
        /// Where the slice sits on the ring, which the page's slices share equally (WheelGeometry.sliceAngles): its
        /// icon at `centre`. (← S5 review MEDIUM-1, 2026-12-12: "the divider after it at `end`"; `dividers` says so
        /// now, as a lone slice has none.)
        let angles: SliceAngles
    }

    /// The wheel's centre: the chosen window's app and title, and the window its picture is of.
    /// (← S6: it also said whether the window is minimized, as the centre took the still: WindowPictures reads that from
    /// the list now, decision 66.)
    struct Centre: Equatable {
        /// The app whose icon stands in the picture's place when there is no picture (decision 10).
        let pid: pid_t
        let appName: String
        let title: String
        /// The window the centre's picture is of (S6, 2026-12-12); nil for an app without windows.
        let windowID: CGWindowID?
    }

    /// The page's slices, in slice order.
    let slices: [Slice]
    /// The angles of the lines across the ring, one at the end of each slice (the prototype's `i * step + step / 2`).
    /// None for a lone slice (S5 review MEDIUM-1, 2026-12-12): it has no neighbour, so its line would split nothing.
    let dividers: [CGFloat]
    /// The chosen slice's place in `slices`; nil on an empty wheel.
    let chosenSlice: Int?
    /// Nil on an empty wheel.
    let centre: Centre?
    /// One dot per page, lit for the page on screen; none when every window fits on one page (the prototype draws
    /// dots only for more than one page).
    let pageDots: [Bool]

    init(of wheel: OpenWheel) {
        let onPage = WheelPaging.items(onPage: wheel.page, count: wheel.windows.count)
        // Counted over the whole list, so a window on page 2 still says which of its app's windows it is.
        let badges = WindowBadges.badges(for: wheel.windows)
        slices = onPage.compactMap { index -> Slice? in
            // Every window of the page is a slice on the ring, so its angles are never nil here.
            guard let angles = WheelGeometry.sliceAngles(index: index - onPage.lowerBound, sliceCount: onPage.count)
            else { return nil }
            let window = wheel.windows[index]
            return Slice(
                pid: window.pid, windowID: window.windowID, number: index + 1, badge: badges[index], angles: angles
            )
        }
        dividers = slices.count > 1 ? slices.map(\.angles.end) : []
        chosenSlice = wheel.chosenIndex.map { $0 - onPage.lowerBound }
        centre = wheel.chosen.map { chosen in
            Centre(
                pid: chosen.pid, appName: chosen.appName, title: Self.cut(chosen.title), windowID: chosen.windowID
            )
        }

        let pageCount = WheelPaging.pageCount(count: wheel.windows.count)
        pageDots = pageCount > 1 ? (0..<pageCount).map { $0 == wheel.page } : []
    }

    /// The title as the centre shows it: at most `Settings.centreTitleLength` characters, a longer one cut to one less
    /// and "…". Characters as a reader sees them (2026-12-12): the prototype counts UTF-16 units, which would split an
    /// emoji or a letter with an accent mark in two.
    private static func cut(_ title: String) -> String {
        guard title.count > Settings.centreTitleLength else { return title }
        return title.prefix(Settings.centreTitleLength - 1) + "…"
    }
}
