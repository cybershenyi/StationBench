(function(){
 var dir=__ROOT__, w=__WIDTH__, h=__HEIGHT__, standard=__STANDARD__, d=null, mode=app.displayDialogs, previous=app.documents.length?app.activeDocument:null;
 if(!new File(dir+"/Summit.psd").exists)throw Error("Test expired");
 function line(s){
  var f=new File(dir+"/times.log");
  if(!f.open("a"))throw Error("Log write failed");
  f.writeln(s);f.close();
 }
 function step(i,fn){
  line("START "+i);var t=new Date().getTime();fn();line("TIME "+i+" "+(new Date().getTime()-t));
 }
 try{
  app.displayDialogs=DialogModes.NO;
  step(0,function(){d=app.open(new File(dir+"/Summit.psd"));});
  if((standard && d.layers.length!==4) || d.width.as('px')!==w || d.height.as('px')!==h)throw Error("Unexpected PSD");
  step(1,function(){d.resizeImage(UnitValue(Math.round(w*0.75),"px"),UnitValue(Math.round(h*0.75),"px"),null,ResampleMethod.BICUBIC);});
  var psd=new PhotoshopSaveOptions();psd.layers=true;
  step(2,function(){d.saveAs(new File(dir+"/Layers.psd"),psd,true,Extension.LOWERCASE);});
  step(3,function(){d.flatten();});
  step(4,function(){d.activeLayer.applyGaussianBlur(8);});
  var png=new PNGSaveOptions();png.interlaced=false;
  step(5,function(){d.saveAs(new File(dir+"/Finish.png"),png,true,Extension.LOWERCASE);});
  line("[done]");
 }finally{
  app.displayDialogs=mode;
  if(d){app.activeDocument=d;d.close(SaveOptions.DONOTSAVECHANGES);}
  if(previous)app.activeDocument=previous;
 }
 return "OK";
})();
