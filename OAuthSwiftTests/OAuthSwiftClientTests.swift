//
//  OAuthSwiftClientTests.swift
//  OAuthSwift
//
//  Created by phimage on 19/11/15.
//  Copyright © 2015 Dongri Jin. All rights reserved.
//

import XCTest
@testable import OAuthSwift

class OAuthSwiftClientTests: XCTestCase {

    let client = OAuthSwiftClient(consumerKey: "", consumerSecret: "")
    let url = "http://www.example.com"
    let emptyParameters = OAuthSwift.Parameters()

    override func setUp() {
        super.setUp()
        
        //client.credential.version = .OAuth2
    }
    
    override func tearDown() {
        super.tearDown()
    }

    func testMakeRequest() {
        testMakeRequest(.GET, url:url, emptyParameters, url)
        testMakeRequest(.GET, url:url, ["a":"a"], "\(url)?a=a")
        testMakeRequest(.GET, url:url, ["a":"a", "b":"b"], "\(url)?a=a&b=b")
    }
    
    func testMakeRequestViaNSURLRequest() {
        testMakeNSURLRequest(.GET, url)
        testMakeNSURLRequest(.POST, url)
        testMakeNSURLRequest(.GET, url + "?a=a")
        testMakeNSURLRequest(.GET, url + "?a=a&b=b")
    }

    func testMakePOSTRequest_EmptyParameter() {
        testMakeRequest(.POST, url:url, emptyParameters, url, nil)
    }
    
    func testMakePOSTRequestOneParameter() {
        testMakeRequest(.POST, url:url, ["a":"a"], url, ["a":"a"])
    }

    func testMakePOSTRequestTwoParameters() {
        testMakeRequest(.POST, url:url, ["a":"a", "b":"b"], url, ["a":"a", "b":"b"])
    }

    func testMakePOSTRequestParameterInURL() {
        testMakeRequest(.POST, url:"\(url)?c=c", ["a":"a", "b":"b"], "\(url)?c=c", ["a":"a", "b":"b"])
    }

    func testMakeRequestURLWithQuery() {
        testMakeRequest(.GET, url:"\(url)?a=a", emptyParameters, "\(url)?a=a")
        testMakeRequest(.GET, url:"\(url)?a=a&b=b", emptyParameters, "\(url)?a=a&b=b")
    }
    
    func testMakeRequestURLWithQueryAndParams() {
        testMakeRequest(.GET, url:"\(url)?a=a", ["c":"c"], "\(url)?a=a&c=c")
        testMakeRequest(.GET, url:"\(url)?a=a&b=b", ["c":"c"], "\(url)?a=a&b=b&c=c")
    }
    
    func testMakePUTRequestWithBody() {
        testMakeRequestWithBody(.PUT, url:url, emptyParameters, url, "BodyContent".data(using: .utf8)!)
    }

    func testMakeRequest(_ method: OAuthSwiftHTTPRequest.Method, url: String,_ parameters: OAuthSwift.Parameters,_ expectedURL: String, _ expectedBodyJSONDictionary: [String:String]? = nil) {

        let request = client.makeRequest(url, method: method, parameters: parameters, headers: ["Content-Type": "application/json"])!

        XCTAssertEqual(request.config.url, URL(string: url)!)
        XCTAssertEqual(request.config.httpMethod, method)
        XCTAssertEqualDictionaries(request.config.parameters as! [String:String], parameters as! [String:String])
        
        do {
            let urlRequest = try request.makeRequest()
            if let expectedJSON = expectedBodyJSONDictionary {
                if let body = urlRequest.httpBody {
                    if let json = ((try? JSONSerialization.jsonObject(with: body, options: []) as? [String:String]) as [String : String]??) {
                        XCTAssertEqualDictionaries(json!, expectedJSON)
                    } else {
                        if let string = String(data: body, encoding: request.config.dataEncoding) {
                            XCTFail("Not json but string \(string)")
                        } else {
                            XCTFail("Not decodable")
                        }
                    }
                } else {
                    XCTFail("No body")
                }
            }
            XCTAssertEqualURL(urlRequest.url!, URL(string: expectedURL)!)
            
        } catch let e {
            XCTFail("\(e)")
        }
    }

    func testMakeRequestWithBody(_ method: OAuthSwiftHTTPRequest.Method, url: String, _ parameters: OAuthSwift.Parameters, _ expectedURL: String, _ expectedBody: Data) {
        let request = client.makeRequest(url, method: method, parameters: parameters, headers: ["Content-Type": "foobar"], body: expectedBody)!

        XCTAssertEqual(request.config.url, URL(string: url)!)
        XCTAssertEqual(request.config.httpMethod, method)
        XCTAssertEqualDictionaries(request.config.parameters as! [String:String], parameters as! [String:String])
        XCTAssertEqual(request.config.urlRequest.httpBody, expectedBody)
    }

