#requires -Version 5.1
# Ajusta somente a geometria do MuEditor desta instalação. Sai junto com o editor.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root 'Server season 20.2-3\Mu Editor'
$exe = Join-Path $dir 'MuEditor.exe'
$signature = '9FB39BC997596A54E3C87E8B409FF27A39BC3E8251B08413DA7CE0F788EFB34D'
$mutex = [Threading.Mutex]::new($false,'Local\MuB9_Ajustar_MuEditor_20261214')
$owns = $false
try {
    try { $owns = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owns = $true }
    if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $signature) {
        throw 'O MuEditor mudou de versão. Confira a versão antes de aplicar este ajuste.'
    }
    $editor = Get-Process -Name MuEditor -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq $exe } | Select-Object -First 1
    if (!$owns) {
        if ($editor) {
            $shell = New-Object -ComObject WScript.Shell
            [void]$shell.AppActivate([int]$editor.Id)
        }
        return
    }

    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Text;
using System.Runtime.InteropServices;

public static class AjusteMuB9 {
    [StructLayout(LayoutKind.Sequential)]
    struct Rect {
        public int L,T,R,B;
        public int Width {get{return R-L;}}
        public int Height {get{return B-T;}}
    }
    [StructLayout(LayoutKind.Sequential)] struct Point {public int X,Y;}
    [StructLayout(LayoutKind.Sequential)] struct MonitorInfo {public int size;public Rect bounds,work;public int flags;}
    delegate bool EnumProc(IntPtr h,IntPtr arg);
    const string U="user32.dll";
    [DllImport(U)] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport(U)] static extern IntPtr GetWindowDpiAwarenessContext(IntPtr h);
    [DllImport(U)] static extern int GetAwarenessFromDpiAwarenessContext(IntPtr ctx);
    [DllImport(U)] static extern bool EnumWindows(EnumProc cb,IntPtr arg);
    [DllImport(U)] static extern bool EnumChildWindows(IntPtr h,EnumProc cb,IntPtr arg);
    [DllImport(U)] static extern int GetWindowThreadProcessId(IntPtr h,out int id);
    [DllImport(U)] static extern bool IsWindowVisible(IntPtr h);
    [DllImport(U)] static extern bool IsIconic(IntPtr h);
    [DllImport(U)] static extern bool IsZoomed(IntPtr h);
    [DllImport(U)] static extern IntPtr GetParent(IntPtr h);
    [DllImport(U)] static extern bool GetWindowRect(IntPtr h,out Rect rect);
    [DllImport(U)] static extern bool GetClientRect(IntPtr h,out Rect rect);
    [DllImport(U)] static extern bool ClientToScreen(IntPtr h,ref Point pt);
    [DllImport(U)] static extern IntPtr MonitorFromWindow(IntPtr h,int flags);
    [DllImport(U)] static extern bool GetMonitorInfo(IntPtr monitor,ref MonitorInfo info);
    [DllImport(U,CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h,StringBuilder b,int n);
    [DllImport(U,CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h,StringBuilder b,int n);
    [DllImport(U)] static extern bool SetWindowPos(IntPtr h,IntPtr z,int x,int y,int w,int height,uint flags);
    [DllImport(U)] static extern bool ShowWindowAsync(IntPtr h,int command);
    static readonly HashSet<IntPtr> seen = new HashSet<IntPtr>();
    static bool Matches(IntPtr h,int pid) {
        int id;
        return GetWindowThreadProcessId(h,out id)!=0 && id==pid && IsWindowVisible(h);
    }
    static string Kind(IntPtr h){
        var s=new StringBuilder(128); GetClassName(h,s,s.Capacity); return s.ToString();
    }
    static IEnumerable<IntPtr> Children(IntPtr parent,int pid) {
        var result=new List<IntPtr>();
        EnumChildWindows(parent,(h,arg)=>{
            if(GetParent(h)==parent && Matches(h,pid)) result.Add(h);
            return true;
        },IntPtr.Zero);
        return result;
    }
    static Rect Position(IntPtr child,IntPtr parent) {
        Rect r; var pt=new Point();
        if(!GetWindowRect(child,out r)||!ClientToScreen(parent,ref pt)) return new Rect();
        r.L-=pt.X;r.R-=pt.X;r.T-=pt.Y;r.B-=pt.Y;return r;
    }
    static void Place(int pid,IntPtr h,IntPtr parent,int x,int y,int w,int height) {
        if(h==IntPtr.Zero||!Matches(h,pid)||GetParent(h)!=parent)return;
        var r=Position(h,parent);
        if(r.L==x && r.T==y && r.Width==w && r.Height==height)return;
        // Não ativar a janela, não alterar a ordem das janelas.
        SetWindowPos(h,IntPtr.Zero,x,y,w,height,0x14);
    }
    static void MainLayout(int pid,IntPtr h,Rect work,Rect client,Rect win) {
        if(work.Width<582 || work.Height<655)return;
        IntPtr tab=IntPtr.Zero,choose=IntPtr.Zero;
        foreach(var c in Children(h,pid)){
            var r=Position(c,h);
            if(r.Width!=270)continue;
            if(r.Height==578 && Kind(c).Contains("SysTabControl32"))tab=c;
            if(r.Height==116 && Kind(c).Contains(".Window."))choose=c;
        }
        if(tab==IntPtr.Zero||choose==IntPtr.Zero)return;
        if(!IsZoomed(h) && (client.Width<560 || client.Height<609 || win.Height>work.Height || win.Width>work.Width)){
            int x=Math.Max(work.L,Math.Min(win.L,work.R-582));
            int y=work.T+(work.Height-655)/2;
            if(Matches(h,pid))SetWindowPos(h,IntPtr.Zero,x,y,582,655,0x14);
            if(!GetClientRect(h,out client))return;
        }
        if(client.Width>=560 && client.Height>=609){
            Place(pid,choose,h,8,29,270,116);
            Place(pid,tab,h,286,29,270,578);
        }
    }
    static void Items(int pid,IntPtr h,Rect work,Rect client,Rect win) {
        if(work.Height<678 || work.Width<1315)return;
        IntPtr outer=IntPtr.Zero, harmony=IntPtr.Zero, socket=IntPtr.Zero;
        foreach(var c in Children(h,pid)){
            var r=Position(c,h);
            if(r.L==12 && r.Width==392 && (r.Height==707||r.Height==655))outer=c;
        }
        if(outer==IntPtr.Zero)return;
        foreach(var c in Children(outer,pid)){
            var r=Position(c,outer);
            if(r.L==8 && r.T==368 && r.Width==378 && (r.Height==135||r.Height==94))harmony=c;
            if(r.L==8 && (r.T==509||r.T==463) && r.Width==380 && (r.Height==189||r.Height==188))socket=c;
        }
        if(harmony==IntPtr.Zero||socket==IntPtr.Zero)return;
        // Maximizar uma vez se o inventário abre maior que a área de trabalho.
        if(!IsZoomed(h) && (win.Height>work.Height || win.Width>work.Width) && seen.Add(h)){
            if(Matches(h,pid)) ShowWindowAsync(h,3);
            return;
        }
        if(client.Height<655||client.Height>=719)return;
        // Retirar o espaço vazio de Harmony. Manter a grade e os botões em suas posições.
        Place(pid,harmony,outer,8,368,378,94);
        Place(pid,socket,outer,8,463,380,188);
        Place(pid,outer,h,12,0,392,655);
    }
    public static void Apply(int pid) {
        // As posições do editor são calculadas em unidades de 96 DPI.
        var old=SetThreadDpiAwarenessContext(new IntPtr(-1));
        try {
            var windows=new List<IntPtr>();
            EnumWindows((h,arg)=>{if(Matches(h,pid))windows.Add(h);return true;},IntPtr.Zero);
            seen.RemoveWhere(h=>!windows.Contains(h));
            foreach(var h in windows){
                if(IsIconic(h)||GetAwarenessFromDpiAwarenessContext(GetWindowDpiAwarenessContext(h))!=0)continue;
                var title=new StringBuilder(96);GetWindowText(h,title,title.Capacity);
                string t=title.ToString();
                if(t!="Inventory" && !t.StartsWith("MuEditor : : EX2023"))continue;
                var info=new MonitorInfo();info.size=Marshal.SizeOf(info);
                Rect client,win;
                if(!GetMonitorInfo(MonitorFromWindow(h,2),ref info)||!GetClientRect(h,out client)||!GetWindowRect(h,out win))continue;
                if(t=="Inventory")Items(pid,h,info.work,client,win);
                else MainLayout(pid,h,info.work,client,win);
            }
        } finally { if(old!=IntPtr.Zero)SetThreadDpiAwarenessContext(old); }
    }
}
'@

    if (!$editor) {
        $editor = Start-Process -FilePath $exe -WorkingDirectory $dir -PassThru
    }
    while (!$editor.HasExited) {
        [AjusteMuB9]::Apply($editor.Id)
        if ($editor.WaitForExit(650)) { break }
    }
} catch {
    Add-Type -AssemblyName System.Windows.Forms
    [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'MuEditor - ajuste de tela')
} finally {
    if ($owns) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
