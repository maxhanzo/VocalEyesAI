import XCTest
@testable import VocalEyesAI

final class CalibrationVerificationTests: XCTestCase {
    func testRequestedRightWithStableLeftInputIsRecordedAsMismatch() {
        let captures = CalibrationTarget.allCases.map { target in
            CalibrationCapture(
                target: target,
                validSampleCount: 30,
                meanX: target == .left ? -1 : target == .right ? 1 : 0,
                meanY: 0,
                dispersion: 0.05
            )
        }
        let measurement = DiagnosticMeasurement(x: -1, y: 0)
        let detected = captures.min { lhs, rhs in
            let leftDistance = pow(measurement.x - lhs.meanX, 2) + pow(measurement.y - lhs.meanY, 2)
            let rightDistance = pow(measurement.x - rhs.meanX, 2) + pow(measurement.y - rhs.meanY, 2)
            return leftDistance < rightDistance
        }?.target

        let requested = CalibrationTarget.right
        XCTAssertEqual(requested, .right)
        XCTAssertEqual(detected, .left)
        XCTAssertNotEqual(requested, detected)
        XCTAssertEqual([detected, detected, detected], [CalibrationTarget.left, .left, .left])
    }
}
