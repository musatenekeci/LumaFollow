/// Maps the built-in display's brightness to the external display's, learning from the user's corrections.
/// Never decreasing: a brighter built-in display never gives a darker external display.
public struct BrightnessCurve: Codable, Equatable {
    public struct Point: Codable, Equatable {
        public var source: Double
        public var target: Double
    }

    public private(set) var points: [Point] = []

    static let darkest = Point(source: 0, target: 0.35)
    static let brightest = Point(source: 1, target: 1)
    static let mergeDistance = 0.08

    public init() {}

    public mutating func learn(source: Double, target: Double) {
        let new = Point(source: source.clamped(), target: target.clamped())
        // The newest correction wins over nearby points and over any that contradict it.
        points.removeAll {
            abs($0.source - new.source) < Self.mergeDistance
                || ($0.source < new.source && $0.target > new.target)
                || ($0.source > new.source && $0.target < new.target)
        }
        points.append(new)
        points.sort { $0.source < $1.source }
    }

    public func target(for source: Double) -> Double {
        let x = source.clamped()
        var all = points
        if all.first.map({ $0.source > 0 }) ?? true {
            all.insert(Point(source: 0, target: min(Self.darkest.target, all.first?.target ?? 1)), at: 0)
        }
        if all.last!.source < 1 { all.append(Self.brightest) }

        guard let upper = all.firstIndex(where: { $0.source >= x }), upper > 0 else { return all[0].target }
        let a = all[upper - 1], b = all[upper]
        return a.target + (b.target - a.target) * (x - a.source) / (b.source - a.source)
    }
}

extension Double {
    public func clamped(_ low: Double = 0, _ high: Double = 1) -> Double { min(max(self, low), high) }
}