    func testMakeNSURLRequest(_ method: OAuthSwiftHTTPRequest.Method,_ urlString: String) {

        let url = URL(string: urlString)!
        var nsURLRequest = URLRequest(url: url)
        nsURLRequest.httpMethod = method.rawValue

        let request = client.makeRequest(nsURLRequest)

        XCTAssertEqual(request.config.url!, url)
        XCTAssertEqual(request.config.httpMethod, method)
        XCTAssertEqualDictionaries(request.config.parameters as! [String:String], [:])

        do {
            let urlFromRequest = try request.makeRequest()
            XCTAssertEqualURL(urlFromRequest.url!, url)
        } catch let e {
            XCTFail("\(e)")
        }
    }

    // MARK: timeout and cookies

    func testRequestDefaultTimeoutAndCookies() throws {
        XCTAssertEqual(client.timeoutInterval, 60)
        XCTAssertFalse(client.httpShouldHandleCookies)

        let request = client.makeRequest(url, method: .GET)!
        XCTAssertEqual(request.config.urlRequest.timeoutInterval, 60)
        XCTAssertFalse(request.config.urlRequest.httpShouldHandleCookies)

        let urlRequest = try request.makeRequest()
        XCTAssertEqual(urlRequest.timeoutInterval, 60)
        XCTAssertFalse(urlRequest.httpShouldHandleCookies)
    }

    func testRequestTimeoutAndCookies() throws {
        client.timeoutInterval = 300
        client.httpShouldHandleCookies = true

        // the request which is sent
        let urlRequest = try client.makeRequest(url, method: .POST, parameters: ["a": "a"])!.makeRequest()
        XCTAssertEqual(urlRequest.timeoutInterval, 300)
        XCTAssertTrue(urlRequest.httpShouldHandleCookies)

        let binary = "binary".data(using: OAuthSwiftDataEncoding)!
        let multiparts = [ OAuthSwiftMultipartData(name: "media", data: binary, fileName: "file", mimeType: "image/jpeg") ]
        let multipartRequest = try client.makeMultiPartRequest(url, method: .POST, multiparts: multiparts)!.makeRequest()
        XCTAssertEqual(multipartRequest.timeoutInterval, 300)
        XCTAssertTrue(multipartRequest.httpShouldHandleCookies)
    }

    func testURLRequestKeepsItsTimeoutAndCookies() throws {
        client.timeoutInterval = 300
        client.httpShouldHandleCookies = false

        var given = URLRequest(url: URL(string: url)!)
        given.timeoutInterval = 5
        given.httpShouldHandleCookies = true

        let urlRequest = try client.makeRequest(given).makeRequest()
        XCTAssertEqual(urlRequest.timeoutInterval, 5)
        XCTAssertTrue(urlRequest.httpShouldHandleCookies)
    }

    // MARK: OAuth 1 signature of a multipart request

