//
// Copyright © 2026 Stream.io Inc. All rights reserved.
//

import Foundation

public final class CreateDeviceRequest: @unchecked Sendable, Codable, JSONEncodable, Hashable {
    /// What `id` holds for a Firebase device.
    public enum IdType: String, Sendable, Codable, CaseIterable {
        /// A Firebase Installation ID.
        case fid
        /// An FCM registration token.
        case token
        case unknown = "_unknown"

        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let decodedValue = try? container.decode(String.self),
               let value = Self(rawValue: decodedValue) {
                self = value
            } else {
                self = .unknown
            }
        }
    }

    public enum PushProvider: String, Sendable, Codable, CaseIterable {
        case apn
        case firebase
        case huawei
        case xiaomi
        case unknown = "_unknown"

        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let decodedValue = try? container.decode(String.self),
               let value = Self(rawValue: decodedValue) {
                self = value
            } else {
                self = .unknown
            }
        }
    }
    
    public var hardwareId: String?
    public var id: String
    /// What `id` holds for a Firebase device. When `nil`, the backend keeps the stored value, or uses `token` for a new device.
    public var idType: IdType?
    public var pushProvider: PushProvider
    public var pushProviderName: String?
    public var voipToken: Bool?

    public init(hardwareId: String? = nil, id: String, idType: IdType? = nil, pushProvider: PushProvider, pushProviderName: String? = nil, voipToken: Bool? = nil) {
        self.hardwareId = hardwareId
        self.id = id
        self.idType = idType
        self.pushProvider = pushProvider
        self.pushProviderName = pushProviderName
        self.voipToken = voipToken
    }
    
    public enum CodingKeys: String, CodingKey, CaseIterable {
        case hardwareId = "hardware_id"
        case id
        case idType = "id_type"
        case pushProvider = "push_provider"
        case pushProviderName = "push_provider_name"
        case voipToken = "voip_token"
    }
    
    public static func == (lhs: CreateDeviceRequest, rhs: CreateDeviceRequest) -> Bool {
        lhs.hardwareId == rhs.hardwareId &&
            lhs.id == rhs.id &&
            lhs.idType == rhs.idType &&
            lhs.pushProvider == rhs.pushProvider &&
            lhs.pushProviderName == rhs.pushProviderName &&
            lhs.voipToken == rhs.voipToken
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(hardwareId)
        hasher.combine(id)
        hasher.combine(idType)
        hasher.combine(pushProvider)
        hasher.combine(pushProviderName)
        hasher.combine(voipToken)
    }
}
