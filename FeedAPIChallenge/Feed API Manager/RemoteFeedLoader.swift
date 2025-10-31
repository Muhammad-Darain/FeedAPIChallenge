//
//  RemoteFeedLoader.swift
//  FeedAPIChallenge
//
//  Created by Muhammad Darain on 24/10/2025.
//

import Foundation

public final class RemoteFeedLoader: FeedLoader {
    private let url: URL
    private let client: HTTPClient

    public enum Error: Swift.Error {
        case connectivity
        case invalidData
    }

    public init(url: URL, client: HTTPClient) {
        self.url = url
        self.client = client
    }

    public func load(completion: @escaping (FeedLoader.Result) -> Void) {
        client.get(from: url) { [weak self] result in
            guard self != nil else { return }

            switch result {
            case let .success((data, response)):
                completion(RemoteFeedLoader.map(data, from: response))
            case .failure:
                completion(.failure(Error.connectivity))
            }
        }
    }

    private static func map(_ data: Data, from response: HTTPURLResponse) -> FeedLoader.Result {
        guard response.statusCode == 200,
              let root = try? JSONDecoder().decode(FeedResponse.self, from: data) else {
            return .failure(Error.invalidData)
        }
        return .success(root.items.map { $0.feedImage })
    }
}
