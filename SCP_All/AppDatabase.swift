import Foundation
import SQLite3

// SQLITE_TRANSIENT заставляет SQLite скопировать строку сразу
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AppDatabase {
    static let shared = AppDatabase()

    private var db: OpaquePointer?

    private init() {
        openDatabase()
        createTables()
    }

    // MARK: - Setup

    private func dbPath() -> String {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("scp_database.sqlite").path
    }

    private func openDatabase() {
        if sqlite3_open(dbPath(), &db) != SQLITE_OK {
            print("AppDatabase: open failed at \(dbPath())")
        }
    }

    private func createTables() {
        exec("""
        CREATE TABLE IF NOT EXISTS ScpItem (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            name         TEXT,
            abbr         TEXT,
            url          TEXT,
            cat          TEXT,
            images       TEXT,
            file         TEXT,
            object_class TEXT NOT NULL DEFAULT '',
            object_rating INTEGER NOT NULL DEFAULT 0
        );
        """)
        exec("""
        CREATE TABLE IF NOT EXISTS ScpUserState (
            scpId    INTEGER NOT NULL PRIMARY KEY,
            fav      INTEGER NOT NULL DEFAULT 0,
            save     INTEGER NOT NULL DEFAULT 0,
            eye      INTEGER NOT NULL DEFAULT 0,
            bookmark INTEGER NOT NULL DEFAULT 0
        );
        """)
    }

    // MARK: - ScpItem

    func clearScpList() {
        exec("DELETE FROM ScpItem;")
    }

    func insertScpItems(_ items: [ScpItem]) {
        exec("BEGIN TRANSACTION;")
        let sql = """
        INSERT INTO ScpItem (name, abbr, url, cat, images, file, object_class, object_rating)
        VALUES (?,?,?,?,?,?,?,?);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            exec("ROLLBACK;"); return
        }
        defer { sqlite3_finalize(stmt) }

        for item in items {
            let imagesJson = (try? JSONEncoder().encode(item.images))
                .flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
            sqlite3_bind_text(stmt, 1, item.name        ?? "", -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, item.abbr        ?? "", -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, item.url         ?? "", -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 4, item.cat         ?? "", -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 5, imagesJson,             -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 6, item.file        ?? "", -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 7, item.objectClass,       -1, SQLITE_TRANSIENT)
            sqlite3_bind_int (stmt, 8, Int32(item.objectRating))
            sqlite3_step(stmt)
            sqlite3_reset(stmt)
        }
        exec("COMMIT;")
    }

    func countItems() -> Int {
        scalar("SELECT COUNT(*) FROM ScpItem;")
    }

    func loadCategories() -> [String] {
        query("SELECT cat FROM ScpItem GROUP BY cat;") { stmt in
            colText(stmt, 0)
        }.compactMap { $0 }
    }

    func loadAllByCat(_ cat: String) -> [ScpItem] {
        let sql = "SELECT * FROM ScpItem WHERE cat = ? ORDER BY id ASC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, cat, -1, SQLITE_TRANSIENT)
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    func loadCatPaged(_ cat: String, offset: Int, limit: Int = 100) -> [ScpItem] {
        let sql = "SELECT * FROM ScpItem WHERE cat = ? LIMIT ?, ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, cat, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int (stmt, 2, Int32(offset))
        sqlite3_bind_int (stmt, 3, Int32(limit))
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    func searchPaged(query searchQuery: String, offset: Int, limit: Int = 100) -> [ScpItem] {
        let like = "%\(searchQuery)%"
        let sql = "SELECT * FROM ScpItem WHERE (abbr LIKE ? OR name LIKE ?) LIMIT ?, ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, like, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, like, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int (stmt, 3, Int32(offset))
        sqlite3_bind_int (stmt, 4, Int32(limit))
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    func getAllScp() -> [ScpItem] {
        let sql = "SELECT * FROM ScpItem;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    func scpById(_ scpId: Int) -> ScpItem? {
        let sql = "SELECT * FROM ScpItem WHERE id = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(scpId))
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let item = rowToItem(stmt)
        enrichItem(item)
        return item
    }

    func scpByUrl(_ url: String) -> ScpItem? {
        let sql = "SELECT * FROM ScpItem WHERE url = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, url, -1, SQLITE_TRANSIENT)
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let item = rowToItem(stmt)
        enrichItem(item)
        return item
    }

    func prevScp(beforeId: Int) -> ScpItem? {
        let sql = "SELECT * FROM ScpItem WHERE id < ? ORDER BY id DESC LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(beforeId))
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let item = rowToItem(stmt)
        enrichItem(item)
        return item
    }

    func nextScp(afterId: Int) -> ScpItem? {
        let sql = "SELECT * FROM ScpItem WHERE id > ? ORDER BY id LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(afterId))
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let item = rowToItem(stmt)
        enrichItem(item)
        return item
    }

    func scpRandom(savedOnly: Bool = false) -> ScpItem? {
        let sql = savedOnly
            ? "SELECT ScpItem.* FROM ScpItem INNER JOIN ScpUserState u ON ScpItem.id = u.scpId WHERE u.save = 1 ORDER BY RANDOM() LIMIT 1;"
            : "SELECT * FROM ScpItem ORDER BY RANDOM() LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let item = rowToItem(stmt)
        enrichItem(item)
        return item
    }

    func randomGallerySeed(limit: Int) -> [ScpItem] {
        let sql = "SELECT * FROM ScpItem WHERE images IS NOT NULL AND images != '[]' AND trim(images) != '' ORDER BY RANDOM() LIMIT ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(limit))
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    func galleryPaged(offset: Int, limit: Int = 100) -> [ScpItem] {
        let sql = "SELECT * FROM ScpItem WHERE images IS NOT NULL AND images != '[]' AND trim(images) != '' LIMIT ?, ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(offset))
        sqlite3_bind_int(stmt, 2, Int32(limit))
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    // MARK: - ScpUserState

    func ensureUserState(_ scpId: Int) {
        exec("INSERT OR IGNORE INTO ScpUserState (scpId, fav, save, eye, bookmark) VALUES (\(scpId), 0, 0, 0, 0);")
    }

    func updateFav(_ scpId: Int, _ val: Int) {
        ensureUserState(scpId)
        exec("UPDATE ScpUserState SET fav = \(val) WHERE scpId = \(scpId);")
    }

    func updateSave(_ scpId: Int, _ val: Int) {
        ensureUserState(scpId)
        exec("UPDATE ScpUserState SET save = \(val) WHERE scpId = \(scpId);")
    }

    func updateBookmark(_ scpId: Int, _ val: Int) {
        ensureUserState(scpId)
        exec("UPDATE ScpUserState SET bookmark = \(val) WHERE scpId = \(scpId);")
    }

    func updateEye(_ scpId: Int, _ val: Int) {
        ensureUserState(scpId)
        exec("UPDATE ScpUserState SET eye = \(val) WHERE scpId = \(scpId);")
    }

    func countFav()       -> Int { scalar("SELECT COUNT(*) FROM ScpUserState WHERE fav = 1;") }
    func countSaved()     -> Int { scalar("SELECT COUNT(*) FROM ScpUserState WHERE save = 1;") }
    func countBookmarks() -> Int { scalar("SELECT COUNT(*) FROM ScpUserState WHERE bookmark = 1;") }
    func countRead()      -> Int { scalar("SELECT COUNT(*) FROM ScpUserState WHERE eye = 1;") }

    // MARK: - Paged user lists (Fav / Save / Bookmark)

    func loadFavPaged(offset: Int, limit: Int = 100) -> [ScpItem] {
        userListPaged(flag: "fav", offset: offset, limit: limit)
    }
    func loadSavePaged(offset: Int, limit: Int = 100) -> [ScpItem] {
        userListPaged(flag: "save", offset: offset, limit: limit)
    }
    func loadBookmarkPaged(offset: Int, limit: Int = 100) -> [ScpItem] {
        userListPaged(flag: "bookmark", offset: offset, limit: limit)
    }

    private func userListPaged(flag: String, offset: Int, limit: Int) -> [ScpItem] {
        let sql = """
        SELECT ScpItem.* FROM ScpItem
        INNER JOIN ScpUserState u ON ScpItem.id = u.scpId
        WHERE u.\(flag) = 1
        ORDER BY ScpItem.id
        LIMIT ?, ?;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(offset))
        sqlite3_bind_int(stmt, 2, Int32(limit))
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    func searchFavPaged(_ q: String, offset: Int, limit: Int = 100) -> [ScpItem] {
        userListSearchPaged(flag: "fav", q: q, offset: offset, limit: limit)
    }
    func searchSavePaged(_ q: String, offset: Int, limit: Int = 100) -> [ScpItem] {
        userListSearchPaged(flag: "save", q: q, offset: offset, limit: limit)
    }
    func searchBookmarkPaged(_ q: String, offset: Int, limit: Int = 100) -> [ScpItem] {
        userListSearchPaged(flag: "bookmark", q: q, offset: offset, limit: limit)
    }

    private func userListSearchPaged(flag: String, q: String, offset: Int, limit: Int) -> [ScpItem] {
        let like = "%\(q)%"
        let sql = """
        SELECT ScpItem.* FROM ScpItem
        INNER JOIN ScpUserState u ON ScpItem.id = u.scpId
        WHERE u.\(flag) = 1 AND (ScpItem.abbr LIKE ? OR ScpItem.name LIKE ?)
        ORDER BY ScpItem.id
        LIMIT ?, ?;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, like, -1, SQLITE_TRANSIENT)
        sqlite3_bind_text(stmt, 2, like, -1, SQLITE_TRANSIENT)
        sqlite3_bind_int (stmt, 3, Int32(offset))
        sqlite3_bind_int (stmt, 4, Int32(limit))
        var result: [ScpItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(rowToItem(stmt)) }
        enrichItems(result)
        return result
    }

    // MARK: - Enrich

    private func enrichItem(_ item: ScpItem) {
        guard let id = item.id else { return }
        let sql = "SELECT fav, save, eye, bookmark FROM ScpUserState WHERE scpId = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(id))
        if sqlite3_step(stmt) == SQLITE_ROW {
            item.fav      = Int(sqlite3_column_int(stmt, 0))
            item.save     = Int(sqlite3_column_int(stmt, 1))
            item.eye      = Int(sqlite3_column_int(stmt, 2))
            item.bookmark = Int(sqlite3_column_int(stmt, 3))
        }
    }

    private func enrichItems(_ items: [ScpItem]) {
        guard !items.isEmpty else { return }
        let ids = items.compactMap { $0.id }
        let idList = ids.map { String($0) }.joined(separator: ",")
        let sql = "SELECT scpId, fav, save, eye, bookmark FROM ScpUserState WHERE scpId IN (\(idList));"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        var stateMap: [Int: (Int, Int, Int, Int)] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            let sid = Int(sqlite3_column_int(stmt, 0))
            stateMap[sid] = (
                Int(sqlite3_column_int(stmt, 1)),
                Int(sqlite3_column_int(stmt, 2)),
                Int(sqlite3_column_int(stmt, 3)),
                Int(sqlite3_column_int(stmt, 4))
            )
        }
        for item in items {
            guard let id = item.id, let s = stateMap[id] else { continue }
            item.fav = s.0; item.save = s.1; item.eye = s.2; item.bookmark = s.3
        }
    }

    // MARK: - Row mapping

    private func rowToItem(_ stmt: OpaquePointer?) -> ScpItem {
        let item       = ScpItem()
        item.id        = Int(sqlite3_column_int(stmt, 0))
        item.name      = colText(stmt, 1)
        item.abbr      = colText(stmt, 2)
        item.url       = colText(stmt, 3)
        item.cat       = colText(stmt, 4)
        let imgJson    = colText(stmt, 5) ?? "[]"
        item.images    = (try? JSONDecoder().decode([String].self, from: Data(imgJson.utf8))) ?? []
        item.file      = colText(stmt, 6)
        item.objectClass  = colText(stmt, 7) ?? ""
        item.objectRating = Int(sqlite3_column_int(stmt, 8))
        return item
    }

    // MARK: - Helpers

    private func exec(_ sql: String) {
        var err: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
            let msg = err.map { String(cString: $0) } ?? "unknown"
            print("AppDatabase error: \(msg)")
            sqlite3_free(err)
        }
    }

    private func scalar(_ sql: String) -> Int {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int(stmt, 0)) : 0
    }

    private func query<T>(_ sql: String, map: (OpaquePointer?) -> T) -> [T] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        var result: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW { result.append(map(stmt)) }
        return result
    }

    private func colText(_ stmt: OpaquePointer?, _ idx: Int32) -> String? {
        guard let c = sqlite3_column_text(stmt, idx) else { return nil }
        return String(cString: c)
    }
}
