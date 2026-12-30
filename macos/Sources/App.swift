import SwiftUI
import AppKit
import Foundation

enum SectionPage:String, CaseIterable, Identifiable {
    case overview="概览", clean="清理", duplicate="重复", archive="归档", history="记录"
    var id:String{rawValue}
    var symbol:String{
        switch self {
        case .overview:return "internaldrive"
        case .clean:return "sparkles"
        case .duplicate:return "square.on.square"
        case .archive:return "archivebox"
        case .history:return "clock.arrow.circlepath"
        }
    }
}
func human(_ n:Int64)->String {ByteCountFormatter.string(fromByteCount:n,countStyle:.file)}
@MainActor final class Model:ObservableObject {
    var core=DiskCore(customProtected:(UserDefaults.standard.stringArray(forKey:"ProtectedFolders") ?? []).map{URL(fileURLWithPath:$0)})
    @Published var protectedFolders:[String]=UserDefaults.standard.stringArray(forKey:"ProtectedFolders") ?? []
    @Published var page:SectionPage? = .overview
    @Published var total:Int64=0
    @Published var free:Int64=0
    @Published var activeRender=false
    @Published var scanning=false
    @Published var cancellable=false
    @Published var progress="待扫描 · 不自动修改文件"
    @Published var folderSizes:[FolderSize]=[]
    @Published var candidates:[FileRow]=[]
    @Published var dupes:[FileRow]=[]
    @Published var archived:[FileRow]=[]
    @Published var records:[Record]=[]
    @Published var chosen=Set<String>()
    @Published var duplicateChosen=Set<String>()
    @Published var extraRoots:[URL]=[]
    @Published var minimum=100
    @Published var errorText=""
    @Published var showError=false
    @Published var confirmTrash=false
    @Published var confirmArchive=false
    @Published var pendingFolder:URL?
    @Published var pendingArchive:[FileRow]=[]
    @Published var filter=""
    @Published var showCacheOnly=false
    private var stop=StopFlag()
    init(){refresh();records=core.loadRecords()}
    func refresh(){let (a,b)=core.space();total=a;free=b;activeRender=core.busy()}
    func error(_ text:String){errorText=text;showError=true}
    func stopScan(){stop.stop();progress="正在停止…"}
    func chooseRoot() {
        let p=NSOpenPanel();p.canChooseFiles=false;p.canChooseDirectories=true;p.allowsMultipleSelection=false
        p.message="选择需要只读分析的文件夹（不扫描受保护工程、云端占位或软链接）。"
        if p.runModal() == .OK,let u=p.url {
            guard !core.protected(u) else {error("该目录受保护或不在用户目录内。");return}
            if !extraRoots.contains(u) {extraRoots.append(u)}
        }
    }
    func addProtectedFolder() {
        let p=NSOpenPanel();p.canChooseFiles=false;p.canChooseDirectories=true;p.allowsMultipleSelection=false
        p.message="选取需要保护的课程、创作或科研项目文件夹。"
        if p.runModal() == .OK, let u=p.url {
            let path=u.resolvingSymlinksInPath().standardizedFileURL.path
            if !protectedFolders.contains(path) {
                protectedFolders.append(path)
                UserDefaults.standard.set(protectedFolders,forKey:"ProtectedFolders")
                core=DiskCore(customProtected:protectedFolders.map{URL(fileURLWithPath:$0)})
                candidates=[];dupes=[];archived=[];chosen=[];folderSizes=[]
            }
        }
    }
    func removeProtectedFolder(_ path:String) {
        protectedFolders.removeAll{$0==path}
        UserDefaults.standard.set(protectedFolders,forKey:"ProtectedFolders")
        core=DiskCore(customProtected:protectedFolders.map{URL(fileURLWithPath:$0)})
        candidates=[];dupes=[];archived=[];chosen=[];folderSizes=[]
    }
    func scan(_ mode:SectionPage) {
        guard !scanning else{return}
        refresh()
        if mode == .duplicate && activeRender {error("检测到 Blender / FFmpeg 等进程正在运行。为保护当前渲染，请待任务结束后进行完整哈希查重。");return}
        scanning=true;cancellable=true;filter="";progress="开始只读扫描…";let flag=StopFlag();stop=flag
        let c=core
        let min=Int64(minimum)*1024*1024
        let extras=extraRoots.map{($0.lastPathComponent,$0)}
        Task.detached(priority:.utility){ [weak self] in
            let callback: @Sendable(String)->Void = { text in Task{@MainActor [weak self] in self?.progress=text} }
            let userRoots=Array(c.personalRoots.prefix(4))+extras
            if mode == .duplicate {
                let v=c.scan(roots:userRoots,minimum:64*1024*1024,caches:false,stop:flag,progress:callback)
                let d=c.duplicates(v.rows,stop:flag,progress:callback)
                await MainActor.run{[weak self] in
                    self?.dupes=d;self?.duplicateChosen=[];self?.scanning=false;self?.cancellable=false
                    self?.progress=flag.value ? "已停止 · 当前结果" : "已找到 \(Set(d.compactMap{$0.group}).count) 组完全一致文件。仅检测，不自动删除。";self?.refresh()
                }
            } else {
                let personal=c.scan(roots:userRoots,minimum:min,caches:false,stop:flag,progress:callback)
                let cache=c.scan(roots:c.cacheRoots.filter{FileManager.default.fileExists(atPath:$0.path)}.map{("开发缓存 · "+$0.lastPathComponent,$0)},minimum:min,caches:true,stop:flag,progress:callback)
                let codex=c.scan(roots:[c.personalRoots[4]],minimum:min,caches:false,stop:flag,progress:callback)
                var rows=Dictionary(personal.rows.map{($0.path,$0)},uniquingKeysWith:{a,_ in a})
                for r in cache.rows {rows[r.path]=r}
                await MainActor.run{[weak self] in
                    self?.folderSizes=personal.folders+cache.folders+codex.folders
                    self?.candidates=rows.values.sorted{$0.bytes>$1.bytes}
                    self?.chosen=[];self?.scanning=false;self?.cancellable=false
                    self?.progress=flag.value ? "已停止 · 当前结果" : "完成 · \(rows.count) 项待审阅 · 跳过 \(personal.skipped+cache.skipped) 个保护或不可读项"
                    self?.refresh()
                }
            }
        }
    }
    var selectedCacheRows:[FileRow] {candidates.filter{chosen.contains($0.path) && core.cacheAllowed(URL(fileURLWithPath:$0.path))}}
    var shownCandidates:[FileRow] {
        candidates.filter{(!showCacheOnly || core.cacheAllowed(URL(fileURLWithPath:$0.path))) && (filter.isEmpty || $0.path.localizedCaseInsensitiveContains(filter))}
    }
    func askTrash(){
        refresh()
        if activeRender {error("检测到渲染或开发工具运行中，暂不执行清理。");return}
        guard !selectedCacheRows.isEmpty else{error("选中明确可重建的旧缓存文件后再清理。普通大文件需要自行确认。");return}
        confirmTrash=true
    }
    func executeTrash(){
        guard !scanning else{return}
        refresh();if activeRender {error("渲染中，暂不清理。");return}
        let list=selectedCacheRows, c=core
        scanning=true;progress="正在移动至废纸篓…"
        Task.detached(priority:.utility){[weak self] in
            var ok:[Record]=[];var fail:[String]=[]
            for r in list {do{ok.append(try c.trash(r))}catch{fail.append(r.name+"： "+error.localizedDescription)}}
            await MainActor.run{[weak self] in
                guard let self=self else{return}
                self.records.insert(contentsOf:ok,at:0)
                self.persist()
                let paths=Set(ok.map{$0.source})
                self.candidates.removeAll{paths.contains($0.path)};self.chosen=[]
                self.scanning=false;self.refresh()
                self.progress="已移动 \(ok.count) 个文件到废纸篓（\(human(ok.reduce(0){$0+$1.bytes}))）；未永久删除。"
                if !fail.isEmpty {self.error(fail.prefix(6).joined(separator:"\n"))}
            }
        }
    }
    func chooseArchiveSources(){
        let p=NSOpenPanel();p.canChooseFiles=true;p.canChooseDirectories=false;p.allowsMultipleSelection=true
        p.message="选择普通本地文件；工程、云端文件、软链接及系统数据不支持归档。"
        if p.runModal() == .OK {
            var added=0
            for u in p.urls {
                if let r=core.row(u,reason:"手动选中 · 已验证副本归档"),core.plainAllowed(u),!archived.contains(where:{$0.path==r.path}) {archived.append(r);added+=1}
            }
            if added==0 {error("未添加可归档的普通文件。")}
        }
    }
    func pickArchive(_ list:[FileRow]){
        refresh();if activeRender {error("检测到渲染或开发工具运行中，为避免磁盘读写竞争，待任务结束后归档。");return}
        let rows=list.filter{core.plainAllowed(URL(fileURLWithPath:$0.path))}
        guard !rows.isEmpty else {error("请选择普通本地文件。");return}
        let p=NSOpenPanel();p.canChooseFiles=false;p.canChooseDirectories=true;p.allowsMultipleSelection=false;p.canCreateDirectories=true
        if FileManager.default.fileExists(atPath:core.iCloud.path){p.directoryURL=core.iCloud}
        p.message="选择归档文件夹（可选 iCloud Drive）；只复制并逐文件 SHA256 校验，原文件保留。"
        if p.runModal() == .OK,let u=p.url {pendingFolder=u;pendingArchive=rows;confirmArchive=true}
    }
    func executeArchive(){
        guard let folder=pendingFolder,!scanning else{return}
        refresh();if activeRender {error("渲染中，暂不归档。");return}
        let list=pendingArchive,c=core;scanning=true;progress="正在创建并校验归档副本…"
        Task.detached(priority:.utility){[weak self] in
            var ok:[Record]=[],fail:[String]=[]
            for r in list {do{ok.append(try c.archive(r,to:folder))}catch{fail.append(r.name+"： "+error.localizedDescription)}}
            await MainActor.run{[weak self] in
                guard let self=self else{return}
                self.records.insert(contentsOf:ok,at:0);self.persist();self.scanning=false;self.refresh()
                self.progress="已验证 \(ok.count) 个归档副本，原文件保留；iCloud 是否上传完成请在 Finder 确认。"
                if !fail.isEmpty{self.error(fail.prefix(6).joined(separator:"\n"))}
                self.page = .history
            }
        }
    }
    func restore(_ r:Record){
        refresh();if activeRender {error("渲染中，暂不执行恢复。");return}
        guard r.type.hasPrefix("已验证归档副本") else{error("废纸篓中的文件请从 Finder 恢复。");return}
        let a=NSAlert();a.messageText="恢复文件副本？";a.informativeText="只在原位置不存在时恢复，绝不会覆盖现有文件。"
        a.addButton(withTitle:"恢复");a.addButton(withTitle:"取消")
        guard a.runModal() == .alertFirstButtonReturn else{return}
        let c=core;scanning=true;progress="正在恢复并校验…"
        Task.detached(priority:.utility){[weak self] in
            do{let ok=try c.restore(r);await MainActor.run{[weak self] in self?.records.insert(ok,at:0);self?.persist();self?.scanning=false;self?.progress="恢复成功（未覆盖）"}}
            catch{await MainActor.run{[weak self] in self?.scanning=false;self?.error(error.localizedDescription)}}
        }
    }
    func persist(){do{try core.saveRecords(records)}catch{errorText="操作完成，但本地记录保存失败："+error.localizedDescription;showError=true}}
    func reveal(_ path:String){NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath:path)])}
}

