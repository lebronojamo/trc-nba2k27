using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
public static class CourtArt {
 static Color C(string hex){return ColorTranslator.FromHtml(hex);}
 static void Text(Graphics g,string text,RectangleF r,Color colour,bool serif=false){
  using(var family=new FontFamily(serif?"Georgia":"Arial"))using(var p=new GraphicsPath())using(var brush=new SolidBrush(colour)){
   var format=StringFormat.GenericTypographic;p.AddString(text,family,(int)FontStyle.Bold,100,new PointF(0,0),format);var b=p.GetBounds();
   float scale=Math.Min(r.Width/b.Width,r.Height/b.Height);using(var m=new Matrix()){m.Translate(r.X+(r.Width-b.Width*scale)/2,r.Y+(r.Height-b.Height*scale)/2);m.Scale(scale,scale);m.Translate(-b.X,-b.Y);p.Transform(m);}g.FillPath(brush,p);
  }
 }
 static void Star(Graphics g,Color c,float x,float y,float radius){var pts=new PointF[10];for(int i=0;i<10;i++){double a=-Math.PI/2+i*Math.PI/5;float r=(i%2==0?radius:radius*.44f);pts[i]=new PointF(x+(float)Math.Cos(a)*r,y+(float)Math.Sin(a)*r);}using(var b=new SolidBrush(c))g.FillPolygon(b,pts);}
 static void Trophy(Graphics g,Color c,RectangleF r){
  var save=g.Save();g.TranslateTransform(r.X,r.Y);g.ScaleTransform(r.Width/300,r.Height/420);
  using(var b=new SolidBrush(c))using(var pen=new Pen(c,15))using(var p=new GraphicsPath()){
   g.DrawArc(pen,8,60,100,130,85,190);g.DrawArc(pen,192,60,100,130,-95,190);
   p.AddBezier(55,30,55,160,75,235,150,250);p.AddBezier(150,250,225,235,245,160,245,30);p.CloseFigure();g.FillPath(b,p);
   g.FillRectangle(b,132,230,36,100);g.FillPolygon(b,new[]{new PointF(110,320),new PointF(190,320),new PointF(220,350),new PointF(80,350)});g.FillRectangle(b,65,365,170,35);
   using(var dark=new Pen(Color.FromArgb(80,30,36,42),7)){g.DrawLine(dark,90,55,210,55);g.DrawLine(dark,155,280,155,315);}
  }g.Restore(save);
 }
 static void Badge(Graphics g,Image logo,RectangleF r){float aspect=1228f/2036f,h=Math.Min(r.Height,r.Width/aspect),w=h*aspect;g.DrawImage(logo,new RectangleF(r.X+(r.Width-w)/2,r.Y+(r.Height-h)/2,w,h),new RectangleF(410,6,1228,2036),GraphicsUnit.Pixel);}
 static void Skyline(Graphics g,Color c,RectangleF r){using(var b=new SolidBrush(c)){int[] heights={20,35,27,54,38,80,45,30,64,41,51,22,34,59,26};float bw=r.Width/heights.Length;for(int i=0;i<heights.Length;i++){float h=r.Height*heights[i]/80;g.FillRectangle(b,r.X+i*bw,r.Bottom-h,bw*.8f,h);}}}
 static void Wordmark(Graphics g,string style,string label,Color ink,Color accent,RectangleF r){
  using(var b=new SolidBrush(ink))g.FillRectangle(b,r);
  float bar=r.Height*.055f;using(var b=new SolidBrush(accent)){g.FillRectangle(b,r.X,r.Y,r.Width,bar);g.FillRectangle(b,r.X,r.Bottom-bar,r.Width,bar);}
  if(style=="city")Skyline(g,Color.FromArgb(95,accent),new RectangleF(r.X+r.Width*.05f,r.Y+r.Height*.15f,r.Width*.9f,r.Height*.68f));
  Text(g,label,new RectangleF(r.X+r.Width*.06f,r.Y+r.Height*.23f,r.Width*.88f,r.Height*.54f),C("#FFF9ED"),style=="heritage");
 }
 static void Crest(Graphics g,Image logo,string style,string label,Color ink,Color accent,RectangleF r){
  float size=Math.Min(r.Width,r.Height);var square=new RectangleF(r.X+(r.Width-size)/2,r.Y+(r.Height-size)/2,size,size);
  using(var b=new SolidBrush(ink))g.FillEllipse(b,square);using(var p=new Pen(accent,size*.024f))g.DrawEllipse(p,square.X+size*.035f,square.Y+size*.035f,size*.93f,size*.93f);
  if(style=="finals"||style=="cup"||style=="champions")Trophy(g,accent,new RectangleF(square.X+size*.31f,square.Y+size*.12f,size*.38f,size*.53f));
  else if(style=="allstar"){Star(g,accent,square.X+size*.5f,square.Y+size*.39f,size*.29f);Badge(g,logo,new RectangleF(square.X+size*.405f,square.Y+size*.2f,size*.19f,size*.32f));}
  else {if(style=="city")Skyline(g,accent,new RectangleF(square.X+size*.15f,square.Y+size*.16f,size*.7f,size*.38f));Badge(g,logo,new RectangleF(square.X+size*.32f,square.Y+size*.11f,size*.36f,size*.54f));}
  Text(g,label,new RectangleF(square.X+size*.09f,square.Y+size*.70f,size*.82f,size*.12f),C("#FFF9ED"),style=="heritage");
  Text(g,"THE RUSSELL CUP",new RectangleF(square.X+size*.25f,square.Y+size*.86f,size*.5f,size*.035f),accent);
 }
 public static void Render(string output,string logoPath,int width,int height,string kind,string style,string label,string inkHex,string accentHex){
  using(var image=new Bitmap(width,height,PixelFormat.Format32bppArgb))using(var g=Graphics.FromImage(image))using(var logo=Image.FromFile(logoPath)){
   g.Clear(Color.Transparent);g.SmoothingMode=SmoothingMode.AntiAlias;g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.PixelOffsetMode=PixelOffsetMode.HighQuality;
   var ink=C(inkHex);var accent=C(accentHex);var r=new RectangleF(width*.025f,height*.025f,width*.95f,height*.95f);
   if(kind=="clear"){}
   else if(kind=="badge")Badge(g,logo,r);
   else if(kind=="wordmark")Wordmark(g,style,label,ink,accent,new RectangleF(width*.02f,height*.15f,width*.96f,height*.7f));
   else if(kind=="atlas"){
    // Full-court decal atlas: centre medallion plus mirrored sideline wordmarks.
    // Court lines are drawn by the unchanged stock line meshes, never baked here.
    float size=height*.28f;Crest(g,logo,style,label,ink,accent,new RectangleF((width-size)/2,(height-size)/2,size,size));
    Wordmark(g,style,label,ink,accent,new RectangleF(width*.35f,height*.07f,width*.3f,height*.05f));
    var s=g.Save();g.TranslateTransform(width,height);g.RotateTransform(180);Wordmark(g,style,label,ink,accent,new RectangleF(width*.35f,height*.07f,width*.3f,height*.05f));g.Restore(s);
   }else Crest(g,logo,style,label,ink,accent,r);
   image.Save(output,ImageFormat.Png);
  }
 }
}
