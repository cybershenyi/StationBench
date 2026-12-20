import Cocoa
import WebKit
import UniformTypeIdentifiers
@main final class Desktop:NSObject,NSApplicationDelegate,WKScriptMessageHandler,NSWindowDelegate,WKNavigationDelegate{
 var window:NSWindow!
 var web:WKWebView!
 var job:Run?
 var source:PSDSource?
 var history=[Obj]()
 let store=support.appendingPathComponent("history.json")
 static func main(){
  let delegate=Desktop(),app=NSApplication.shared
  app.setActivationPolicy(.regular);app.delegate=delegate
  withExtendedLifetime(delegate){app.run()}
 }
 func applicationDidFinishLaunching(_ notification:Notification){
  let menu=NSMenu(),entry=NSMenuItem(),sub=NSMenu()
  sub.addItem(withTitle:"退出 StationBench",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
  entry.submenu=sub;menu.addItem(entry)
  let edit=NSMenuItem(),items=NSMenu(title:"编辑")
  items.addItem(withTitle:"复制",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
  items.addItem(withTitle:"全选",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
  edit.submenu=items;menu.addItem(edit)
  NSApp.mainMenu=menu
  let config=WKWebViewConfiguration()
  config.userContentController.add(self,name:"bench")
  web=WKWebView(frame:.zero,configuration:config);web.navigationDelegate=self
  let f=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:800)
  window=NSWindow(contentRect:NSRect(x:0,y:0,width:min(1170,f.width-30),height:min(790,f.height-60)),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
  window.minSize=NSSize(width:945,height:645)
  window.title="StationBench    ·    图像性能测试"
  window.delegate=self;window.isReleasedWhenClosed=false;window.contentView=web;window.center()
  if let data=try? Data(contentsOf:store),let rows=try? JSONSerialization.jsonObject(with:data) as? [Obj]{history=rows}
  let jpg=try! Data(contentsOf:uiPath.appendingPathComponent("summit.jpg"))
  let badge=(try? Data(contentsOf:uiPath.appendingPathComponent("StationBench.png"))) ?? Data()
  let page=txt(uiPath.appendingPathComponent("index.html"))
    .replacingOccurrences(of:"station-badge",with:"data:image/png;base64,"+badge.base64EncodedString())
    .replacingOccurrences(of:"url(summit.jpg)",with:"url(data:image/jpeg;base64,"+jpg.base64EncodedString()+")")
    .replacingOccurrences(of:"<script src=\"ui.js\"></script>",with:"<script>"+txt(uiPath.appendingPathComponent("ui.js"))+"</script>")
  window.title="StationBench · 加载中…"
  web.loadHTMLString(page,baseURL:nil)
  window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
 }
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
 func windowShouldClose(_ sender:NSWindow)->Bool{readyToClose()}
 func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{readyToClose() ? .terminateNow:.terminateCancel}
 func readyToClose()->Bool{if let j=job{j.cancel();send(["type":"stopping"]);return false};return true}
 func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
  decisionHandler(action.request.url?.absoluteString=="about:blank" ? .allow:.cancel)
 }
 func send(_ data:Obj){web.evaluateJavaScript("receive("+json(data)+")")}
 func setup(){
  let paths=products.indices.map(discover)
  let icons=paths.map{p->String in
   if p.isEmpty{return ""}
   let icon=NSWorkspace.shared.icon(forFile:p)
   let img=NSImage(size:NSSize(width:64,height:64))
   img.lockFocus();icon.draw(in:NSRect(x:0,y:0,width:64,height:64));img.unlockFocus()
   guard let t=img.tiffRepresentation,let d=NSBitmapImageRep(data:t)?.representation(using:.png,properties:[:]) else{return ""}
   return "data:image/png;base64,"+d.base64EncodedString()
  }
  send(["type":"setup","host":hardware(),"paths":paths,"icons":icons,"versions":paths.map(appVersion),"history":history])
 }
 func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage){
  guard message.frameInfo.isMainFrame,let m=message.body as? Obj,let op=m["op"] as? String else{return}
  if op=="cancel"{job?.cancel();send(["type":"stopping"]);return}
  if op=="pin"{window.level=(m["on"] as? Bool == true) ? .floating:.normal;return}
  guard job==nil else{return}
  switch op{
  case "ready":
   window.title="StationBench    ·    图像性能测试"
   setup()
  case "choosePSD":
   let panel=NSOpenPanel()
   panel.title="选择基准测试 PSD"
   panel.message="仅在本机使用临时副本。支持 RGB 8 位 PSD。"
   panel.allowedContentTypes=[UTType(filenameExtension:"psd") ?? .data]
   panel.allowsMultipleSelection=false
   panel.canChooseDirectories=false
   panel.beginSheetModal(for:window){r in
    guard r == .OK,let url=panel.url else{return}
    do{
     let src=try PSDSource(url)
     self.source=src
     self.send(["type":"source","name":url.lastPathComponent,"width":src.width,"height":src.height,"bytes":src.bytes])
    }catch{self.send(["type":"notice","text":error.localizedDescription])}
   }
  case "clearPSD": source=nil
  case "choose":
   guard let i=m["id"] as? Int,i==0 || i==1 else{return}
   let p=NSOpenPanel();p.allowedContentTypes=[.applicationBundle];p.message="选择 "+products[i]+" 应用"
   p.beginSheetModal(for:window){r in
    if r == .OK,let path=p.url?.path {
     if Bundle(path:path)?.executableURL?.lastPathComponent == (i==0 ? "Patchy":"photocraft"){
      UserDefaults.standard.set(path,forKey:"app\(i)");self.setup()
     }else{self.send(["type":"notice","text":"请选择 "+products[i]+" 的 Mac 版应用"])}
    }
   }
  case "save","sample":
   let sample=op=="sample", csv=m["csv"] as? Bool == true
   let panel=NSSavePanel();panel.nameFieldStringValue=sample ? "Summit.psd":("StationBench-"+String(Int(Date().timeIntervalSince1970))+(csv ? ".csv":".html"))
   panel.beginSheetModal(for:window){r in
    guard r == .OK,let path=panel.url else{return}
    do{
     if sample,let w=m["width"] as? Int,[1536,3072,4608].contains(w){
      let tmp=files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer{try? files.removeItem(at:tmp)}
      guard scene(tmp.path,Int32(w))==0 else{throw Issue("生成失败")}
      try Data(contentsOf:tmp,options:.mappedIfSafe).write(to:path,options:.atomic)
     }else if let text=m["text"] as? String{
      try text.write(to:path,atomically:true,encoding:.utf8)
     }else{return}
     NSWorkspace.shared.activateFileViewerSelecting([path])
    }catch{self.send(["type":"notice","text":error.localizedDescription])}
   }
  case "start":
   guard let ids=m["ids"] as? [Int],!ids.isEmpty,Set(ids).isSubset(of:Set([0,1,2])),
         let w=m["width"] as? Int,[1536,3072,4608].contains(w),let n=m["rounds"] as? Int,[1,3,5].contains(n) else{return}
   let run=Run(products.indices.map(discover),ids,w,n,source:source){data in DispatchQueue.main.async{self.send(data)}}
   job=run
   DispatchQueue.global(qos:.userInitiated).async{
    let activity=ProcessInfo.processInfo.beginActivity(options:[.userInitiated,.idleSystemSleepDisabled],reason:"StationBench")
    defer{ProcessInfo.processInfo.endActivity(activity)}
    do{
     let report=try run.run()
     DispatchQueue.main.async{
      self.job=nil
      if run.canceled{self.send(["type":"halt","text":"已停止"]);return}
      self.history.insert(report,at:0)
      self.history=Array(self.history.prefix(100))
      self.send(report)
      do{
       try files.createDirectory(at:support,withIntermediateDirectories:true)
       try Data(json(self.history).utf8).write(to:self.store,options:.atomic)
      }catch{self.send(["type":"notice","text":"历史记录写入失败"])}
     }
    }catch{DispatchQueue.main.async{self.job=nil;self.send(["type":"halt","text":error.localizedDescription])}}
   }
  default:break
  }
 }
}