struct Panel<Content:View>: View {
    var title:String
    var icon:String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment:.leading,spacing:14){
            Label(title,systemImage:icon).font(.headline).foregroundStyle(.primary)
            content
        }
        .padding(18)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background(.regularMaterial,in:RoundedRectangle(cornerRadius:18))
        .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(.primary.opacity(0.07)))
    }
}
struct ContentView:View {
    @StateObject var m=Model()
    var view: SectionPage{m.page ?? .overview}
    var body:some View {
        NavigationSplitView {
            VStack(alignment:.leading,spacing:16){
                HStack(spacing:12) {
                    Image(systemName:"internaldrive.fill").font(.system(size:27,weight:.medium)).foregroundStyle(.blue)
                    VStack(alignment:.leading,spacing:3){Text("Campus Clean").font(.headline);Text("校园电脑整理 · Mac").font(.caption).foregroundStyle(.secondary)}
                }.padding(.horizontal,12).padding(.top,14)
                List(SectionPage.allCases,selection:$m.page){p in
                    Label(p.rawValue,systemImage:p.symbol).font(.system(size:15,weight:.medium)).tag(p)
                }.listStyle(.sidebar)
                Spacer()
                VStack(alignment:.leading,spacing:6){
                    Label("隐私保护 · 离线运行",systemImage:"lock.shield.fill").font(.caption).foregroundStyle(.green)
                    Text("没有联网、没有 API 消耗。").font(.caption2).foregroundStyle(.secondary)
                    Text("只在明确确认后操作。").font(.caption2).foregroundStyle(.secondary)
                }.padding(.horizontal,12).padding(.bottom,14)
            }.navigationSplitViewColumnWidth(min:190,ideal:215)
        } detail: {
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    VStack(alignment:.leading,spacing:4){
                        Text(view.rawValue).font(.system(size:27,weight:.bold))
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {m.refresh()} label:{Label("刷新",systemImage:"arrow.clockwise")}
                }.padding(22)
                Divider()
                if m.activeRender {
                    HStack(spacing:8){Image(systemName:"shield.lefthalf.filled").foregroundStyle(.orange);Text("检测到渲染 / 开发任务：只读分析可用，哈希查重与文件操作暂停。").foregroundStyle(.secondary).font(.caption)}
                        .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,20).padding(.vertical,9).background(.orange.opacity(0.09))
                }
                Group {
                    switch view{
                    case .overview:overview
                    case .clean:clean
                    case .duplicate:duplicate
                    case .archive:archive
                    case .history:history
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                Divider()
                HStack {
                    if m.scanning {ProgressView().controlSize(.small)}
                    Text(m.progress).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    Spacer()
                    if m.scanning && m.cancellable {Button("停止扫描"){m.stopScan()}}
                }.padding(14)
            }
        }
        .frame(minWidth:850,minHeight:610)
        .alert("请注意",isPresented:$m.showError){Button("知道了",role:.cancel){}} message:{Text(m.errorText)}
        .alert("将旧缓存移到废纸篓？",isPresented:$m.confirmTrash){
            Button("取消",role:.cancel){}
            Button("移到废纸篓",role:.destructive){m.executeTrash()}
        } message:{Text("共 \(m.selectedCacheRows.count) 个明确可重建的缓存文件，\(human(m.selectedCacheRows.reduce(0){$0+$1.bytes}))。不会清空废纸篓，必要时可恢复。")}
        .alert("创建归档副本？",isPresented:$m.confirmArchive){
            Button("取消",role:.cancel){}
            Button("复制并校验"){m.executeArchive()}
        } message:{Text("选中 \(m.pendingArchive.count) 个普通文件。保留原文件；SHA256 校验通过仅表示本地副本一致，并不保证已上传 iCloud。")}
    }
    var subtitle:String{
        switch view{
        case .overview:return "本地空间、创作项目与可回收数据"
        case .clean:return "先预览，再选择；所有重要项目默认保护"
        case .duplicate:return "大小 → 三段抽样 → 完整 SHA256"
        case .archive:return "校验副本、原始路径与可恢复记录"
        case .history:return "每次文件操作有记录，不覆盖原文件"
        }
    }
    var overview:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:16){
                Panel(title:"内部磁盘",icon:"internaldrive") {
                    HStack(alignment:.firstTextBaseline){
                        Text(human(m.free)).font(.system(size:44,weight:.semibold,design:.rounded)).foregroundStyle(.blue)
                        Text("可用 / "+human(m.total)).font(.title3).foregroundStyle(.secondary)
                        Spacer()
                        VStack(alignment:.trailing){Text("参考预留空间").font(.caption);Text("80 GB").font(.title2.bold()).foregroundStyle(m.free>=80_000_000_000 ? .green : .orange)}
                    }
                    GeometryReader{g in ZStack(alignment:.leading){Capsule().fill(.secondary.opacity(0.13));Capsule().fill(LinearGradient(colors:[.blue,.cyan],startPoint:.leading,endPoint:.trailing)).frame(width:g.size.width*max(0,min(1,CGFloat(m.total-m.free)/CGFloat(max(m.total,1)))) )}}.frame(height:11)
                    Text("系统报告的卷可用容量，APFS 共享空间/可清除空间可能使 Finder 数值不同。").font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing:12){
                    Button{m.scan(.overview)}label:{Label("扫描用户目录",systemImage:"magnifyingglass")}.buttonStyle(.borderedProminent).disabled(m.scanning)
                    Button{m.chooseRoot()}label:{Label("添加目录",systemImage:"folder.badge.plus")}.disabled(m.scanning)
                    Spacer()
                    Picker("大型文件阈值",selection:$m.minimum){Text("100 MB").tag(100);Text("500 MB").tag(500);Text("1 GB").tag(1024)}.frame(width:220)
                }
                if !m.extraRoots.isEmpty{Text("额外分析："+m.extraRoots.map{$0.lastPathComponent}.joined(separator:"、")).font(.caption).foregroundStyle(.secondary)}
                Panel(title:"目录占用 · 已扫描普通本地文件",icon:"chart.bar.xaxis"){
                    if m.folderSizes.isEmpty{Text("按下「扫描用户目录」后显示统计，默认无后台扫描。").font(.subheadline).foregroundStyle(.secondary).padding(.vertical,8)}
                    ForEach(m.folderSizes){f in
                        HStack{Text(f.label).lineLimit(1); Spacer(); Text("\(f.files) 项").foregroundStyle(.secondary);Text(human(f.bytes)).monospacedDigit().fontWeight(.semibold)}
                        ProgressView(value:Double(f.bytes),total:Double(max(1,m.folderSizes.map{$0.bytes}.max() ?? 1))).tint(.blue).controlSize(.small)
                    }
                    Text("保护目录、不可读文件、云占位和链接不计入统计；Codex 历史成果与文稿可能重叠。").font(.caption).foregroundStyle(.secondary)
                }
                Panel(title:"专属保护",icon:"lock.shield"){
                    Text("默认保护工程、课程作业、作品集、科研、论文、设计建模/视频编辑等常见源文件；以及私有配置、应用数据、云端占位、软链接和正在运行的渲染任务。").foregroundStyle(.secondary).font(.subheadline)
                    Button{m.addProtectedFolder()}label:{Label("添加保护目录",systemImage:"lock.shield")}.disabled(m.scanning)
                    ForEach(m.protectedFolders,id:\.self){path in
                        HStack{Text(path).font(.caption).lineLimit(1).truncationMode(.middle);Spacer();Button("移除保护"){m.removeProtectedFolder(path)}.disabled(m.scanning)}
                    }
                }
            }.padding(22)
        }
    }
    var clean:some View{
        VStack(alignment:.leading,spacing:10){
            HStack{
                Button{m.scan(.clean)}label:{Label("扫描并预览",systemImage:"magnifyingglass")}.buttonStyle(.borderedProminent).disabled(m.scanning)
                Toggle("仅旧开发缓存",isOn:$m.showCacheOnly).toggleStyle(.checkbox)
                TextField("搜索路径",text:$m.filter).textFieldStyle(.roundedBorder).frame(maxWidth:220)
                Spacer()
                Text("已选 \(m.selectedCacheRows.count) 项").font(.caption).foregroundStyle(.secondary)
                Button("移到废纸篓"){m.askTrash()}.disabled(m.scanning || m.activeRender || m.selectedCacheRows.isEmpty)
            }
            Text("普通大文件仅供审阅，可进入 Finder。只有 uv / pip / npm 旧开发缓存支持选中并送至废纸篓。").font(.caption).foregroundStyle(.secondary)
            if m.shownCandidates.isEmpty {empty("没有候选文件","开始扫描，或取消缓存筛选。")}
            else{
                ScrollView{LazyVStack(alignment:.leading,spacing:1){ForEach(m.shownCandidates){r in
                    fileRow(r, selectable:m.core.cacheAllowed(URL(fileURLWithPath:r.path)), selected:m.chosen.contains(r.path), onSelect:{toggle(r.path,duplicate:false)})
                }}}
            }
        }.padding(20)
    }
    var duplicate:some View{
        VStack(alignment:.leading,spacing:10){
            HStack{
                Button{m.scan(.duplicate)}label:{Label("查找大文件重复项",systemImage:"square.on.square")}.buttonStyle(.borderedProminent).disabled(m.scanning || m.activeRender)
                Spacer()
                Text("≥64 MB · 20 GB 校验预算").font(.caption).foregroundStyle(.secondary)
            }
            Text("只展示独立文件的完整 SHA256 一致组；跳过软链接、硬链接和保护项目。不自动删除重复项，请在 Finder 查看后保留至少一份。").font(.caption).foregroundStyle(.secondary)
            if m.dupes.isEmpty{empty("等待查重","扫描结束后，仅显示已完整验证的重复组。")}
            else{ScrollView{LazyVStack(alignment:.leading,spacing:12){ForEach(Array(Dictionary(grouping:m.dupes,by:{$0.group ?? ""}).keys.sorted()),id:\.self){key in
                let rows=m.dupes.filter{$0.group==key}
                Panel(title:"\(rows.count) 份一致文件 · "+human(rows.first?.bytes ?? 0),icon:"checkmark.seal"){
                    ForEach(rows){r in fileRow(r,selectable:false,selected:false,onSelect:{})}
                }
            }}}}
        }.padding(20)
    }
    var archive:some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                Button{m.chooseArchiveSources()}label:{Label("选取本地文件",systemImage:"plus")}.buttonStyle(.borderedProminent).disabled(m.scanning)
                Button("清空待归档"){m.archived=[]}.disabled(m.archived.isEmpty || m.scanning)
                Spacer()
                Button("选择位置并复制"){m.pickArchive(m.archived)}.disabled(m.scanning || m.archived.isEmpty || m.activeRender)
            }
            Panel(title:"安全归档 · 适合 iCloud Drive",icon:"icloud.and.arrow.up"){
                Text("归档只创建副本并用 SHA256 校验，保留原文件与 JSON 清单。应用不假设 iCloud 已同步；需要腾空间时，请在 Finder 确认云端上传完成后再自行处理原件。").foregroundStyle(.secondary).font(.subheadline)
            }
            if m.archived.isEmpty{empty("等待选择文件","可以选取 Downloads、Desktop、Documents、Movies 中的普通文件。")}
            else{ScrollView{LazyVStack{ForEach(m.archived){r in fileRow(r,selectable:false,selected:false,onSelect:{})}}}}
        }.padding(20)
    }
    var history:some View{
        VStack(alignment:.leading,spacing:10){
            HStack{Text("本地操作记录").font(.headline);Spacer();Button("打开记录目录"){NSWorkspace.shared.open(m.core.recordFolder)}.disabled(m.records.isEmpty)}
            if m.records.isEmpty{empty("暂无操作","未来的归档、废纸篓操作与恢复会显示在这里。")}
            else{ScrollView{LazyVStack(alignment:.leading,spacing:10){ForEach(m.records){r in
                Panel(title:r.type,icon:"checkmark.circle"){
                    Text(URL(fileURLWithPath:r.source).lastPathComponent).fontWeight(.semibold)
                    Text("原始："+r.source).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    Text("目标："+r.destination).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    HStack{
                        Text(r.date.formatted(date:.abbreviated,time:.shortened)+" · "+human(r.bytes)).font(.caption).foregroundStyle(.secondary)
                        Spacer();Button("显示目标"){m.reveal(r.destination)}
                        if r.type.hasPrefix("已验证归档副本"){Button("恢复副本"){m.restore(r)}.disabled(m.activeRender || m.scanning)}
                    }
                }
            }}}}
        }.padding(20)
    }
    func empty(_ title:String,_ body:String)->some View{
        VStack(spacing:9){Image(systemName:"internaldrive").font(.system(size:40)).foregroundStyle(.secondary);Text(title).font(.title3.bold());Text(body).font(.subheadline).foregroundStyle(.secondary)}.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func fileRow(_ r:FileRow,selectable:Bool,selected:Bool,onSelect:@escaping()->Void)->some View{
        HStack(spacing:10) {
            if selectable{Toggle("",isOn:Binding(get:{selected},set:{_ in onSelect()})).labelsHidden().toggleStyle(.checkbox)}
            else {Image(systemName:"doc").foregroundStyle(.secondary).frame(width:18)}
            VStack(alignment:.leading,spacing:3){
                Text(r.name).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(r.path).font(.caption2).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Text(r.reason).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer();Text(human(r.bytes)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            Button{m.reveal(r.path)}label:{Image(systemName:"folder")}.buttonStyle(.borderless).help("Finder 中显示")
        }.padding(9).background(.quaternary.opacity(0.25),in:RoundedRectangle(cornerRadius:8))
    }
    func toggle(_ path:String,duplicate:Bool){
        if duplicate {if m.duplicateChosen.contains(path){m.duplicateChosen.remove(path)}else{m.duplicateChosen.insert(path)}}
        else {if m.chosen.contains(path){m.chosen.remove(path)}else{m.chosen.insert(path)}}
    }
}

@main struct CleanerApp: App {
    var body:some Scene { WindowGroup {ContentView()}.defaultSize(width:1020,height:730).windowResizability(.contentMinSize) }
}
