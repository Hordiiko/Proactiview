import XCTest
@testable import Proactiview

final class CameraLowLightTests: XCTestCase {
    func testDetectsDarknessLongAfterTheFirstBrightFrame() {
        var lighting = CameraLowLight()
        XCTAssertEqual(lighting.observe(dark: false, capturedAt: 0), .send)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 60), .hold)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 61), .enable)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 62), .send)
    }

    func testWaitsForExposureAndCanStartAgainAfterBrightnessReturns() {
        var lighting = CameraLowLight()
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 0), .hold)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 1), .hold)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 2), .enable)
        XCTAssertEqual(lighting.observe(dark: false, capturedAt: 3), .send)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 4), .hold)
        XCTAssertEqual(lighting.observe(dark: false, capturedAt: 5), .send)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 6), .hold)
        XCTAssertEqual(lighting.observe(dark: true, capturedAt: 7), .enable)
    }
}
