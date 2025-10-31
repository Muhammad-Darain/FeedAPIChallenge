//
//  FeedAPIChallengeTests.swift
//  FeedAPIChallengeTests
//
//  Created by Muhammad Darain on 24/10/2025.
//

import XCTest
@testable import FeedAPIChallenge

final class FeedAPIChallengeTests: XCTestCase {

    func test_init_doesNotRequestDataFromServer() {
        let (_, httpClient) = makeSUT()

        XCTAssertTrue(httpClient.requestedURLs.isEmpty)
    }

    func test_load_requestsDataFromServerURL() {
        let testURL = URL(string: "https://example-feed.com")!
        let (sut, httpClient) = makeSUT(url: testURL)

        sut.load { _ in }

        XCTAssertEqual(httpClient.requestedURLs, [testURL])
    }

    func test_loadTwice_requestsDataFromServerTwice() {
        let testURL = URL(string: "https://example-feed.com")!
        let (sut, httpClient) = makeSUT(url: testURL)

        sut.load { _ in }
        sut.load { _ in }

        XCTAssertEqual(httpClient.requestedURLs, [testURL, testURL])
    }

    func test_load_deliversConnectivityErrorOnClientError() {
        let (sut, httpClient) = makeSUT()

        expect(sut, toCompleteWith: failure(.connectivity)) {
            httpClient.complete(with: NSError(domain: "NetworkTestError", code: 1))
        }
    }

    func test_load_deliversInvalidDataErrorOn200ResponseWithCorruptedJSON() {
        let (sut, httpClient) = makeSUT()

        expect(sut, toCompleteWith: failure(.invalidData)) {
            let invalidData = Data("corrupted json".utf8)
            httpClient.complete(withStatusCode: 200, data: invalidData)
        }
    }

    func test_load_deliversEmptyItemsOn200ResponseWithEmptyList() {
        let (sut, httpClient) = makeSUT()

        expect(sut, toCompleteWith: .success([])) {
            let emptyListData = makeItemsJSON([])
            httpClient.complete(withStatusCode: 200, data: emptyListData)
        }
    }

    func test_load_deliversFeedItemsOn200ResponseWithValidJSON() {
        let (sut, httpClient) = makeSUT()

        let itemA = makeFeedItem(
            id: UUID(),
            imageURL: URL(string: "https://feed-item-a.com/image")!
        )

        let itemB = makeFeedItem(
            id: UUID(),
            description: "Item B description",
            location: "Dubai",
            imageURL: URL(string: "https://feed-item-b.com/image")!
        )

        let expectedItems = [itemA.model, itemB.model]

        expect(sut, toCompleteWith: .success(expectedItems)) {
            let json = makeItemsJSON([itemA.json, itemB.json])
            httpClient.complete(withStatusCode: 200, data: json)
        }
    }

    func test_load_doesNotDeliverResultAfterSUTIsDeallocated() {
        let httpClient = HTTPClientSpy()
        var sut: RemoteFeedLoader? = RemoteFeedLoader(url: URL(string: "https://feed-server.com")!, client: httpClient)

        var capturedResults = [RemoteFeedLoader.Result]()
        sut?.load { capturedResults.append($0) }

        sut = nil
        httpClient.complete(withStatusCode: 200, data: makeItemsJSON([]))

        XCTAssertTrue(capturedResults.isEmpty)
    }

    // MARK: - Helpers

    private func makeSUT(
        url: URL = URL(string: "https://feed-server.com")!,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> (sut: RemoteFeedLoader, client: HTTPClientSpy) {
        let client = HTTPClientSpy()
        let sut = RemoteFeedLoader(url: url, client: client)
        trackForMemoryLeaks(client, file: file, line: line)
        trackForMemoryLeaks(sut, file: file, line: line)
        return (sut, client)
    }

    private func failure(_ error: RemoteFeedLoader.Error) -> RemoteFeedLoader.Result {
        return .failure(error)
    }

    private func makeFeedItem(
        id: UUID,
        description: String? = nil,
        location: String? = nil,
        imageURL: URL
    ) -> (model: FeedImage, json: [String: Any]) {
        let model = FeedImage(id: id, description: description, location: location, url: imageURL)

        let json = [
            "id": id.uuidString,
            "description": description,
            "location": location,
            "image": imageURL.absoluteString
        ].compactMapValues { $0 }

        return (model, json)
    }

    private func makeItemsJSON(_ items: [[String: Any]]) -> Data {
        let json = ["items": items]
        return try! JSONSerialization.data(withJSONObject: json)
    }

    private func expect(
        _ sut: RemoteFeedLoader,
        toCompleteWith expectedResult: RemoteFeedLoader.Result,
        when action: () -> Void,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let exp = expectation(description: "Wait for load completion")

        sut.load { receivedResult in
            switch (receivedResult, expectedResult) {
            case let (.success(receivedItems), .success(expectedItems)):
                XCTAssertEqual(receivedItems, expectedItems, file: file, line: line)

            case let (.failure(receivedError as RemoteFeedLoader.Error), .failure(expectedError)):
                XCTAssertEqual(receivedError, expectedError as! RemoteFeedLoader.Error, file: file, line: line)

            default:
                XCTFail("Expected \(expectedResult), got \(receivedResult) instead", file: file, line: line)
            }
            exp.fulfill()
        }

        action()
        wait(for: [exp], timeout: 1.0)
    }

    private func trackForMemoryLeaks(_ instance: AnyObject,
                                     file: StaticString = #filePath,
                                     line: UInt = #line) {
        addTeardownBlock { [weak instance] in
            XCTAssertNil(instance, "Memory leak detected.", file: file, line: line)
        }
    }

    private final class HTTPClientSpy: HTTPClient {
        private var requests = [(url: URL, completion: (HTTPClient.Result) -> Void)]()

        var requestedURLs: [URL] {
            return requests.map { $0.url }
        }

        func get(from url: URL, completion: @escaping (HTTPClient.Result) -> Void) {
            requests.append((url, completion))
        }

        func complete(with error: Error, at index: Int = 0) {
            requests[index].completion(.failure(error))
        }

        func complete(withStatusCode code: Int, data: Data, at index: Int = 0) {
            let response = HTTPURLResponse(
                url: requestedURLs[index],
                statusCode: code,
                httpVersion: nil,
                headerFields: nil
            )!
            requests[index].completion(.success((data, response)))
        }
    }
}
