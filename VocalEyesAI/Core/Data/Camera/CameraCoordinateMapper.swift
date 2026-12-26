import CoreGraphics

struct CameraCoordinateMapper: Sendable {
    let orientation: CameraLandscapeOrientation
    let isMirrored: Bool

    init(orientation: CameraLandscapeOrientation, isMirrored: Bool = true) {
        self.orientation = orientation
        self.isMirrored = isMirrored
    }

    func displayPoint(
        _ point: NormalizedPoint,
        imageSize: CGSize,
        containerSize: CGSize
    ) -> CGPoint {
        // Video-output landmarks are already delivered in the active landscape
        // buffer coordinate space. Rotation is applied to the capture connection,
        // so rotating here would rotate the landmarks a second time.
        let displayPoint = isMirrored
            ? NormalizedPoint(x: 1 - point.x, y: point.y)
            : point

        let scale = max(
            containerSize.width / imageSize.width,
            containerSize.height / imageSize.height
        )
        let displayedSize = CGSize(
            width: imageSize.width * scale,
            height: imageSize.height * scale
        )
        let crop = CGPoint(
            x: (displayedSize.width - containerSize.width) / 2,
            y: (displayedSize.height - containerSize.height) / 2
        )

        return CGPoint(
            x: displayPoint.x * displayedSize.width - crop.x,
            y: (1 - displayPoint.y) * displayedSize.height - crop.y
        )
    }

    func displayOval(
        _ oval: NormalizedOval,
        imageSize: CGSize,
        containerSize: CGSize
    ) -> CGRect {
        let center = displayPoint(
            oval.center,
            imageSize: imageSize,
            containerSize: containerSize
        )
        let horizontalEdge = displayPoint(
            NormalizedPoint(x: oval.x, y: oval.center.y),
            imageSize: imageSize,
            containerSize: containerSize
        )
        let verticalEdge = displayPoint(
            NormalizedPoint(x: oval.center.x, y: oval.y),
            imageSize: imageSize,
            containerSize: containerSize
        )
        let radiusX = abs(center.x - horizontalEdge.x)
        let radiusY = abs(center.y - verticalEdge.y)

        return CGRect(
            x: center.x - radiusX,
            y: center.y - radiusY,
            width: radiusX * 2,
            height: radiusY * 2
        )
    }

    func displayRect(
        _ rect: NormalizedRect,
        imageSize: CGSize,
        containerSize: CGSize
    ) -> CGRect {
        let corners = [
            NormalizedPoint(x: rect.x, y: rect.y),
            NormalizedPoint(x: rect.x + rect.width, y: rect.y),
            NormalizedPoint(x: rect.x, y: rect.y + rect.height),
            NormalizedPoint(x: rect.x + rect.width, y: rect.y + rect.height)
        ].map {
            displayPoint($0, imageSize: imageSize, containerSize: containerSize)
        }
        let xs = corners.map(\.x)
        let ys = corners.map(\.y)
        return CGRect(
            x: xs.min() ?? 0,
            y: ys.min() ?? 0,
            width: (xs.max() ?? 0) - (xs.min() ?? 0),
            height: (ys.max() ?? 0) - (ys.min() ?? 0)
        )
    }
}
