import Foundation
import Darwin
@main struct Tests {
    static func main() throws {
        let fm=FileManager.default
        let root=fm.temporaryDirectory.appendingPathComponent("diskcore-test-\(UUID().uuidString)").resolvingSymlinksInPath().standardizedFileURL
        defer {try? fm.removeItem(at:root)}
        let doc=root.appendingPathComponent("Documents")
        let protected=doc.appendingPathComponent("Portfolio/output/Render")
        let archive=root.appendingPathComponent("archive")
        for u in [doc,protected,archive,root.appendingPathComponent(".cache/uv")] {try fm.createDirectory(at:u,withIntermediateDirectories:true)}
        let c=DiskCore(home:root)
        let a=doc.appendingPathComponent("a.dat"),b=doc.appendingPathComponent("b.dat"),d=doc.appendingPathComponent("d.dat")
        let sentinel=protected.appendingPathComponent("frame.png")
        try Data(repeating:9,count:2048).write(to:sentinel)
        for u in [a,b,d] {
            fm.createFile(atPath:u.path,contents:nil)
            let f=try FileHandle(forWritingTo:u);try f.truncate(atOffset:64*1024*1024);try f.close()
        }
        let changed=try FileHandle(forWritingTo:d);try changed.seek(toOffset:5000000);try changed.write(contentsOf:Data([1]));try changed.close()
        let link=doc.appendingPathComponent("link.dat");try fm.createSymbolicLink(at:link,withDestinationURL:a)
        let hard=doc.appendingPathComponent("hard.dat");try fm.linkItem(at:a,to:hard)
        let flag=StopFlag()
        let scan=c.scan(roots:[("fixture",doc)],minimum:1,caches:false,stop:flag,progress:{_ in})
        precondition(c.protected(sentinel),"protected project")
        precondition(c.protected(doc.appendingPathComponent("model.blend")),"protected project format")
        precondition(DiskCore(home:root,customProtected:[doc.appendingPathComponent("custom")]).protected(doc.appendingPathComponent("custom/a.txt")),"custom folder protection")
        precondition(!scan.rows.contains{ $0.path==sentinel.path || $0.path==link.path },"skip protected and symlink")
        let matches=c.duplicates(scan.rows,stop:flag,progress:{_ in})
        precondition(matches.count==2 && Set(matches.compactMap{$0.group}).count==1 && !matches.contains{$0.path==d.path},"duplicate exact SHA + hard link exclusion")
        precondition(matches.allSatisfy{$0.bytes==64*1024*1024})
        print("PASS protection, symbolic/hard links, exact duplicate SHA256 (changed same-size file excluded)")
        let src=doc.appendingPathComponent("ordinary.txt");try Data("fixture content".utf8).write(to:src)
        guard let row=c.row(src,reason:"test") else{fatalError()}
        let rec=try c.archive(row,to:archive)
        precondition(fm.fileExists(atPath:src.path),"original preserved")
        let archiveHash=try c.hash(URL(fileURLWithPath:rec.destination))
        precondition(archiveHash==rec.digest)
        precondition(fm.fileExists(atPath:URL(fileURLWithPath:rec.destination).deletingLastPathComponent().appendingPathComponent("归档记录.json").path))
        do { _ = try c.restore(rec);fatalError("must not overwrite") } catch CoreError.exists {}
        try fm.removeItem(at:src)
        _=try c.restore(rec)
        let restoredHash=try c.hash(src);precondition(restoredHash==rec.digest)
        try c.saveRecords([rec]);precondition(c.loadRecords()==[rec])
        print("PASS archive copy and sidecar; SHA-verified restore; no overwrite; records round trip")
        let cache=root.appendingPathComponent(".cache/uv/old.bin");try Data(repeating:10,count:1024*1024).write(to:cache)
        try fm.setAttributes([.modificationDate:Date().addingTimeInterval(-20*86400)],ofItemAtPath:cache.path)
        let old=c.scan(roots:[("cache",cache.deletingLastPathComponent())],minimum:1,caches:true,stop:flag,progress:{_ in})
        precondition(old.rows.count==1 && c.cacheAllowed(cache))
        guard let srcRow=c.row(src,reason:"ordinary") else{fatalError()}
        do{_=try c.trash(srcRow);fatalError("ordinary files must not trash")}catch CoreError.unsafe {}
        try Data("modified".utf8).write(to:src)
        do{_=try c.revalidate(srcRow);fatalError("changed file must reject")}catch CoreError.changed{}
        print("PASS old-cache candidate; ordinary-file trash refusal; changed-file refusal")
        print("ALL TESTS PASSED")
    }
}
