import XCTest
@testable import BrightnessCore

final class BrightnessCurveTests: XCTestCase {
    func testDefaults() {
        let c = BrightnessCurve()
        XCTAssertEqual(c.target(for: 0), 0.35, accuracy: 1e-9)
        XCTAssertEqual(c.target(for: 1), 1, accuracy: 1e-9)
        XCTAssertEqual(c.target(for: 5), 1, accuracy: 1e-9)
    }

    func testLearnedPointIsExact() {
        var c = BrightnessCurve()
        c.learn(source: 0.4, target: 0.7)
        XCTAssertEqual(c.target(for: 0.4), 0.7, accuracy: 1e-9)
        c.learn(source: 0.42, target: 0.6)
        XCTAssertEqual(c.points.count, 1)
        XCTAssertEqual(c.target(for: 0.42), 0.6, accuracy: 1e-9)
    }

    func testLearningAtTheEnds() {
        var c = BrightnessCurve()
        c.learn(source: 0, target: 0.2)
        c.learn(source: 1, target: 0.9)
        XCTAssertEqual(c.target(for: 0), 0.2, accuracy: 1e-9)
        XCTAssertEqual(c.target(for: 1), 0.9, accuracy: 1e-9)
    }

    func testNeverDecreasesWhateverIsLearned() {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            var c = BrightnessCurve()
            for _ in 0..<12 {
                let s = Double.random(in: 0...1, using: &rng), t = Double.random(in: 0...1, using: &rng)
                c.learn(source: s, target: t)
                XCTAssertEqual(c.target(for: s), t, accuracy: 1e-9)
                let v = (0...200).map { c.target(for: Double($0) / 200) }
                XCTAssertTrue(zip(v, v.dropFirst()).allSatisfy { $0 <= $1 + 1e-9 })
            }
        }
    }
}
