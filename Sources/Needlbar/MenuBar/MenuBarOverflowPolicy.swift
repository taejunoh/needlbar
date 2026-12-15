/// Which modules the menu bar keeps when more are on than fit.
enum MenuBarOverflowPolicy {
    static let maximumShown = 3

    /// The first `count` items, except that a kept item that would be left out takes the
    /// last shown place. Configured order is preserved: the kept item comes after every
    /// item it displaces.
    static func shown<Element>(_ items: [Element], count: Int, isKept: (Element) -> Bool) -> [Element] {
        let head = Array(items.prefix(max(0, count)))
        guard count > 0,
              !head.contains(where: isKept),
              let kept = items.dropFirst(head.count).first(where: isKept) else {
            return head
        }
        return Array(items.prefix(count - 1)) + [kept]
    }
}
