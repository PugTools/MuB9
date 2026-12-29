#requires -Version 5.1
# Diagnostico local do cliente MU. ETW temporario, filtrado por PID e IDs de eventos.
# Nao altera politicas, canais de log, adaptadores, servicos nem firewall.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$client = Join-Path $root 'Client S20.2-3\[MUDevs Emulator] Base Client S20.2-3'
$expected = Join-Path $client 'main.exe'
if ([IntPtr]::Size -ne 8) { throw 'Use PowerShell x64.' }
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.ComponentModel;
using System.Text;
public static class MuClientTrace {
    [StructLayout(LayoutKind.Sequential)]
    struct Filter { public ulong Ptr; public uint Size, Type; }
    [StructLayout(LayoutKind.Sequential)]
    struct Params { public uint Version, Property, ControlFlags; public Guid Source; public IntPtr Filters; public uint Count; }
    [DllImport("advapi32.dll",CharSet=CharSet.Unicode,ExactSpelling=true)]
    static extern uint StartTraceW(out ulong h, string name, IntPtr properties);
    [DllImport("advapi32.dll",CharSet=CharSet.Unicode,ExactSpelling=true)]
    static extern uint ControlTraceW(ulong h, string name, IntPtr properties, uint code);
    [DllImport("advapi32.dll",ExactSpelling=true)]
    static extern uint EnableTraceEx2(ulong h, ref Guid provider, uint control, byte level, ulong any, ulong all, uint timeout, ref Params pars);
    static IntPtr props;
    static ulong session;
    static void Check(uint code) { if (code!=0) throw new Win32Exception((int)code); }
    public static void Open(string name, string file){
        if (file.Length>900 || name.Length>120 || session!=0) throw new ArgumentException();
        var b = new byte[4096];
        Buffer.BlockCopy(Encoding.Unicode.GetBytes(name),0,b,120,name.Length*2);
        Buffer.BlockCopy(Encoding.Unicode.GetBytes(file),0,b,512,file.Length*2);
        props=Marshal.AllocHGlobal(b.Length);
        Marshal.Copy(b,0,props,b.Length);
        Marshal.WriteInt32(props,0,b.Length);
        Marshal.WriteInt32(props,40,1); // QPC
        Marshal.WriteInt32(props,44,0x20000); // WNODE_FLAG_TRACED_GUID
        Marshal.WriteInt32(props,48,64);
        Marshal.WriteInt32(props,60,8); // MiB
        Marshal.WriteInt32(props,64,1); // sequential
        Marshal.WriteInt32(props,68,1);
        Marshal.WriteInt32(props,112,512);
        Marshal.WriteInt32(props,116,120);
        ulong handle;
        Check(StartTraceW(out handle,name,props));
        session=handle;
    }
    public static void Enable(int pid, Guid provider, short[] events){
        if(pid<=0 || events.Length==0 || session==0) throw new ArgumentException();
        int size=4+2*events.Length;
        IntPtr block=Marshal.AllocHGlobal(40+size);
        try{
            IntPtr id=IntPtr.Add(block,32), list=IntPtr.Add(block,40);
            Marshal.WriteInt32(id,pid);
            Marshal.WriteInt16(list,0,1); // include event list
            Marshal.WriteInt16(list,2,(short)events.Length);
            Marshal.Copy(events,0,IntPtr.Add(list,4),events.Length);
            Marshal.StructureToPtr(new Filter{Ptr=(ulong)id.ToInt64(),Size=4,Type=0x80000004U},block,false);
            Marshal.StructureToPtr(new Filter{Ptr=(ulong)list.ToInt64(),Size=(uint)size,Type=0x80000200U},IntPtr.Add(block,16),false);
            var param=new Params{Version=2,Filters=block,Count=2};
            Check(EnableTraceEx2(session,ref provider,1,5,ulong.MaxValue,0,3000,ref param));
        } finally {Marshal.FreeHGlobal(block);}
    }
    public static void Finish(){
        try {
            if(session!=0) { Marshal.WriteInt32(props,112,0); Check(ControlTraceW(session,null,props,1)); session=0; }
        } finally {if(props!=IntPtr.Zero){Marshal.FreeHGlobal(props);props=IntPtr.Zero;}}
    }
}
'@
if (!(New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Requer elevacao para iniciar ETW.' }
$tag='MuLocal-'+[guid]::NewGuid().ToString('N')
$outPath=Join-Path $env:LOCALAPPDATA $tag
[void][IO.Directory]::CreateDirectory($outPath)
$status=Join-Path $outPath 'status.txt'
$file=Join-Path $outPath 'eventos.etl'
function Write-Status([string]$info) { [IO.File]::AppendAllText($status, $info + [Environment]::NewLine) }
try {
    Write-Status "Pronto $tag"
    $end=[datetime]::UtcNow.AddSeconds(125)
    do {
        $match=@(Get-Process -Name 'main' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $expected })
        if ($match.Count -eq 1) { break }
        Start-Sleep -Milliseconds 120
    } while ([datetime]::UtcNow -lt $end)
    if ($match.Count -ne 1) { Write-Status 'Cliente ausente';return }
    $proc=$match[0]
    Write-Status "Cliente $($proc.Id)"
    try {
        [MuClientTrace]::Open($tag,$file)
        [MuClientTrace]::Enable($proc.Id,[guid]'e53c6823-7bb8-44bb-90dc-3f86090d48a6',[int16[]]@(1000,1001,1017,1018,1020,1021,1029,1030))
        [MuClientTrace]::Enable($proc.Id,[guid]'55404e71-4db9-4deb-a5f5-8f86e46dde56',[int16[]]@(1000,1001,1002,1004,1012,1013,1014))
        Write-Status 'Monitorando'
        [void]$proc.WaitForExit(35000)
    } finally { [MuClientTrace]::Finish() }
    Write-Status 'Encerrado'
} catch { Write-Status $_.Exception.GetBaseException().Message; throw }
