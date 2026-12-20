import Foundation

/// Finds the project a folder belongs to.
public enum ProjectFolder {
    /// The top folder of the repository, or the folder itself outside one. Worktrees count as their main repository.
    public static func root(of path: String) -> String {
        var folder = URL(filePath: path).standardizedFileURL
        while folder.path != "/" {
            let git = folder.appending(path: ".git")
            var isFolder: ObjCBool = false
            if FileManager.default.fileExists(atPath: git.path, isDirectory: &isFolder) {
                if isFolder.boolValue { return folder.path }
                return (try? String(contentsOf: git, encoding: .utf8)).flatMap(mainRepository) ?? folder.path
            }
            folder.deleteLastPathComponent()
        }
        return URL(filePath: path).standardizedFileURL.path
    }

    /// Reads the `.git` file of a worktree: `gitdir: /repo/.git/worktrees/name`.
    static func mainRepository(_ gitFile: String) -> String? {
        guard let start = gitFile.range(of: "gitdir: "), let end = gitFile.range(of: "/.git/worktrees/") else { return nil }
        return String(gitFile[start.upperBound..<end.lowerBound])
    }
}
