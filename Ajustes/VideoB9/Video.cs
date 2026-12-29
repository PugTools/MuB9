using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using System.Drawing;
using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.Win32;

class VideoB9 : Form {
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr hwnd,int id,uint modifiers,uint key);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr hwnd,int id);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool EnumDisplaySettings(string name,int mode,[In,Out] byte[] data);
    static readonly string dir=AppDomain.CurrentDomain.BaseDirectory;
    static readonly string cfg=Path.Combine(dir,"LauncherOption.if");
    static readonly string[] modes={"800 × 600","832 × 624","1024 × 768","1152 × 864","1280 × 720","1280 × 800","1440 × 900","1600 × 900","1680 × 1050","1760 × 990","1920 × 1080"};
    static readonly Encoding raw=Encoding.GetEncoding(28591);
    ComboBox size=new ComboBox();
    CheckBox window=new CheckBox();
    Label status,screen;
    Timer tick=new Timer();
    bool registered;
    const string gpuKey=@"Software\Microsoft\DirectX\UserGpuPreferences";
    Label Line(string t,int y,int h,float pt,Color color) {
        var l=new Label{Text=t,ForeColor=color,Font=new Font("Segoe UI",pt),AutoSize=false};
        l.SetBounds(22,y,396,h);Controls.Add(l);return l;
    }
    void Btn(string t,int x,int y,int w,Action action) {
        var b=new Button{Text=t,FlatStyle=FlatStyle.Flat,BackColor=Color.FromArgb(35,54,74),ForeColor=Color.White};
        b.FlatAppearance.BorderColor=Color.SlateGray;b.SetBounds(x,y,w,36);
        b.Click+=delegate{try{action();}catch(Exception e){status.Text=e.Message;}};Controls.Add(b);
    }
    static int Read(string s,string key,int max){
        var m=Regex.Matches(s,@"(?m)^"+key+@":(\d+)\r?$");
        if(m.Count!=1||int.Parse(m[0].Groups[1].Value)>max)throw new InvalidDataException("Revise "+key+" no Resolution Changer.");
        return int.Parse(m[0].Groups[1].Value);
    }
    static string Set(string s,int i,bool win){
        Read(s,"DevModeIndex",11);Read(s,"WindowMode",1);
        if(i<1||i>11)throw new InvalidDataException("Selecione a resolução.");
        return Regex.Replace(Regex.Replace(s,@"(?m)^DevModeIndex:\d+(?=\r?$)","DevModeIndex:"+i),@"(?m)^WindowMode:\d+(?=\r?$)","WindowMode:"+(win?1:0));
    }
    void Save(){
        string s=File.ReadAllText(cfg,raw),n=Set(s,size.SelectedIndex+1,window.Checked);
        if(s!=n){
            string tmp=cfg+"."+Guid.NewGuid().ToString("N");
            File.WriteAllText(tmp,n,raw);
            if(File.ReadAllText(cfg,raw)!=s)throw new IOException("Configuração alterada. Reabra o painel.");
            File.Replace(tmp,cfg,null);
        }
        status.Text="Salvo. Feche e abra o jogo para aplicar.";
    }
    void Gpu(){
        using(var k=Registry.CurrentUser.CreateSubKey(gpuKey)){
            var path=Path.Combine(dir,"main.exe");
            string old=(string)k.GetValue(path,"");
            var next=Regex.Replace(old,@"(?i)(^|;)GpuPreference=\d+(?=;|$)","$1GpuPreference=2");
            if(!Regex.IsMatch(next,@"(?i)(^|;)GpuPreference=2(;|$)")) next=next.TrimEnd(';')+(next.Length>0?";":"")+"GpuPreference=2;";
            k.SetValue(path,next,RegistryValueKind.String);
            status.Text="Preferência de alto desempenho salva para este MU. Reinicie o jogo.";
        }
    }
    void RefreshStats(){
        var d=new byte[220];d[68]=220;
        string display=EnumDisplaySettings(null,-1,d)?BitConverter.ToInt32(d,172)+" × "+BitConverter.ToInt32(d,176)+"   •   "+BitConverter.ToInt32(d,184)+" Hz":"Monitor principal";
        string fps="FPS indisponível";
        foreach(var p in Process.GetProcessesByName("main"))using(p){
            try {
                if(!String.Equals(p.MainModule.FileName,Path.Combine(dir,"main.exe"),StringComparison.OrdinalIgnoreCase))continue;
                var m=Regex.Match(p.MainWindowTitle,@"(?i)\bFPS\s*[:=]?\s*(\d+)");
                if(m.Success)fps=m.Groups[1].Value+" FPS";
            }catch(System.ComponentModel.Win32Exception){}catch(InvalidOperationException){}
        }
        screen.Text=display+"    /    "+fps;
    }
    protected override void WndProc(ref Message m){
        if(m.Msg==0x312&&m.WParam.ToInt32()==93){
            if(WindowState==FormWindowState.Minimized||!ContainsFocus){WindowState=FormWindowState.Normal;Activate();RefreshStats();}
            else WindowState=FormWindowState.Minimized;
        }
        base.WndProc(ref m);
    }
    public VideoB9(){
        Text="MU B9   •   Vídeo";StartPosition=FormStartPosition.CenterScreen;FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;
        Font=new Font("Segoe UI",10);BackColor=Color.FromArgb(15,24,37);ForeColor=Color.White;
        ClientSize=new Size(440,430);AutoScaleMode=AutoScaleMode.None;
        Line("MU B9   /   VÍDEO",16,34,16,Color.FromArgb(255,203,123));
        screen=Line("",58,28,11,Color.Aquamarine);
        Line("Resolução do jogo",96,23,10,Color.LightSteelBlue);
        size.DropDownStyle=ComboBoxStyle.DropDownList;size.Items.AddRange(modes);size.SetBounds(22,122,190,32);Controls.Add(size);
        window.Text="Modo janela";window.SetBounds(237,120,176,32);Controls.Add(window);
        string s=File.ReadAllText(cfg,raw);size.SelectedIndex=Read(s,"DevModeIndex",11)-1;window.Checked=Read(s,"WindowMode",1)==1;
        Btn("Salvar resolução",22,167,190,Save);
        Btn("GPU de alto desempenho",221,167,196,Gpu);
        Line("A GPU é uma preferência do Windows só para este jogo. Para rever, abra Sistema > Tela > Gráficos.",216,50,10,Color.LightSteelBlue);
        Btn("Iniciar MU B9",22,272,190,delegate{
            if(Process.GetProcessesByName("main").Length>0)throw new Exception("O jogo já está aberto.");
            Process.Start(new ProcessStartInfo(Path.Combine(dir,"1 - StartGame.exe")){WorkingDirectory=dir,UseShellExecute=true});
            WindowState=FormWindowState.Minimized;
        });
        Btn("Minimizar",221,272,196,delegate{WindowState=FormWindowState.Minimized;});
        status=Line("Alterações valem na próxima abertura do jogo.",321,53,10,Color.Aquamarine);
        var tip=Line("Ctrl + Shift + F9   •   Mostrar ou minimizar o painel",380,42,10,Color.LightSteelBlue);
        Shown+=delegate{registered=RegisterHotKey(Handle,93,0x4006,0x78);if(!registered)tip.Text="Use Alt + Tab para voltar ao painel.";RefreshStats();};
        FormClosed+=delegate{tick.Stop();if(registered)UnregisterHotKey(Handle,93);};
        tick.Interval=1500;tick.Tick+=delegate{if(WindowState!=FormWindowState.Minimized)RefreshStats();};tick.Start();
    }
    [STAThread] static int Main(string[] args){
        try {
            Application.EnableVisualStyles();
            if(args.Length==1&&args[0]=="--check"){
                string sample="DevModeIndex:3\nWindowMode:0\nID:\nLanguage:2\r\n";
                for(int i=1;i<=11;i++)if(Set(Set(sample,i,true),3,false)!=sample)return 2;
                using(var f=new VideoB9()){f.RefreshStats();return f.size.SelectedIndex<0?3:0;}
            }
            if(!File.Exists(Path.Combine(dir,"main.exe"))||!File.Exists(Path.Combine(dir,"1 - StartGame.exe")))throw new IOException("Extraia o painel na pasta do main.exe do MU B9.");
            Application.Run(new VideoB9());return 0;
        }catch(Exception e){if(args.Length==0)MessageBox.Show(e.Message,"MU B9");return 1;}
    }
}
