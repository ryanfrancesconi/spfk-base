// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// A crop as Adobe Camera Raw and Lightroom store it in `crs:CropTop`, `CropLeft`, `CropBottom`,
/// `CropRight` and `CropAngle`, with its perspective in `crs:PerspectiveVertical` and `PerspectiveHorizontal`.
///
/// Everything is in the file's stored pixels, before its orientation tag, as 0-1 fractions, y down, of
/// the picture after its perspective. `(left, top)` and `(right, bottom)` are the crop rectangle's own
/// top-left and bottom-right corners, not its bounding box. ``angle`` is degrees; the rectangle's x axis
/// in stored pixels is `(cos angle, sin angle)`.
public struct CameraRawCrop: Sendable, Hashable {
    public var top: Double
    public var left: Double
    public var bottom: Double
    public var right: Double
    public var angle: Double

    /// Lightroom's units: the correction's projective coefficient per long side, times 100.
    public var vertical: Double
    public var horizontal: Double

    public init(top: Double, left: Double, bottom: Double, right: Double, angle: Double, vertical: Double = 0, horizontal: Double = 0) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
        self.angle = angle
        self.vertical = vertical
        self.horizontal = horizontal
    }

    /// `crop`, drawn on the displayed picture of a `storedWidth × storedHeight` file tagged
    /// `fileOrientation`. A crop reaching outside the picture is written as the part it keeps.
    public init(_ crop: CropEdit, storedWidth: Int, storedHeight: Int, fileOrientation: Int) {
        let stored = crop.unoriented(fileOrientation: fileOrientation)
            .contained(imageWidth: storedWidth, imageHeight: storedHeight)
        let width = Double(storedWidth)
        let height = Double(storedHeight)
        let perspective = Self.lightroomPerspective(
            vertical: stored.vertical, horizontal: stored.horizontal, imageWidth: storedWidth, imageHeight: storedHeight
        )

        var corners = stored.corners(imageWidth: storedWidth, imageHeight: storedHeight)
        if stored.hasPerspective {
            let scale = cos(Self.tilt(vertical: stored.vertical, horizontal: stored.horizontal))
            let center = SIMD2(width, height) / 2
            corners = corners.map { center + scale * ($0 - center) }
        }

        self.init(
            top: corners[0].y / height,
            left: corners[0].x / width,
            bottom: corners[2].y / height,
            right: corners[2].x / width,
            angle: stored.straighten == 0 ? 0 : -stored.straighten,
            vertical: perspective.vertical,
            horizontal: perspective.horizontal
        )
    }

    /// The inverse of ``init(_:storedWidth:storedHeight:fileOrientation:)``, as Freeform. Both
    /// perspective values set give ``PerspectiveOrder/combined``.
    public func cropEdit(storedWidth: Int, storedHeight: Int, fileOrientation: Int) -> CropEdit {
        let width = Double(storedWidth)
        let height = Double(storedHeight)
        guard width > 0, height > 0 else { return CropEdit() }

        let angles = Self.perspectiveAngles(
            lightroomVertical: vertical, lightroomHorizontal: horizontal, imageWidth: storedWidth, imageHeight: storedHeight
        )

        var topLeft = SIMD2(left * width, top * height)
        var bottomRight = SIMD2(right * width, bottom * height)
        if angles.vertical != 0 || angles.horizontal != 0 {
            let scale = 1 / cos(Self.tilt(vertical: angles.vertical, horizontal: angles.horizontal))
            let frameCenter = SIMD2(width, height) / 2
            topLeft = frameCenter + scale * (topLeft - frameCenter)
            bottomRight = frameCenter + scale * (bottomRight - frameCenter)
        }
        let center = (topLeft + bottomRight) / 2
        let diagonal = bottomRight - topLeft

        let radians = angle * .pi / 180
        let xAxis = SIMD2(cos(radians), sin(radians))
        let yAxis = SIMD2(-sin(radians), cos(radians))

        return CropEdit(
            centerX: center.x / width - 0.5,
            centerY: center.y / height - 0.5,
            width: (diagonal * xAxis).sum() / width,
            height: (diagonal * yAxis).sum() / height,
            straighten: angle == 0 ? 0 : -angle,
            vertical: angles.vertical,
            horizontal: angles.horizontal,
            perspectiveOrder: .combined
        ).oriented(fileOrientation: fileOrientation)
    }
}

// MARK: - Perspective

