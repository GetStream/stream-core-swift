//
// Copyright © 2027 Stream.io Inc. All rights reserved.
//

import Foundation

/// The type is designed to store the JWT and the user it is related to.
public struct UserToken: Codable, Equatable, ExpressibleByStringLiteral, Sendable {
    public let rawValue: String
    /// The `user_id` from the JWT payload, or an empty string if the token does not contain it.
    public let userId: String
    /// The expiration date from the JWT payload, or `nil` if the token does not expire.
    public let expiration: Date?

    private enum CodingKeys: String, CodingKey {
        case rawValue
    }

    /// Created a new `Token` instance.
    /// - Parameter value: The JWT string value. It must be in valid format and contain `user_id` in payload.
    public init(stringLiteral value: StringLiteralType) {
        self.init(rawValue: value)
    }

    /// Creates a `Token` instance from the provided `rawValue`.
    /// - Parameter rawValue: The token string in JWT format.
    public init(rawValue: String) {
        let payload = rawValue.jwtPayload
        self.init(
            rawValue: rawValue,
            userId: payload?["user_id"] as? String ?? "",
            expiration: (payload?["exp"] as? Int64).map { Date(timeIntervalSince1970: TimeInterval($0)) }
        )
    }

    /// Creates a `Token` instance without reading the user id and expiration from the `rawValue`.
    public init(rawValue: String, userId: String, expiration: Date?) {
        self.rawValue = rawValue
        self.userId = userId
        self.expiration = expiration
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        try self.init(
            rawValue: container.decode(String.self)
        )
    }
}

extension ClientError {
    public class InvalidToken: ClientError, @unchecked Sendable {}
}

public extension UserToken {
    static let empty = UserToken(rawValue: "")
}

private extension String {
    var jwtPayload: [String: Any]? {
        let parts = split(separator: ".")

        if parts.count == 3,
           let payloadData = jwtDecodeBase64(String(parts[1])),
           let json = (try? JSONSerialization.jsonObject(with: payloadData)) as? [String: Any] {
            return json
        }

        return nil
    }

    func jwtDecodeBase64(_ input: String) -> Data? {
        let removeEndingCount = input.count % 4
        let ending = removeEndingCount > 0 ? String(repeating: "=", count: 4 - removeEndingCount) : ""
        let base64 = input.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + ending

        return Data(base64Encoded: base64)
    }
}
