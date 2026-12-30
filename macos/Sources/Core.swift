import Foundation
import CryptoKit
import AppKit
import Darwin

struct FileRow: Identifiable, Hashable, Codable, Sendable {
    var id: String { path }
    let path: String
    let bytes: Int64
    let modified: Date
    let reason: String
    let group: String?
    var name: String { URL(fileURLWithPath: path).lastPathComponent }
}
struct FolderSize: Identifiable, Hashable, Sendable {
    var id: String { path }
    let path: String; let label: String; let bytes: Int64; let files: Int
}
struct ScanResult: Sendable {
    var folders: [FolderSize] = []
    var rows: [FileRow] = []
    var skipped = 0
    var capped = false
}
struct Record: Identifiable, Codable, Hashable, Sendable {
    let id: UUID; let date: Date; let source: String; let destination: String; let digest: String
    let bytes: Int64; let type: String
}
enum CoreError: LocalizedError {
    case unsafe(String), changed, exists, mismatch, cancelled
    var errorDescription: String? {
        switch self {
        case .unsafe(let s): return s
        case .changed: return "文件已改变，请重新扫描。"
        case .exists: return "目标已存在，未覆盖。"
        case .mismatch: return "校验失败，原文件未改动。"
        case .cancelled: return "已停止。"
        }
    }
}
final class StopFlag: @unchecked Sendable {
    private let lock = NSLock(); private var stopped = false
    func stop() { lock.lock(); stopped = true; lock.unlock() }
    var value: Bool { lock.lock(); defer { lock.unlock() }; return stopped }
}
struct DiskCore {
    let home: URL
    let customProtected: [URL]
    var fm: FileManager { .default }
    init(home: URL = FileManager.default.homeDirectoryForCurrentUser, customProtected:[URL]=[]) {
        self.home = home.resolvingSymlinksInPath().standardizedFileURL
        self.customProtected=customProtected.map{ $0.resolvingSymlinksInPath().standardizedFileURL }
    }
    let keys: Set<URLResourceKey> = [.isDirectoryKey,.isRegularFileKey,.isSymbolicLinkKey,.isPackageKey,.fileSizeKey,.totalFileAllocatedSizeKey,.contentModificationDateKey,.isUbiquitousItemKey,.ubiquitousItemDownloadingStatusKey]
    var cacheRoots: [URL] { [".cache/uv",".cache/pip",".npm/_cacache","Library/Caches/pip"].map { home.appendingPathComponent($0) } }
    var personalRoots: [(String,URL)] { [
        ("桌面",home.appendingPathComponent("Desktop")), ("下载",home.appendingPathComponent("Downloads")),
        ("文稿",home.appendingPathComponent("Documents")), ("影片",home.appendingPathComponent("Movies")),
        ("Codex 历史成果",home.appendingPathComponent("Documents/ChatGPT"))
    ] }
    var iCloud: URL { home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs") }
    var recordFolder: URL { home.appendingPathComponent("Library/Application Support/CampusClean") }
    func inside(_ u: URL,_ base: URL) -> Bool {
        let p = u.standardizedFileURL.path, b = base.standardizedFileURL.path
        return p == b || p.hasPrefix(b + "/")
    }
    func protected(_ url: URL) -> Bool {
        let u=url.standardizedFileURL
        let s=(inside(u,home) ? String(u.path.dropFirst(home.path.count)) : u.path).lowercased()
        // All live render roots, portfolio deliverables, coding configurations and hidden metadata are protected.
        let tokens=["project","项目","工程","渲染","render","作品集","portfolio","thesis","论文","毕业设计","研究","research","作业","coursework","课程设计","照片图库","photos library","音乐工程","music production","campusclean"]
        let projectExtensions:Set<String>=["blend","blend1","fbx","obj","stl","3dm","skp","sldprt","sldasm","step","stp","iges","igs","dwg","dxf","3mf","aep","prproj","fcpxml","psd","ai","indd","fig","xcf","xcodeproj","xcworkspace","xcassets","unity","uproject","kicad_pcb","kicad_sch","pcb","sch","tex","ipynb","logicx","band","als","rpp"]
        if projectExtensions.contains(u.pathExtension.lowercased()) {return true}
        if tokens.contains(where:{s.contains($0)}) || customProtected.contains(where:{inside(u,$0)}) { return true }
        if u.pathComponents.contains(where: {[".git",".codex",".Trash",".ssh",".gnupg",".aws",".config",".venv","node_modules","DerivedData"].contains($0)}) { return true }
        if inside(u,home.appendingPathComponent("Library")) && !cacheRoots.contains(where:{inside(u,$0)}) {return true}
        if inside(u,home.appendingPathComponent("Applications")) {return true}
        if !inside(u,home) { return true }
        if inside(u,iCloud) || inside(u,home.appendingPathComponent("Library/CloudStorage")) { return true }
        if u.resolvingSymlinksInPath().standardizedFileURL.path != u.path { return true }
        return false
    }
    func cloudPlaceholder(_ v: URLResourceValues) -> Bool {
        v.isUbiquitousItem == true && v.ubiquitousItemDownloadingStatus != .current
    }
    func row(_ u: URL,reason: String,group: String?=nil) -> FileRow? {
        guard !protected(u),let v=try? u.resourceValues(forKeys:keys), v.isRegularFile == true,v.isSymbolicLink != true,
        !cloudPlaceholder(v), let sz=v.fileSize, let m=v.contentModificationDate else{return nil}
        return FileRow(path:u.path,bytes:Int64(sz),modified:m,reason:reason,group:group)
    }
    func cacheAllowed(_ u:URL)->Bool {
        cacheRoots.contains{inside(u,$0)} && !protected(u)
    }
    func plainAllowed(_ u:URL)->Bool {
        !protected(u) && personalRoots.contains{ inside(u,$0.1) }
    }
    func scan(roots: [(String,URL)], minimum: Int64, caches: Bool, stop: StopFlag, progress: @escaping @Sendable (String)->Void) -> ScanResult {
        var result=ScanResult(); var visited=0
        for (label,base) in roots {
            if stop.value {break}
            let u=base.standardizedFileURL
            if protected(u) {result.skipped+=1;continue}
            guard let e=fm.enumerator(at:u,includingPropertiesForKeys:Array(keys),options:[.skipsPackageDescendants],errorHandler:{_,_ in return true}) else{continue}
            var bytes:Int64=0; var count=0
            for case let f as URL in e {
                if stop.value {break}
                visited+=1
                if visited%600 == 0 {progress("正在扫描 \(label) · \(visited) 项")}
                if visited>160000 {result.capped=true;break}
                guard let v=try? f.resourceValues(forKeys:keys) else {result.skipped+=1;continue}
                if v.isDirectory==true {
                    if protected(f) || v.isSymbolicLink==true || cloudPlaceholder(v) {e.skipDescendants();result.skipped+=1}
                    continue
                }
                if v.isSymbolicLink==true || cloudPlaceholder(v) || protected(f) {result.skipped+=1;continue}
                guard v.isRegularFile == true,let sz=v.fileSize,let date=v.contentModificationDate else{continue}
                // Allocated bytes, where available, rather than apparent size for the dashboard.
                let allocated=Int64(v.totalFileAllocatedSize ?? sz)
                bytes+=allocated;count+=1
                let age=Date().timeIntervalSince(date)
                let itemReason:String?
                let ext=f.pathExtension.lowercased()
                if caches && cacheAllowed(f) && age>14*86400 && sz>=1_048_576 {itemReason="可重建开发缓存 · 14 天以上"}
                else if !caches && sz>=minimum {
                    if ext=="dmg" || ext=="pkg" || ext=="zip" {itemReason="大型安装包或压缩包 · 请确认保留需求"}
                    else if age>90*86400 {itemReason="大型旧文件 · 90 天以上 · 仅建议审阅"}
                    else {itemReason="大型文件 · 仅建议审阅"}
                } else {itemReason=nil}
                if let why=itemReason {
                    result.rows.append(FileRow(path:f.path,bytes:Int64(sz),modified:date,reason:why,group:nil))
                }
            }
            result.folders.append(FolderSize(path:u.path,label:label,bytes:bytes,files:count))
            if result.capped {break}
        }
        result.rows=Array(result.rows.sorted{$0.bytes>$1.bytes}.prefix(2500))
        return result
    }
    func sample(_ u:URL, bytes:Int64)throws->String {
        try validateLocal(u)
        let f=try FileHandle(forReadingFrom:u);defer{try? f.close()}
        let length=65536
        var h=SHA256()
        for pos in Set([Int64(0),max(0,bytes/2-32768),max(0,bytes-Int64(length))]).sorted() {
            try f.seek(toOffset:UInt64(pos));h.update(data:try f.read(upToCount:length) ?? Data())
        }
        return h.finalize().map{String(format:"%02x",$0)}.joined()
    }
    func hash(_ u:URL, stop:StopFlag?=nil)throws->String {
        let v=try u.resourceValues(forKeys:keys)
        guard v.isRegularFile==true, v.isSymbolicLink != true,!cloudPlaceholder(v) else{throw CoreError.unsafe("不是本地可读的普通文件。")}
        if u.resolvingSymlinksInPath().standardizedFileURL.path != u.standardizedFileURL.path {throw CoreError.unsafe("不处理软链接。")}
        let f=try FileHandle(forReadingFrom:u);defer{try? f.close()}
        var h=SHA256()
        while true {
            if stop?.value==true {throw CoreError.cancelled}
            guard let d=try f.read(upToCount:1<<20),!d.isEmpty else{break}
            h.update(data:d)
        }
        return h.finalize().map{String(format:"%02x",$0)}.joined()
    }
    func duplicates(_ rows:[FileRow],stop:StopFlag,progress:@escaping @Sendable(String)->Void)->[FileRow] {
        var output:[FileRow]=[];var budget:Int64=0
        // Only unique files by device + inode count as independent copies.
        var seen=Set<String>(); var filtered:[FileRow]=[]
        for r in rows where r.bytes>=64*1024*1024 {
            var st=stat()
            if lstat(r.path,&st)==0, seen.insert("\(st.st_dev):\(st.st_ino)").inserted {filtered.append(r)}
        }
        let grouped=Dictionary(grouping:filtered,by:{ $0.bytes })
        for (_,same) in grouped.sorted(by:{$0.key>$1.key}) where same.count>1 {
            if stop.value {break}
            var sampled:[String:[FileRow]]=[:]
            for r in same {if let s=try? sample(URL(fileURLWithPath:r.path),bytes:r.bytes) {sampled[s,default:[]].append(r)}}
            for (_,candidates) in sampled where candidates.count>1 {
                if stop.value {break}
                var verified:[String:[FileRow]]=[:]
                for r in candidates {
                    if budget+r.bytes>20*1024*1024*1024 {progress("达到 20 GB 校验预算，剩余文件未处理"); return output}
                    budget+=r.bytes
                    progress("正在校验重复文件 · \(r.name)")
                    if let h=try? hash(URL(fileURLWithPath:r.path),stop:stop) {verified[h,default:[]].append(r)}
                }
                for (h,copies) in verified where copies.count>1 {
                    for r in copies {output.append(FileRow(path:r.path,bytes:r.bytes,modified:r.modified,reason:"SHA256 全文件一致 · 必须保留至少一份",group:h))}
                }
            }
        }
        return output.sorted{($0.group ?? "",$0.path)<($1.group ?? "",$1.path)}
    }
    func validateLocal(_ u:URL)throws {
        guard !protected(u),plainAllowed(u) || cacheAllowed(u), let v=try? u.resourceValues(forKeys:keys),
              v.isRegularFile==true, v.isSymbolicLink != true,!cloudPlaceholder(v) else {throw CoreError.unsafe("此位置、项目或文件受到保护，不支持操作。")}
    }
    func revalidate(_ r:FileRow)throws->URL {
        let u=URL(fileURLWithPath:r.path);try validateLocal(u)
        guard let v=try? u.resourceValues(forKeys:keys),Int64(v.fileSize ?? -1)==r.bytes,
        let m=v.contentModificationDate,abs(m.timeIntervalSince(r.modified))<0.01 else{throw CoreError.changed}
        return u
    }
    func busy()->Bool {
        let p=Process(); p.executableURL=URL(fileURLWithPath:"/bin/ps");p.arguments=["-axo","comm="]
        let pipe=Pipe();p.standardOutput=pipe
        do{try p.run()}catch{return true}
        let data=pipe.fileHandleForReading.readDataToEndOfFile();p.waitUntilExit()
        let names=String(data:data,encoding:.utf8)?.lowercased().split(separator:"\n").map{URL(fileURLWithPath:String($0).trimmingCharacters(in:.whitespaces)).lastPathComponent} ?? []
        return names.contains{ $0=="blender" || $0=="ffmpeg" || $0=="pip" || $0=="uv" || $0=="npm" || $0=="swiftc" || $0=="xcodebuild" }
    }
    func archive(_ r:FileRow,to folder:URL)throws->Record {
        let source=try revalidate(r)
        let dstRoot=folder.standardizedFileURL
        guard dstRoot.resolvingSymlinksInPath().path==dstRoot.path, (try? dstRoot.resourceValues(forKeys:[.isDirectoryKey]).isDirectory)==true else{throw CoreError.unsafe("目标必须是真实的本地目录。")}
        let day=ISO8601DateFormatter().string(from:Date()).prefix(10)
        let id=UUID()
        let container=dstRoot.appendingPathComponent("CampusClean-归档-\(day)-\(id.uuidString.prefix(8))",isDirectory:true)
        let dest=container.appendingPathComponent(source.lastPathComponent)
        try fm.createDirectory(at:container,withIntermediateDirectories:false)
        do {
            let before=try hash(source)
            try fm.copyItem(at:source,to:dest)
            guard try hash(dest)==before,try hash(source)==before else {throw CoreError.mismatch}
            let rec=Record(id:id,date:Date(),source:source.path,destination:dest.path,digest:before,bytes:r.bytes,type:"已验证归档副本（原文件保留）")
            // Sidecar enables recovery independently of the application database.
            try JSONEncoder.sorted.encode(rec).write(to:container.appendingPathComponent("归档记录.json"),options:.atomic)
            return rec
        } catch {throw error} // Do not silently delete unverified destination; original remains.
    }
    func restore(_ record: Record)throws->Record {
        let src=URL(fileURLWithPath:record.destination), dest=URL(fileURLWithPath:record.source)
        guard !fm.fileExists(atPath:dest.path) else{throw CoreError.exists}
        guard plainAllowed(dest) || cacheAllowed(dest),!protected(dest),
        fm.fileExists(atPath:dest.deletingLastPathComponent().path) else{throw CoreError.unsafe("原目录不存在或受保护。")}
        guard try hash(src)==record.digest else{throw CoreError.mismatch}
        try fm.copyItem(at:src,to:dest)
        guard try hash(dest)==record.digest else{throw CoreError.mismatch}
        return Record(id:UUID(),date:Date(),source:src.path,destination:dest.path,digest:record.digest,bytes:record.bytes,type:"恢复副本（未覆盖）")
    }
    func loadRecords()->[Record] {
        guard let d=try? Data(contentsOf:recordFolder.appendingPathComponent("records.json")),let a=try? JSONDecoder().decode([Record].self,from:d) else{return []}
        return a
    }
    func saveRecords(_ a:[Record])throws {
        try fm.createDirectory(at:recordFolder,withIntermediateDirectories:true)
        try JSONEncoder.sorted.encode(a).write(to:recordFolder.appendingPathComponent("records.json"),options:.atomic)
    }
    func trash(_ r:FileRow)throws->Record {
        let u=try revalidate(r)
        guard cacheAllowed(u) && Date().timeIntervalSince(r.modified)>14*86400 else {throw CoreError.unsafe("仅允许移除明确可重建且超过 14 天的开发缓存；普通文件与重复文件请在 Finder 手工处理。")}
        guard !busy() else{throw CoreError.unsafe("检测到渲染或开发工具正在运行，暂不清理。")}
        var destination: NSURL?
        try fm.trashItem(at:u,resultingItemURL:&destination)
        return Record(id:UUID(),date:Date(),source:u.path,destination:(destination as URL?)?.path ?? "系统废纸篓",digest:"",bytes:r.bytes,type:"移动到废纸篓（可在 Finder 恢复）")
    }
    func space()->(Int64,Int64) {
        let v=try? home.resourceValues(forKeys:[.volumeTotalCapacityKey,.volumeAvailableCapacityKey])
        return (Int64(v?.volumeTotalCapacity ?? 0),Int64(v?.volumeAvailableCapacity ?? 0))
    }
}
extension JSONEncoder {
    static var sorted: JSONEncoder {let e=JSONEncoder();e.outputFormatting=[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes];return e}
}
