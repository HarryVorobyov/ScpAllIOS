import Foundation

private let MY_FOLDER   = "mSecMaterials/"
private let ROOT_FOLDER = "data/"
private let FOLDER_CSS  = "styles/"
private let FOLDER_JS   = "scripts/"
private let FOLDER_IMG  = "images/files/"
private let FOLDER_HTML = "html/"

private func documentsRoot() -> String {
    let path = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!.path
    return path.hasSuffix("/") ? path : path + "/"
}

func getMyFolder()   -> String { documentsRoot() + MY_FOLDER }
func getRootFolder() -> String { getMyFolder() + ROOT_FOLDER }
func getLangFolder() -> String { getRootFolder() + AppSettings.language + "/" }
func getImgFolder()  -> String { getRootFolder() + FOLDER_IMG }
func getJsFolder()   -> String { getRootFolder() + FOLDER_JS }
func getCssFolder()  -> String { getRootFolder() + FOLDER_CSS }
func getHtmlFolder() -> String { getLangFolder() + FOLDER_HTML }

func getAudioCacheFolder() -> String {
    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!.path
    return caches + "/scp_audio/\(AppSettings.language)/"
}

func initFolders() {
    let fm = FileManager.default
    for path in [getMyFolder(), getRootFolder(), getLangFolder(),
                 getImgFolder(), getJsFolder(), getCssFolder(), getHtmlFolder()] {
        guard !fm.fileExists(atPath: path) else { continue }
        try? fm.createDirectory(atPath: path, withIntermediateDirectories: true)
    }
}
