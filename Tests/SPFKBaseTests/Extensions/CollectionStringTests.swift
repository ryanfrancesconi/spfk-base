import Foundation
@testable import SPFKBase
import Testing

@Suite("Collection String Extensions")
struct CollectionStringTests {
    @Test("pluralString returns s for non-one counts")
    func pluralString() {
        #expect([1, 2, 3].pluralString == "s")
        #expect([1].pluralString == "")
        #expect([Int]().pluralString == "s")
    }
}
