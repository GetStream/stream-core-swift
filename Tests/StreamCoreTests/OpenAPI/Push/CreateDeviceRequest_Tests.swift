//
// Copyright © 2026 Stream.io Inc. All rights reserved.
//

import Foundation
@testable import StreamCore
import Testing

struct CreateDeviceRequest_Tests {
    @Test
    func idType_isEncodedWhenSet() throws {
        let subject = CreateDeviceRequest(id: "fid", idType: .fid, pushProvider: .firebase)
        let object = try encodedObject(subject)
        #expect(object["id_type"] as? String == "fid")
    }

    @Test
    func idType_isOmittedWhenNil() throws {
        let subject = CreateDeviceRequest(id: "token", pushProvider: .firebase)
        let object = try encodedObject(subject)
        #expect(object["id_type"] == nil)
    }

    @Test
    func idType_distinguishesRequests() {
        let token = CreateDeviceRequest(id: "id", idType: .token, pushProvider: .firebase)
        let fid = CreateDeviceRequest(id: "id", idType: .fid, pushProvider: .firebase)
        #expect(token != fid)
        #expect(Set([token, fid]).count == 2)
    }

    @Test
    func idType_decodesUnknownValue() throws {
        let data = Data(#"{"id":"id","push_provider":"firebase","id_type":"other"}"#.utf8)
        let subject = try JSONDecoder.streamCore.decode(CreateDeviceRequest.self, from: data)
        #expect(subject.idType == CreateDeviceRequest.IdType(rawValue: "other"))
    }

    private func encodedObject(_ request: CreateDeviceRequest) throws -> [String: Any] {
        let encoded = try JSONEncoder.streamCore.encode(request)
        return try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    }
}
