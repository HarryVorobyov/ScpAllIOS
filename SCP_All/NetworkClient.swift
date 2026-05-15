import Foundation

let BROWSER_USER_AGENT =
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

enum NetworkError: Error {
    case badURL
    case httpError(Int)
}

private func makeRequest(url: String, imageRequest: Bool = false) -> URLRequest? {
    guard let u = URL(string: url) else { return nil }
    var req = URLRequest(url: u, timeoutInterval: 180)
    req.setValue(imageRequest
        ? "image/avif,image/webp,image/apng,image/*,*/*;q=0.8"
        : "application/json, text/html, */*;q=0.1",
        forHTTPHeaderField: "Accept")
    req.setValue("en-US,en;q=0.9,ru-RU;q=0.85,ru;q=0.8", forHTTPHeaderField: "Accept-Language")
    req.setValue("keep-alive",           forHTTPHeaderField: "Connection")
    req.setValue(BROWSER_USER_AGENT,     forHTTPHeaderField: "User-Agent")
    req.setValue("1",                    forHTTPHeaderField: "Upgrade-Insecure-Requests")
    if imageRequest {
        req.setValue("image",   forHTTPHeaderField: "Sec-Fetch-Dest")
        req.setValue("no-cors", forHTTPHeaderField: "Sec-Fetch-Mode")
    }
    return req
}

func fetchText(url: String) async throws -> String {
    guard let req = makeRequest(url: url) else { throw NetworkError.badURL }
    let (data, response) = try await URLSession.shared.data(for: req)
    let code = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard (200...299).contains(code) else { throw NetworkError.httpError(code) }
    return String(data: data, encoding: .utf8)
        ?? String(data: data, encoding: .isoLatin1)
        ?? ""
}

func fetchBinaryData(url: String) async throws -> Data {
    guard let req = makeRequest(url: url, imageRequest: true) else { throw NetworkError.badURL }
    let (data, response) = try await URLSession.shared.data(for: req)
    let code = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard (200...299).contains(code) else { throw NetworkError.httpError(code) }
    return data
}
