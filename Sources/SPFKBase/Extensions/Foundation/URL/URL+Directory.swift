// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

extension URL {
    public var isEmpty: Bool {
        guard isDirectoryOrPackage else { return false }

        return directoryContents?.isEmpty == true
    }

    /// FileManager convenience: [.skipsSubdirectoryDescendants, .skipsHiddenFiles]
    /// - Parameter url: The directory to list files from
    /// - Returns: a shallow (non-recursive) URL array of visible files or nil if unable
    /// to read the directory
    public var directoryContents: [URL]? {
        try? listDirectory()
    }

    /// FileManager convenience: [.skipsSubdirectoryDescendants, .skipsHiddenFiles]
    /// - Parameter url: The directory to list files from
    /// - Returns: a shallow (non-recursive) URL array of visible files or nil if unable
    /// to read the directory
    public func listDirectory(options mask: FileManager.DirectoryEnumerationOptions? = nil) throws -> [URL] {
        guard exists else {
            throw NSError(description: "\(self.path) doesn't exist")
        }

        guard isDirectoryOrPackage else {
            throw NSError(description: "\(self.path) isn't a directory")
        }

        let resourceKeys: [URLResourceKey] = [.creationDateKey, .isDirectoryKey]

        let mask = mask ?? [.skipsSubdirectoryDescendants, .skipsHiddenFiles]

        return try FileManager.default.contentsOfDirectory(
            at: self,
            includingPropertiesForKeys: resourceKeys,
            options: mask
        ).sorted {
            $0.lastPathComponent.standardCompare(with: $1.lastPathComponent, ascending: true)
        }
    }
}
