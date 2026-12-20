import Cocoa
import ImageIO

@_silgen_name("scene") func scene(_ path:UnsafePointer<CChar>,_ width:Int32)->Int32
typealias Obj = [String:Any]
let files = FileManager.default
let uiPath = Bundle.main.resourceURL!.appendingPathComponent("UI")
let products = ["Patchy Station","PhotoCraft Station","Adobe Photoshop"]
let steps = ["打开 PSD","图像缩放","保存 PSD","拼合图像","高斯模糊","导出 PNG"]
let support = files.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("StationBench")
func json(_ o:Any)->String { String(data: try! JSONSerialization.data(withJSONObject:o,options:[.fragmentsAllowed,.withoutEscapingSlashes]),encoding:.utf8)! }
func txt(_ u:URL)->String { (try? String(contentsOf:u,encoding:.utf8)) ?? "" }
func timeNow()->Double { ProcessInfo.processInfo.systemUptime }
struct Issue:LocalizedError {
 let text:String
 init(_ s:String){text=s}
 var errorDescription:String?{text}
}
func model()->String {
 var b=[CChar](repeating:0,count:256), n=b.count
 sysctlbyname("machdep.cpu.brand_string",&b,&n,nil,0)
 return String(cString:b)
}
func hardware()->String {
 let p=ProcessInfo.processInfo,v=p.operatingSystemVersion
 return "\(model())  ·  \(p.physicalMemory >> 30) GB  ·  macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
}
func discover(_ i:Int)->String {
 if let path=UserDefaults.standard.string(forKey:"app\(i)"),files.fileExists(atPath:path){return path}
 if i==2{return NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.adobe.Photoshop")?.path ?? ""}
 var dirs=[Bundle.main.bundleURL.deletingLastPathComponent().path]
 dirs.append("/Applications")
 for folder in dirs{
  let p=folder+"/"+products[i]+".app"
  if files.fileExists(atPath:p){return p}
 }
 return ""
}
func appVersion(_ p:String)->String{
 guard let d=NSDictionary(contentsOfFile:p+"/Contents/Info.plist") else{return "未找到"}
 return d["CFBundleShortVersionString"] as? String ?? "未知"
}
struct PSDSource {
 let url:URL
 let width:Int, height:Int, bytes:Int64
 init(_ url:URL)throws {
  let meta=try url.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey])
  guard meta.isRegularFile == true else { throw Issue("请选择本地 PSD 文件") }
  let file=try FileHandle(forReadingFrom:url)
  defer{try? file.close()}
  let header=try file.read(upToCount:26) ?? Data()
  func number(_ start:Int,_ count:Int)->Int {
   header[start..<(start+count)].reduce(0){$0*256+Int($1)}
  }
  guard header.count==26,header.prefix(4)==Data("8BPS".utf8),number(4,2)==1 else {throw Issue("请选择有效的 PSD 文件，暂不支持 PSB")}
  guard number(22,2)==8,number(24,2)==3,(3...56).contains(number(12,2)) else {throw Issue("为保证三款软件测试一致，请使用 RGB 8 位 PSD")}
  width=number(18,4);height=number(14,4)
  guard (1...30000).contains(width),(1...30000).contains(height) else {throw Issue("PSD 尺寸无效")}
  bytes=Int64(meta.fileSize ?? 0)
  self.url=url
 }
}
func validate(_ root:URL,_ w:Int,_ h:Int, standard:Bool)throws{
 let f=try FileHandle(forReadingFrom:root.appendingPathComponent("Layers.psd"))
 defer{try? f.close()}
 func be(_ n:Int)throws->Int {
  guard let d=try f.read(upToCount:n),d.count==n else{throw Issue("PSD 文件不完整")}
  return d.reduce(0){$0*256+Int($1)}
 }
 guard try be(4)==0x38425053,try be(2)==1 else{throw Issue("PSD 格式异常")}
 try f.seek(toOffset:14)
 guard try be(4)==h,try be(4)==w else{throw Issue("PSD 尺寸不符")}
 try f.seek(toOffset:26)
 for _ in 0..<2{let size=try be(4);try f.seek(toOffset:f.offset()+UInt64(size))}
 if standard {
 guard try be(4)>0,try be(4)>0,abs(Int(Int16(truncatingIfNeeded:try be(2))))==4 else{throw Issue("PSD 未保留四个图层")}
 }
 guard let src=CGImageSourceCreateWithURL(root.appendingPathComponent("Finish.png") as CFURL,nil),
       let img=CGImageSourceCreateImageAtIndex(src,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary),
       img.width==w,img.height==h,CGImageSourceGetStatusAtIndex(src,0) == .statusComplete else {throw Issue("PNG 解码或尺寸校验失败")}
}
final class SocketLink {
 let fd=socket(AF_INET,SOCK_STREAM,0)
 deinit{if fd>=0{close(fd)}}
 func connectTo(_ port:UInt16)->Bool{
  var address=sockaddr_in()
  address.sin_len=UInt8(MemoryLayout<sockaddr_in>.size)
  address.sin_family=sa_family_t(AF_INET)
  address.sin_port=port.bigEndian
  address.sin_addr.s_addr=inet_addr("127.0.0.1")
  var yes:Int32=1, timeout=timeval(tv_sec:1,tv_usec:0)
  setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&yes,4)
  setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,socklen_t(MemoryLayout<timeval>.size))
  return withUnsafePointer(to:&address){ a in a.withMemoryRebound(to:sockaddr.self,capacity:1){ Darwin.connect(fd,$0,16)==0 } }
 }
 func call(_ m:String,_ p:Obj,_ check:()throws->Void)throws->Obj{
  let line=json(["id":1,"method":m,"params":p])+"\n"
  let sent=line.withCString{send(fd,$0,line.utf8.count,0)}
  guard sent==line.utf8.count else{throw Issue("PCS 连接已断开")}
  var b=[UInt8](repeating:0,count:8192),d=Data()
  while d.last != 10{
   try check()
   let n=recv(fd,&b,b.count,0)
   if n<0 && (errno==EAGAIN || errno==EINTR){continue}
   guard n>0,d.count<4000000 else{throw Issue("PhotoCraft Station 没有返回完整结果")}
   d.append(b,count:n)
  }
  let obj=try JSONSerialization.jsonObject(with:d) as? Obj
  guard obj?["ok"] as? Bool == true else{throw Issue(String(describing:obj?["error"] ?? "PCS 操作失败"))}
  return obj?["result"] as? Obj ?? [:]
 }
}
final class Run {
 let lock=NSLock()
 var stop=false
 func cancel(){lock.lock();stop=true;lock.unlock()}
 var canceled:Bool{lock.lock();defer{lock.unlock()};return stop}
 let apps:[String], ids:[Int], w:Int, rounds:Int
 let source:PSDSource?
 var height:Int { source?.height ?? w*2/3 }
 var outW:Int { max(1,(w*3+2)/4) }
 var outH:Int { max(1,(height*3+2)/4) }
 let emit:(Obj)->Void
 var deadline=0.0
 init(_ apps:[String],_ ids:[Int],_ w:Int,_ rounds:Int,source:PSDSource? = nil,_ emit:@escaping(Obj)->Void){
  self.apps=apps;self.ids=ids;self.source=source;self.w=source?.width ?? w;self.rounds=rounds;self.emit=emit
 }
 func check()throws{
  if canceled{throw Issue("测试已停止")}
  if timeNow()>deadline{throw Issue("操作超时，请检查软件是否有弹窗")}
 }
 func proc(_ exe:URL,_ args:[String],_ root:URL)throws->Process{
  let task=Process()
  task.executableURL=exe;task.arguments=args
  var env=ProcessInfo.processInfo.environment
  env["PHOTOCRAFT_CONFIG_DIR"]=root.appendingPathComponent("config").path
  env["PATCHY_SETTINGS_DIR"]=root.appendingPathComponent("config").path
  env.removeValue(forKey:"PATCHY_BRUSH_SETTINGS_FILE")
  env.removeValue(forKey:"PATCHY_RECENT_SETTINGS_FILE")
  task.environment=env
  let log=root.appendingPathComponent("output.log")
  files.createFile(atPath:log.path,contents:nil)
  let handle=try FileHandle(forWritingTo:log)
  task.standardOutput=handle;task.standardError=handle
  try task.run();return task
 }
 func terminate(_ p:Process){
  if p.isRunning {p.terminate();for _ in 0..<20 where p.isRunning{usleep(50000)}
   if p.isRunning {kill(p.processIdentifier,SIGKILL)}
  }
 }
 func fox(_ exe:URL,_ root:URL,_ stage:(Int,Double?)->Void)throws->[Double]{
  let port=UInt16.random(in:49152...65000), token=root.appendingPathComponent("control.token")
  let p=try proc(exe,["--new-instance","--control","\(port)","--control-token-file",token.path,"--automation-read-root",root.path,"--automation-write-root",root.path],root)
  defer{terminate(p)}
  var client:SocketLink?
  for _ in 0..<450 {
   try check()
   if !p.isRunning{break}
   if txt(token).count>=64{
    let c=SocketLink()
    if c.connectTo(port){client=c;break}
   }
   usleep(100000)
  }
  guard let c=client else{throw Issue("未能启动 PhotoCraft Station 独立测试实例，请检查版本和本地控制设置")}
  _=try c.call("auth",["token":txt(token).trimmingCharacters(in:.whitespacesAndNewlines)],check)
  let commands:[(String,Obj)]=[
   ("app.open",["path":"Summit.psd"]),
   ("engine.execute",["command":"image.imageSize","params":["width":outW,"height":outH,"resample":"bicubic"] as Obj]),
   ("app.save",["path":"Layers.psd","maximizeCompatibility":true]),
   ("engine.execute",["command":"layer.flattenImage","params":Obj()]),
   ("engine.execute",["command":"filter.blur.gaussianBlur","params":["radius":8]]),
   ("app.save",["path":"Finish.png"])]
  var values=[Double]()
  for (i,item) in commands.enumerated(){
   try check();stage(i,nil)
   var params=item.1;params["wait"]=true
   let t=timeNow()
   _=try c.call(item.0,params,check)
   let ms=(timeNow()-t)*1000
   stage(i,ms);values.append(ms)
  }
  return values
 }
 func script(_ id:Int,_ exe:URL,_ root:URL,_ stage:(Int,Double?)->Void)throws->[Double]{
  let adobe=id==2, log=root.appendingPathComponent("times.log")
  var args=[String]()
  if adobe{
   let path=root.appendingPathComponent("job.jsx")
   let code=txt(uiPath.appendingPathComponent("adobe.jsx")).replacingOccurrences(of:"__WIDTH__",with:"\(w)").replacingOccurrences(of:"__HEIGHT__",with:"\(height)").replacingOccurrences(of:"__STANDARD__",with:source == nil ? "true":"false").replacingOccurrences(of:"__ROOT__",with:json(root.path))
   try code.write(to:path,atomically:true,encoding:.utf8)
   args=[uiPath.appendingPathComponent("run.applescript").path,path.path]
  }else{
   args=["--headless","--run-script",uiPath.appendingPathComponent("patchy.js").path,"--script-arg","dir="+root.path,"--script-arg","width=\(w)","--script-arg","height=\(height)","--script-arg","standard="+(source == nil ? "1":"0"),"--script-output",log.path]
  }
  let p=try proc(adobe ? URL(fileURLWithPath:"/usr/bin/osascript"):exe,args,root)
  defer{terminate(p)}
  var last=0,vals=[Double]()
  while true{
   let running=p.isRunning
   let lines=txt(log).components(separatedBy:.newlines)
   for line in lines.dropLast().dropFirst(last){
    last+=1
    let fields=line.split(separator:" ")
    if fields.count>=2,let i=Int(fields[1]),steps.indices.contains(i){
     if fields[0]=="START"{stage(i,nil)}
     if fields[0]=="TIME",fields.count==3,let t=Double(fields[2]),t>=0,t.isFinite,i==vals.count{vals.append(t);stage(i,t)}
    }
   }
   if !running{break}
   // Let Photoshop restore dialogs and close only our own document before cleanup.
   if !adobe {try check()}
   if adobe && !files.fileExists(atPath:log.path) {
    if canceled {throw Issue("已停止等待 Photoshop")}
    if timeNow()>deadline-540 {throw Issue("等待 Photoshop 超时。请先手动启动，确认暂存盘或登录提示，再单独重测。")}
   }
   usleep(90000)
  }
  try check()
  guard p.terminationStatus==0,vals.count==6,txt(log).contains("[done]") else{
   let err=txt(root.appendingPathComponent("output.log"))
   if err.contains("-1743"){throw Issue("请在系统设置 → 隐私与安全性 → 自动化中允许控制 Photoshop")}
   let reason=adobe ? String(err.prefix(300)):String(txt(log).suffix(300))
   throw Issue(reason.isEmpty ? "软件未完成全部项目，请确认可正常启动" : reason)
  }
  return vals
 }
 func run()throws->Obj{
  let fm=files
  let dir=fm.temporaryDirectory.appendingPathComponent("StationBench-"+UUID().uuidString)
  try fm.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
  defer{try? fm.removeItem(at:dir)}
  let fixture=dir.appendingPathComponent("Summit.psd")
  let free=(try fm.attributesOfFileSystem(forPath:dir.path)[.systemFreeSize] as? NSNumber)?.int64Value ?? Int64.max
  guard free>Int64(w*height)*60+300000000+(source?.bytes ?? 0)*2 else{throw Issue("暂存目录剩余空间不足")}
  if let src=source {
   try fm.copyItem(at:src.url,to:fixture)
   let actual=try PSDSource(fixture)
   guard actual.width==w,actual.height==height,actual.bytes==src.bytes else {throw Issue("文件已变化，请重新选择 PSD")}
  } else {
  guard scene(fixture.path,Int32(w))==0 else{throw Issue("无法准备分层测试文件")}
  }
  let started=Date()
  var results=[[Double]](repeating:[],count:3),raw=[[[Double]]](repeating:[],count:3),errors=[String](repeating:"",count:3)
  for r in 0..<rounds {
   for j in ids.indices {
    let id=ids[(j+r)%ids.count]
    deadline=timeNow()+660
    try check()
    guard errors[id].isEmpty else{continue}
    let root=dir.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at:root,withIntermediateDirectories:true)
    defer{try? fm.removeItem(at:root)}
    try fm.copyItem(at:fixture,to:root.appendingPathComponent("Summit.psd"))
    let base:Obj=["id":id,"round":r+1,"index":r*ids.count+j]
    func stage(_ i:Int,_ t:Double?){
     var msg=base;msg["step"]=i;msg["type"]="stage";if let t=t{msg["ms"]=t};emit(msg)
    }
    stage(-1,nil)
    do{
     guard let exe=Bundle(path:apps[id])?.executableURL else{throw Issue("未找到程序")}
     let vals=try id==1 ? fox(exe,root,stage):script(id,exe,root,stage)
     try validate(root,outW,outH,standard:source == nil)
     raw[id].append(vals)
     emit(["type":"verified","id":id,"vals":vals])
    }catch{
     if canceled{throw Issue("测试已停止")}
     errors[id]=error.localizedDescription
     emit(["type":"error","id":id,"error":errors[id]])
    }
   }
  }
  for i in ids where raw[i].count==rounds {
   results[i]=steps.indices.map{k in raw[i].map{$0[k]}.sorted()[rounds/2]}
  }
  return ["type":"result","date":ISO8601DateFormatter().string(from:started),"host":hardware(),"suite":source == nil ? "Summit 1.1":"Custom PSD","custom":source != nil,"height":height,"width":w,"rounds":rounds,"ids":ids,"versions":apps.map(appVersion),"values":results,"raw":raw,"errors":errors]
 }
}
