// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import CryptoKit
import Foundation

extension URL {
    /// The key a cache files this URL's entries under: lowercase hex SHA-256 of ``absoluteString``.
    /// It says nothing about the file's contents.
    ///
    /// **This value is an on-disk filename** in `BookmarkDataStore`, `ImageDataStore`,
    /// `WaveformDataStore` and `VideoFrameDataStore`, so its output can never change -- every cached
    /// entry is addressed by it. `URLCacheKeyTests` pins the encoding against fixed vectors.
    ///
    /// Hex is built through a lookup table rather than `String(format: "%02x")`: the formatter is
    /// called once per byte and dominates, measured 2026-09-04 at 273 ms against 8.7 ms for 10,000
    /// URLs (`swiftc -O`). `resolveBookmarks` derives one per element on every playlist read.
    public var cacheKey: String {
        var out = [UInt8]()
        out.reserveCapacity(SHA256.byteCount * 2)

        for byte in SHA256.hash(data: Data(absoluteString.utf8)) {
            out.append(Self.hexDigits[Int(byte >> 4)])
            out.append(Self.hexDigits[Int(byte & 0x0F)])
        }

        return String(decoding: out, as: UTF8.self)
    }

    private static let hexDigits: [UInt8] = Array("0123456789abcdef".utf8)
}