    /// The OAuth parameters of the `Authorization` header: OAuth oauth_nonce="...", oauth_signature="..."
    func oauthParameters(of request: OAuthSwiftHTTPRequest) -> [String: String] {
        var parameters = [String: String]()
        let authorization = request.config.urlRequest.value(forHTTPHeaderField: "Authorization") ?? ""
        for component in authorization.dropFirst("OAuth ".count).components(separatedBy: ", ") {
            let pair = component.components(separatedBy: "=")
            if pair.count == 2 {
                parameters[pair[0]] = pair[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")).removingPercentEncoding
            }
        }
        return parameters
    }

    /// The signature of the request, computed again with these parameters of the body
    func expectedSignature(of request: OAuthSwiftHTTPRequest, bodyParameters: [String: String], client: OAuthSwiftClient) -> String {
        var parameters: OAuthSwift.Parameters = oauthParameters(of: request)
        parameters.removeValue(forKey: "oauth_signature")
        for (name, value) in bodyParameters {
            parameters[name] = value
        }
        return client.credential.signature(method: .POST, url: URL(string: url)!, parameters: parameters)
    }

    func makeOAuth1Client() -> OAuthSwiftClient {
        return OAuthSwiftClient(consumerKey: "key", consumerSecret: "secret", oauthToken: "token", oauthTokenSecret: "tokensecret", version: .oauth1)
    }

    func testMultipartParametersAreSigned() {
        let client = makeOAuth1Client()
        let file = OAuthSwiftMultipartData(name: "file", data: Data("binary".utf8), fileName: "file.txt", mimeType: "text/plain")

        let request = client.makeMultiPartRequest(url, method: .POST, parameters: ["description": "My file"], multiparts: [file])!

        let signature = oauthParameters(of: request)["oauth_signature"]
        XCTAssertNotNil(signature)
        XCTAssertEqual(signature, expectedSignature(of: request, bodyParameters: ["description": "My file"], client: client))
        XCTAssertNotEqual(signature, expectedSignature(of: request, bodyParameters: [:], client: client))
    }

    /// For a server which signs no parameter of a multipart body (RFC 5849): the fields are given as parts
    func testMultipartFieldsGivenAsPartsAreNotSigned() {
        let client = makeOAuth1Client()
        let multiparts = [
            OAuthSwiftMultipartData(name: "description", data: Data("My file".utf8), fileName: nil, mimeType: nil),
            OAuthSwiftMultipartData(name: "file", data: Data("binary".utf8), fileName: "file.txt", mimeType: "text/plain")
        ]

        let request = client.makeMultiPartRequest(url, method: .POST, parameters: [:], multiparts: multiparts)!

        let signature = oauthParameters(of: request)["oauth_signature"]
        XCTAssertNotNil(signature)
        XCTAssertEqual(signature, expectedSignature(of: request, bodyParameters: [:], client: client))

        // the field is in the body, written as a parameter would be
        let body = String(data: request.config.urlRequest.httpBody!, encoding: OAuthSwiftDataEncoding)
        XCTAssertTrue(body?.contains("Content-Disposition: form-data; name=\"description\"\r\n\r\nMy file\r\n") == true)
        XCTAssertTrue(body?.contains("Content-Disposition: form-data; name=\"file\"; filename=\"file.txt\"\r\nContent-Type: text/plain\r\n\r\nbinary\r\n") == true)
    }

    func testMultiPartBodyFromParams() {
        let binary = "binary".data(using: OAuthSwiftDataEncoding)!
        let parameters: OAuthSwift.Parameters = [ "media": binary, "a": "b" ]
        let data = client.multiPartBody(from: parameters, boundary: "boundary")
        let result = String(data: data, encoding: OAuthSwiftDataEncoding)!

        let expectedString = "--boundary\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\nb\r\n--boundary\r\nContent-Disposition: form-data; name=\"media\"; filename=\"file\"\r\nContent-Type: image/jpeg\r\n\r\nbinary\r\n--boundary--\r\n"
        XCTAssertEqual(result, expectedString)
    }

    func testMakeMultipartRequest() {
        let binary = "binary".data(using: OAuthSwiftDataEncoding)!
        let multiparts = [ OAuthSwiftMultipartData(name: "media", data: binary, fileName: "file", mimeType: "image/jpeg") ]
        let request = client.makeMultiPartRequest(url, method: .POST, multiparts: multiparts)!

        XCTAssertEqualURL(request.config.url!, URL(string: url)!)

        let bodyString = String(data: request.config.urlRequest.httpBody!, encoding: OAuthSwiftDataEncoding)
        XCTAssertTrue(bodyString?.contains("image/jpeg\r\n\r\nbinary\r\n") == true)
    }

    func testMakeMultipartRequestWithParameter() {
        let binary = "binary".data(using: OAuthSwiftDataEncoding)!
        let multiparts = [ OAuthSwiftMultipartData(name: "media", data: binary, fileName: "file", mimeType: "image/jpeg") ]
        let parameters: OAuthSwift.Parameters = [ "a": "b" ]
        let request = client.makeMultiPartRequest(url, method: .POST, parameters: parameters, multiparts: multiparts)!

        XCTAssertEqualURL(request.config.url!, URL(string: url)!)

        let bodyString = String(data: request.config.urlRequest.httpBody!, encoding: OAuthSwiftDataEncoding)
        XCTAssertTrue(bodyString?.contains("image/jpeg\r\n\r\nbinary\r\n") == true)
        XCTAssertTrue(bodyString?.contains("form-data; name=\"a\"\r\n\r\nb") == true)
    }

}

extension XCTestCase {
    
    func XCTAssertEqualURL(_ first: URL, _ second: URL, _ message: String = "") {
        
        let firstC = URLComponents(url: first, resolvingAgainstBaseURL: false)!
        let secondC = URLComponents(url: second, resolvingAgainstBaseURL: false)!
        
        XCTAssertEqual(firstC.host, secondC.host, "host:" + message)
        XCTAssertEqual(firstC.scheme, secondC.scheme, "scheme:" + message)
        XCTAssertEqual(firstC.path, secondC.path, "path:" + message)
        XCTAssertEqual(firstC.user, secondC.user, "user:" + message)
        XCTAssertEqual(firstC.password, secondC.password, "password:" + message)
        if let firstItems = firstC.queryItems {
            if let secondItems = secondC.queryItems {
                XCTAssertEqual(firstItems.sorted(by: { $0.name > $1.name }), secondItems.sorted(by: { $0.name > $1.name }),  "queryItems:" + message)
            } else {
                XCTFail("queryItems:" + message)
            }
        }
        else  if let _ = secondC.queryItems {
            XCTFail("queryItems:" + message)
        }
    }

    func XCTAssertEqualDictionaries<S, T: Equatable>(_ first: [S:T], _ second: [S:T], _ message: String = "") {
        XCTAssertTrue(first == second, message.isEmpty ? "\(first) != \(second)" : message)
    }

}
