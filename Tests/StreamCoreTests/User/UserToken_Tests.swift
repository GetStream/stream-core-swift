//
// Copyright © 2027 Stream.io Inc. All rights reserved.
//

import Foundation
@testable import StreamCore
import XCTest

final class UserToken_Tests: XCTestCase {
    private let validJWT = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VyX2lkIjoibHVrZV9za3l3YWxrZXIifQ.kFSLHRB5X62t0Zlc7nwczWUfsQMwfkpylC6jCUZ6Mc0"

    func test_init_whenValidJWT_thenUserIdIsParsed() {
        let subject = UserToken(rawValue: validJWT)
        XCTAssertEqual(subject.rawValue, validJWT)
        XCTAssertEqual(subject.userId, "luke_skywalker")
        XCTAssertNil(subject.expiration)
    }

    func test_init_whenStringLiteral_thenUserIdIsParsed() {
        let subject: UserToken = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VyX2lkIjoibHVrZV9za3l3YWxrZXIifQ.kFSLHRB5X62t0Zlc7nwczWUfsQMwfkpylC6jCUZ6Mc0"
        XCTAssertEqual(subject.userId, "luke_skywalker")
    }

    func test_init_whenNoUserId_thenUserIdIsEmpty() {
        let jwt = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VyIjoibHVrZV9za3l3YWxrZXIifQ.4d5JxYi_bcpvQJZix-goe534b_CsSM1dV-lEuq1L-1g"
        let subject = UserToken(rawValue: jwt)
        XCTAssertEqual(subject.rawValue, jwt)
        XCTAssertEqual(subject.userId, "")
    }

    func test_init_whenNotJWT_thenUserIdIsEmpty() {
        for rawValue in ["", "token", "a.b.c", "..", "one.two.three.four"] {
            let subject = UserToken(rawValue: rawValue)
            XCTAssertEqual(subject.rawValue, rawValue)
            XCTAssertEqual(subject.userId, "")
            XCTAssertNil(subject.expiration)
        }
        XCTAssertEqual(UserToken.empty.userId, "")
    }

    func test_init_whenExpirationInTheFuture_thenExpirationIsParsed() {
        let subject = UserToken(rawValue: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VyX2lkIjoibHVrZV9za3l3YWxrZXIiLCJleHAiOjI1NTMzODE1Mjl9.i1vpWu_9uV6DO7eIYuUokQxfMaTgh-Xq089wKLGw_sY")
        XCTAssertEqual(subject.expiration, Date(timeIntervalSince1970: 2_553_381_529))
    }

    func test_init_whenExpirationInThePast_thenExpirationIsParsed() {
        let subject = UserToken(rawValue: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VyX2lkIjoibHVrZV9za3l3YWxrZXIiLCJleHAiOjE2MDY2OTY3Mjl9.AkmNHUTKEFR8UP0W2HLFsS006Bi2IT7-fzMtJuI_J9Q")
        XCTAssertEqual(subject.expiration, Date(timeIntervalSince1970: 1_606_696_729))
    }

    func test_init_whenExplicitValues_thenPayloadIsNotParsed() {
        let expiration = Date(timeIntervalSince1970: 100)
        let subject = UserToken(rawValue: validJWT, userId: "leia_organa", expiration: expiration)
        XCTAssertEqual(subject.rawValue, validJWT)
        XCTAssertEqual(subject.userId, "leia_organa")
        XCTAssertEqual(subject.expiration, expiration)
    }

    func test_decode_thenUserIdIsParsed() throws {
        let subject = try JSONDecoder().decode([UserToken].self, from: Data("[\"\(validJWT)\"]".utf8))
        XCTAssertEqual(subject, [UserToken(rawValue: validJWT)])
        XCTAssertEqual(subject.first?.userId, "luke_skywalker")
    }

    func test_encode_thenOnlyRawValueIsEncoded() throws {
        let data = try JSONEncoder().encode(UserToken(rawValue: validJWT))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(json, ["rawValue": validJWT])
    }
}
