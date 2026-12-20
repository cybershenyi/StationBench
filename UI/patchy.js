var d, root=patchy.args.dir+"/", w=Number(patchy.args.width), h=Number(patchy.args.height), standard=Number(patchy.args.standard), t;
function stage(i,fn) {
  console.log("START "+i);
  t=Date.now();
  if(fn()===false) throw Error("Failed step "+i);
  console.log("TIME "+i+" "+(Date.now()-t));
}
stage(0,function(){d=app.open(root+"Summit.psd");});
if((standard && d.layers.length!==4) || d.width!==w || d.height!==h) throw Error("Unexpected PSD size or layer count");
stage(1,function(){d.resizeImage(Math.round(w*0.75),Math.round(h*0.75),{method:"bicubic"});});
stage(2,function(){return d.saveAs(root+"Layers.psd");});
stage(3,function(){d.flatten();});
if(d.layers.length!==1) throw Error("Expected flat image");
stage(4,function(){d.activeLayer.applyFilter('patchy.filters.gaussian_blur',{radius:8});});
stage(5,function(){return d.exportAs(root+"Finish.png");});
