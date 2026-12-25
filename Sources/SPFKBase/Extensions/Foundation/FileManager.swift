// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

extension FileManager {
    public func isInTrash(_ url: URL) -> Bool {
        var relationship: URLRelationship = .other

        try? getRelationship(
            &relationship,
            of: .trashDirectory,
            in: .allDomainsMask,
            toItemAt: url
        )

        return relationship == .contains
    }
}
