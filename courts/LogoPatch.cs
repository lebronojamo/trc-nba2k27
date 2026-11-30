using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
public static class LogoPatch {
 public static Rectangle Find(Bitmap b, Rectangle region, bool gold) {
  int l=region.Right,t=region.Bottom,r=-1,d=-1;
  for(int y=region.Top;y<region.Bottom;y++)for(int x=region.Left;x<region.Right;x++){
   var c=b.GetPixel(x,y);bool light=gold?c.R>155&&c.G>130&&c.B>65&&Math.Abs(c.R-c.G)<65:c.R>170&&c.G>170&&c.B>170&&Math.Max(c.R,Math.Max(c.G,c.B))-Math.Min(c.R,Math.Min(c.G,c.B))<42;
   if(c.A>180&&light){l=Math.Min(l,x);r=Math.Max(r,x);t=Math.Min(t,y);d=Math.Max(d,y);}
  }
  if(r<l||d<t)throw new Exception("No logo within region "+region);
  if(region!=new Rectangle(0,0,b.Width,b.Height)&&(l==region.Left||r==region.Right-1||t==region.Top||d==region.Bottom-1))throw new Exception("Logo region touches search boundary: "+region+" -> "+new Rectangle(l,t,r-l+1,d-t+1));
  return new Rectangle(l,t,r-l+1,d-t+1);
 }
 static GraphicsPath Round(RectangleF r,float radius){var p=new GraphicsPath();float d=radius*2;if(d<1){p.AddRectangle(r);return p;}p.AddArc(r.X,r.Y,d,d,180,90);p.AddArc(r.Right-d,r.Y,d,d,270,90);p.AddArc(r.Right-d,r.Bottom-d,d,d,0,90);p.AddArc(r.X,r.Bottom-d,d,d,90,90);p.CloseFigure();return p;}
 public static void Badge(Bitmap b,Bitmap logo,Rectangle outer,int rotation,float inset) {
  var inner=new RectangleF(outer.X+inset,outer.Y+inset,outer.Width-2*inset,outer.Height-2*inset);
  using(var art=new Bitmap(logo))using(var g=Graphics.FromImage(b)){
   if(rotation==90)art.RotateFlip(RotateFlipType.Rotate90FlipNone);else if(rotation==270)art.RotateFlip(RotateFlipType.Rotate270FlipNone);
   g.CompositingMode=CompositingMode.SourceOver;g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.PixelOffsetMode=PixelOffsetMode.HighQuality;
   using(var clip=Round(inner,Math.Max(0,Math.Min(outer.Width,outer.Height)*.20f-inset)))using(var fill=new SolidBrush(Color.FromArgb(5,44,72))){g.SetClip(clip);g.FillRectangle(fill,inner);g.DrawImage(art,inner);}
  }
 }
 public static void Word(Bitmap b,Bitmap logo,Rectangle r){
  // Extract the actual approved TRC lettering; no substitute court typography.
  using(var letters=logo.Clone(new Rectangle(575,1580,565,365),PixelFormat.Format32bppArgb)){
   for(int y=0;y<letters.Height;y++)for(int x=0;x<letters.Width;x++){var c=letters.GetPixel(x,y);int a=(c.R>180&&c.G>170&&c.B>130)?c.A:0;letters.SetPixel(x,y,Color.FromArgb(a,255,255,255));}
   var bg=b.GetPixel(r.X,r.Y);
   using(var g=Graphics.FromImage(b))using(var fill=new SolidBrush(bg)){g.CompositingMode=CompositingMode.SourceCopy;g.FillRectangle(fill,r);g.CompositingMode=CompositingMode.SourceOver;g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.DrawImage(letters,r);}
  }
 }
 public static void Star(Bitmap b,Bitmap logo){
  var pts=new Point[]{new Point(154,78),new Point(176,145),new Point(248,145),new Point(190,186),new Point(212,254),new Point(154,212),new Point(96,254),new Point(118,186),new Point(60,145),new Point(132,145)};
  for(int i=0;i<pts.Length;i++){pts[i].X+=3950;pts[i].Y+=3660;}
  var blueColor=b.GetPixel(4070,3820);var redColor=b.GetPixel(4140,3820);
  using(var p=new GraphicsPath())using(var g=Graphics.FromImage(b)){
   p.AddPolygon(pts);g.SetClip(p);using(var blue=new SolidBrush(blueColor))g.FillRectangle(blue,3970,3700,280,260);
   using(var red=new SolidBrush(redColor))g.FillPolygon(red,new Point[]{new Point(4106,3700),new Point(4250,3700),new Point(4250,3950),new Point(4131,3950)});
  }
  using(var letters=logo.Clone(new Rectangle(575,1580,565,365),PixelFormat.Format32bppArgb)){
   for(int y=0;y<letters.Height;y++)for(int x=0;x<letters.Width;x++){var c=letters.GetPixel(x,y);letters.SetPixel(x,y,Color.FromArgb(c.R>180&&c.G>170&&c.B>130?c.A:0,255,255,255));}
   using(var g=Graphics.FromImage(b)){g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.DrawImage(letters,new Rectangle(4070,3810,80,52));}
  }
 }
}
