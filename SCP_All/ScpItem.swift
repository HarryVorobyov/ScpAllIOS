import Foundation

final class ScpItem: Codable {
    var id: Int?
    var name: String?
    var abbr: String?
    var url: String?
    var cat: String?
    var file: String?
    var images: [String]
    var objectClass: String
    var objectRating: Int

    // @Ignore в Android — только для UI, хранятся в ScpUserState
    var fav: Int = 0
    var save: Int = 0
    var eye: Int = 0
    var bookmark: Int = 0

    enum CodingKeys: String, CodingKey {
        case id, name, abbr, url, cat, file, images
        case objectClass = "object_class"
        case objectRating = "object_rating"
    }

    init() {
        images = []
        objectClass = ""
        objectRating = 0
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id           = try? c.decodeIfPresent(Int.self,    forKey: .id)
        name         = try? c.decodeIfPresent(String.self, forKey: .name)
        abbr         = try? c.decodeIfPresent(String.self, forKey: .abbr)
        url          = try? c.decodeIfPresent(String.self, forKey: .url)
        cat          = try? c.decodeIfPresent(String.self, forKey: .cat)
        objectClass  = (try? c.decodeIfPresent(String.self, forKey: .objectClass)) ?? ""
        objectRating = (try? c.decodeIfPresent(Int.self,   forKey: .objectRating)) ?? 0
        images       = (try? c.decodeIfPresent([String].self, forKey: .images)) ?? []

        // file = только имя файла (lastPathComponent, нормализация "en" → "En")
        let rawFile = (try? c.decodeIfPresent(String.self, forKey: .file)) ?? ""
        file = ScpItem.normalizeFileName(rawFile)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(id,           forKey: .id)
        try c.encodeIfPresent(name,         forKey: .name)
        try c.encodeIfPresent(abbr,         forKey: .abbr)
        try c.encodeIfPresent(url,          forKey: .url)
        try c.encodeIfPresent(cat,          forKey: .cat)
        try c.encodeIfPresent(file,         forKey: .file)
        try c.encode(images,                forKey: .images)
        try c.encode(objectClass,           forKey: .objectClass)
        try c.encode(objectRating,          forKey: .objectRating)
    }

    static func normalizeFileName(_ raw: String) -> String {
        var f = (raw as NSString).lastPathComponent
        if f.lowercased().hasPrefix("en/") {
            f = "En/" + f.dropFirst(3)
        }
        return f
    }
}
