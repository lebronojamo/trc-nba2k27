using System;
using System.IO;
using System.IO.Compression;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

class DiscordSetup {
 const string Repository = "lebronojamo/trc-nba2k27";
 static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = 2097152, RecursionLimit = 64 };
 static Dictionary<string,object> Object(string text) { return Json.Deserialize<Dictionary<string,object>>(text); }
 static string Text(Dictionary<string,object> value, string key) { return Convert.ToString(value[key]); }
 static string Hash(string file) { using(var stream=File.OpenRead(file)) using(var sha=SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant(); }
 static string LongPath(string path) { string full=Path.GetFullPath(path);if(full.StartsWith(@"\\?\"))return full;return full.StartsWith(@"\\")?@"\\?\UNC\"+full.Substring(2):@"\\?\"+full; }
 static void Require(bool valid,string message) { if(!valid) throw new InvalidDataException(message); }
 static string SafePath(string root,string relative) {
  Require(!String.IsNullOrEmpty(relative) && !Path.IsPathRooted(relative) && relative.IndexOf(':')<0 && !Regex.IsMatch(relative,@"(^|[/\\])\.\.?([/\\]|$)"),"Unsafe package path");
  string prefix=Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar)+Path.DirectorySeparatorChar;
  string path=Path.GetFullPath(Path.Combine(prefix,relative.Replace('/',Path.DirectorySeparatorChar)));
  Require(path.StartsWith(prefix,StringComparison.OrdinalIgnoreCase),"Path escapes installation");
  string cursor=path;
  while(cursor!=null && cursor.Length>=prefix.Length-1) {
   if(File.Exists(cursor)||Directory.Exists(cursor)) Require((File.GetAttributes(cursor)&FileAttributes.ReparsePoint)==0,"Linked installation path refused");
   cursor=Path.GetDirectoryName(cursor);
  }
  return path;
 }
 sealed class Release { public string Tag,Url,Digest; public long Size; }
 static WebClient Client() { var client=new WebClient();client.Headers.Add("User-Agent","TRC-Discord-Setup");client.Encoding=Encoding.UTF8;return client; }
 static Release Latest() {
  ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
  Dictionary<string,object> data;
  using(var client=Client()) data=Object(client.DownloadString("https://api.github.com/repos/"+Repository+"/releases/latest"));
  string tag=Text(data,"tag_name");Require(!(bool)data["draft"] && !(bool)data["prerelease"] && Regex.IsMatch(tag,@"^v\d+\.\d+\.\d+$"),"No supported stable release available");
  Dictionary<string,object> asset=null;
  foreach(var item in (System.Collections.IEnumerable)data["assets"]) {
   var candidate=(Dictionary<string,object>)item;
   if(Text(candidate,"name")=="TRC-Manager-Windows-x64.zip" && Text(candidate,"state")=="uploaded") { Require(asset==null,"Ambiguous release package");asset=candidate; }
  }
  Require(asset!=null,"Full release package is missing");
  string url="https://github.com/"+Repository+"/releases/download/"+tag+"/TRC-Manager-Windows-x64.zip";
  string digest=Text(asset,"digest");long size=Convert.ToInt64(asset["size"]);
  Require(Text(asset,"browser_download_url")==url && Regex.IsMatch(digest,@"^sha256:[a-fA-F0-9]{64}$") && size>0 && size<=536870912,"Invalid release address, checksum or size");
  return new Release { Tag=tag,Url=url,Digest=digest.Substring(7).ToLowerInvariant(),Size=size };
 }
 static string Extract(string zip,string destination,Release release) {
  zip=LongPath(zip);destination=LongPath(destination);
  Require(new FileInfo(zip).Length==release.Size && Hash(zip)==release.Digest,"Download verification failed; nothing will be launched");
  Require(!Directory.Exists(destination) && !File.Exists(destination),"Staging folder already exists");
  using(var archive=ZipFile.OpenRead(zip)) {
   Require(archive.Entries.Count<=3000,"Too many archive entries");
   var seen=new HashSet<string>(StringComparer.OrdinalIgnoreCase);long total=0;
   foreach(var entry in archive.Entries) {
    string name=entry.FullName;
    Require(!Regex.IsMatch(name,@"\\|:|[\x00-\x1f]|[. ](/|$)|(?i)(^|/)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|/|$)"),"Unsafe archive filename");
    SafePath(destination,name);Require(seen.Add(name.TrimEnd('/')),"Duplicate archive filename");
    Require(((entry.ExternalAttributes>>16)&0xF000)!=0xA000,"Archive links are not supported");
    total+=entry.Length;Require(total<=1073741824,"Expanded package is too large");
   }
   Directory.CreateDirectory(destination);
   foreach(var entry in archive.Entries) {
    string target=SafePath(destination,entry.FullName);
    if(entry.Name.Length==0) {Directory.CreateDirectory(target);continue;}
    Directory.CreateDirectory(Path.GetDirectoryName(target));
    using(var input=entry.Open()) using(var output=new FileStream(target,FileMode.CreateNew)) input.CopyTo(output);
   }
  }
  var manifest=Object(File.ReadAllText(SafePath(destination,"SHA256SUMS.json")));
  string prefix=Path.GetFullPath(destination).TrimEnd(Path.DirectorySeparatorChar)+Path.DirectorySeparatorChar;
  int files=0;
  foreach(string file in Directory.GetFiles(destination,"*",SearchOption.AllDirectories)) {
   string relative=file.Substring(prefix.Length).Replace('\\','/');if(relative=="SHA256SUMS.json")continue;
   files++;Require(manifest.ContainsKey(relative)&&Hash(file)==Convert.ToString(manifest[relative]),"Package verification failed: "+relative);
  }
  Require(files==manifest.Count,"Package manifest count mismatch");
  foreach(string file in new[]{"TRC Manager.exe","manager-start.ps1","manager-ui.ps1","manager-engine.ps1","manager-install.ps1","manager-update.ps1","update-worker.ps1","runtime/pwsh.exe","bundle/catalog.json","release.json"}) Require(manifest.ContainsKey(file),"Required file missing: "+file);
  var info=Object(File.ReadAllText(SafePath(destination,"release.json")));
  Require(Convert.ToInt32(info["format"])==1 && Text(info,"version")==release.Tag && Text(info,"repository")==Repository,"Package identity mismatch");
  return SafePath(destination,"TRC Manager.exe");
 }
 static string Install(string root) {
  Directory.CreateDirectory(root);string recordPath=SafePath(root,"installation.json");
  if(File.Exists(recordPath)) {
   var saved=Object(File.ReadAllText(recordPath));string relative=Text(saved,"path");
   Require(Convert.ToInt32(saved["format"])==1 && Regex.IsMatch(relative,@"^releases/v\d+\.\d+\.\d+-[a-f0-9]{32}$"),"Invalid saved installation record");
   string existing=SafePath(root,relative+"/TRC Manager.exe");
   Require(File.Exists(existing)&&Hash(existing)==Text(saved,"launcherSHA256"),"Existing launcher is missing or changed. Keep its files and download the full package for repair.");
   Console.WriteLine("TRC is already installed. Use Update software inside the manager for updates.");return existing;
  }
  Console.WriteLine("Checking the latest TRC release...");var release=Latest();
  string id=release.Tag+"-"+Guid.NewGuid().ToString("N"),relativePath="releases/"+id;
  string zip=SafePath(root,"downloads/"+id+".zip");Directory.CreateDirectory(Path.GetDirectoryName(zip));
  Console.WriteLine("Downloading {0} ({1} MB). Please keep this window open...",release.Tag,Math.Round(release.Size/1000000.0));
  using(var client=Client()) client.DownloadFile(release.Url,zip);
  Console.WriteLine("Verifying the download and package files...");
  string launcher=Extract(zip,SafePath(root,relativePath),release);
  string record=Json.Serialize(new Dictionary<string,object>{{"format",1},{"path",relativePath},{"launcherSHA256",Hash(launcher)}});
  string temporary=SafePath(root,"installation-"+Guid.NewGuid().ToString("N")+".tmp");File.WriteAllText(temporary,record);File.Move(temporary,recordPath);
  Console.WriteLine("Installed to "+Path.GetDirectoryName(launcher));return launcher;
 }
 static void Shortcut(string launcher) {
  string shortcut=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),"TRC Manager.lnk");if(File.Exists(shortcut))return;
  try {
   Type shellType=Type.GetTypeFromProgID("WScript.Shell");object shell=Activator.CreateInstance(shellType);
   object link=shellType.InvokeMember("CreateShortcut",System.Reflection.BindingFlags.InvokeMethod,null,shell,new object[]{shortcut});
   Type linkType=link.GetType();linkType.InvokeMember("TargetPath",System.Reflection.BindingFlags.SetProperty,null,link,new object[]{launcher});
   linkType.InvokeMember("WorkingDirectory",System.Reflection.BindingFlags.SetProperty,null,link,new object[]{Path.GetDirectoryName(launcher)});
   linkType.InvokeMember("Save",System.Reflection.BindingFlags.InvokeMethod,null,link,null);
  } catch {Console.WriteLine("Run this installer again to open TRC if a desktop shortcut was not created.");}
 }
 static int Main(string[] args) {
  AppContext.SetSwitch("Switch.System.IO.UseLegacyPathHandling",false);
  AppContext.SetSwitch("Switch.System.IO.BlockLongPaths",false);
  bool noLaunch=Array.IndexOf(args,"--no-launch")>=0,owned=false;
  using(var mutex=new Mutex(false,@"Local\TRC-Discord-Setup")) try {
   try {owned=mutex.WaitOne(0);}catch(AbandonedMutexException){owned=true;}
   Require(owned,"Another TRC installer is running");
   // Developer verification mode only extracts a verified package; it never launches code.
   if(args.Length==6&&args[0]=="--verify-package") {Console.WriteLine(Extract(args[1],args[2],new Release{Tag=args[3],Digest=args[4],Size=Int64.Parse(args[5])}));return 0;}
   string root=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"TRC Manager");
   int custom=Array.IndexOf(args,"--install-root");if(custom>=0){Require(custom+1<args.Length,"Missing installation folder");root=Path.GetFullPath(args[custom+1]);}
   string launcher=Install(root);
   if(!noLaunch) {Shortcut(launcher);Process.Start(new ProcessStartInfo(launcher){WorkingDirectory=Path.GetDirectoryName(launcher),UseShellExecute=false});}
   Console.WriteLine("Ready. Close 2K and click Install all inside TRC Manager.");return 0;
  } catch(Exception error) {Console.Error.WriteLine("Setup stopped: "+(args.Length>0?error.ToString():error.Message));if(!noLaunch&&args.Length==0){Console.WriteLine("Press Enter to close.");Console.ReadLine();}return 1;}
  finally {if(owned)mutex.ReleaseMutex();}
 }
}