extension CameraRawCrop {
    /// Lightroom's Vertical and Horizontal for a ``PerspectiveOrder/combined`` correction of `vertical`
    /// and `horizontal` degrees on a `imageWidth × imageHeight` picture, in the same frame.
    public static func lightroomPerspective(vertical: Double, horizontal: Double, imageWidth: Int, imageHeight: Int) -> (vertical: Double, horizontal: Double) {
        let tilt = tilt(vertical: vertical, horizontal: horizontal)
        guard tilt > 0 else { return (0, 0) }

        let coefficient = 100 * tan(tilt) * longSideOverFocal(imageWidth: imageWidth, imageHeight: imageHeight)
        let degrees = tilt * 180 / .pi
        return (coefficient * vertical / degrees, coefficient * horizontal / degrees)
    }

    /// The inverse of ``lightroomPerspective(vertical:horizontal:imageWidth:imageHeight:)``: degrees.
    public static func perspectiveAngles(
        lightroomVertical: Double,
        lightroomHorizontal: Double,
        imageWidth: Int,
        imageHeight: Int
    ) -> (vertical: Double, horizontal: Double) {
        let magnitude = (lightroomVertical * lightroomVertical + lightroomHorizontal * lightroomHorizontal).squareRoot() / 100
        let ratio = longSideOverFocal(imageWidth: imageWidth, imageHeight: imageHeight)
        guard magnitude > 0, ratio > 0 else { return (0, 0) }

        let degrees = atan(magnitude / ratio) * 180 / .pi
        return (degrees * lightroomVertical / (100 * magnitude), degrees * lightroomHorizontal / (100 * magnitude))
    }

    /// The combined tilt in radians.
    static func tilt(vertical: Double, horizontal: Double) -> Double {
        (vertical * vertical + horizontal * horizontal).squareRoot() * .pi / 180
    }

    /// The long side over ``CropEdit/perspectiveFocalLength`` in pixels: the same in either frame.
    private static func longSideOverFocal(imageWidth: Int, imageHeight: Int) -> Double {
        let width = Double(imageWidth)
        let height = Double(imageHeight)
        let focal = CropEdit.perspectiveFocalLength / 43.27 * (width * width + height * height).squareRoot()
        return focal > 0 ? max(width, height) / focal : 0
    }
}

// MARK: - Codable

extension CameraRawCrop: Codable {
    private enum CodingKeys: String, CodingKey {
        case top, left, bottom, right, angle, vertical, horizontal
    }

    /// A missing perspective reads as none, so data written before it existed still reads.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)

        self.init(
            top: try c.decode(Double.self, forKey: .top),
            left: try c.decode(Double.self, forKey: .left),
            bottom: try c.decode(Double.self, forKey: .bottom),
            right: try c.decode(Double.self, forKey: .right),
            angle: try c.decode(Double.self, forKey: .angle),
            vertical: try c.decodeIfPresent(Double.self, forKey: .vertical) ?? 0,
            horizontal: try c.decodeIfPresent(Double.self, forKey: .horizontal) ?? 0
        )
    }
}

// MARK: - Editing

extension CropEdit {
    /// The largest combined tilt a RAW or DNG takes, in degrees: where TorchTag's picture and
    /// Lightroom's stay within a few pixels of each other.
    public static let cameraRawPerspectiveLimit = 17.5

    /// `vertical` and `horizontal` degrees limited to ``cameraRawPerspectiveLimit`` along their own
    /// direction, then moved to the nearest angles Lightroom's whole-number values can hold.
    static func cameraRawAngles(vertical: Double, horizontal: Double, imageWidth: Int, imageHeight: Int) -> (vertical: Double, horizontal: Double) {
        var vertical = vertical
        var horizontal = horizontal
        let tilt = (vertical * vertical + horizontal * horizontal).squareRoot()
        if tilt > cameraRawPerspectiveLimit {
            vertical *= cameraRawPerspectiveLimit / tilt
            horizontal *= cameraRawPerspectiveLimit / tilt
        }

        let lightroom = CameraRawCrop.lightroomPerspective(vertical: vertical, horizontal: horizontal, imageWidth: imageWidth, imageHeight: imageHeight)

        func angles(_ rule: FloatingPointRoundingRule) -> (vertical: Double, horizontal: Double) {
            CameraRawCrop.perspectiveAngles(
                lightroomVertical: lightroom.vertical.rounded(rule),
                lightroomHorizontal: lightroom.horizontal.rounded(rule),
                imageWidth: imageWidth,
                imageHeight: imageHeight
            )
        }

        let nearest = angles(.toNearestOrAwayFromZero)
        let nearestTilt = (nearest.vertical * nearest.vertical + nearest.horizontal * nearest.horizontal).squareRoot()
        return nearestTilt > cameraRawPerspectiveLimit ? angles(.towardZero) : nearest
    }
}
