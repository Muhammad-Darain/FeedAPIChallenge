//
//  HTTPClient.swift
//  FeedAPIChallenge
//
//  Created by Muhammad Darain on 24/10/2025.
//

public protocol HTTPClient {
    typealias Result = Swift.Result<(Data, HTTPURLResponse), Swift.Error>
    func get(from url: URL, completion: @escaping (Result) -> Void)
}

struct FeedResponse: Decodable {
    let items: [RemoteFeedImage]
}

struct RemoteFeedImage: Decodable {
    let id: UUID
    let description: String?
    let location: String?
    let image: URL

    var feedImage: FeedImage {
        return FeedImage(id: id, description: description, location: location, url: image)
    }
}
