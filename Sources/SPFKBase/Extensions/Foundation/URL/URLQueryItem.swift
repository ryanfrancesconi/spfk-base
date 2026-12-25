// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

extension [URLQueryItem] {
    /// The items percent-encoded and joined as `name=value&name=value`. A nil value is empty.
    public var queryString: String {
        map {
            let name = $0.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.name
            let value = ($0.value ?? "").addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value ?? ""
            return "\(name)=\(value)"
        }.joined(separator: "&")
    }
}
