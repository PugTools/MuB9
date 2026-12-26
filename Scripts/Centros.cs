using System;
using System.Collections.Generic;
using System.Xml;

// Coordenadas de combate. O cabeçalho dos Terrain do pacote tem três bytes.
namespace B9 {
public sealed class Centros {
    readonly byte[] terreno;
    readonly bool[] acesso=new bool[65536], veto=new bool[65536], grupo=new bool[65536];
    readonly int[] ocupado=new int[65536];
    readonly int[] visitado=new int[65536], caminho=new int[65536];
    int seq;
    static int I(XmlNode n,string k){return int.Parse(n.Attributes[k].Value);}
    static bool Dentro(int x,int y){return x>=0 && y>=0 && x<256 && y<256;}
    static readonly int[] Passos={1,-1,256,-256};
    static bool Vizinho(int k,int v){return v>=0 && v<65536 && Math.Abs((k&255)-(v&255))<=1;}
    bool Livre(int k){return terreno[3+k]==0;}
    void Reservar(int x,int y,int xx,int yy,int margem,bool porta,Queue<int> fila){
        for(int j=Math.Max(0,y-margem);j<=Math.Min(255,yy+margem);j++)
        for(int i=Math.Max(0,x-margem);i<=Math.Min(255,xx+margem);i++){
            int k=i+j*256;
            if(!porta && margem==1)grupo[k]=true;
            else veto[k]=true;
            if(porta && i>=x && i<=xx && j>=y && j<=yy && !acesso[k] && terreno[3+k]<=1){
                acesso[k]=true;
                fila.Enqueue(k);
            }
        }
    }
    public Centros(byte[] att,XmlNodeList gates,XmlNodeList nodes){
        if(att.Length!=65539)throw new ArgumentException("Terreno desconhecido");
        terreno=att;
        var fila=new Queue<int>();
        foreach(XmlNode g in gates){
            int f=I(g,"Flag"),x=I(g,"X"),y=I(g,"Y");
            Reservar(x,y,Math.Max(x,I(g,"TX")),Math.Max(y,I(g,"TY")),4,f==0||f==2,fila);
        }
        while(fila.Count>0){
            int k=fila.Dequeue();
            foreach(int d in Passos){
                int v=k+d;
                if(!Vizinho(k,v)||acesso[v]||terreno[3+v]>1)continue;
                acesso[v]=true;fila.Enqueue(v);
            }
        }
        foreach(XmlNode n in nodes){
            if(n.Attributes["PositionX"]!=null){
                int x=I(n,"PositionX"),y=I(n,"PositionY");
                if(!Dentro(x,y))throw new ArgumentException("Centro fora do terreno");
                ocupado[x+256*y]++;
                if(n.ParentNode.Name!="MONSTER")Reservar(x,y,x,y,3,false,null);
            }else if(n.Attributes["BeginPosX"]!=null){
                int x=I(n,"BeginPosX"),y=I(n,"BeginPosY"),tx=I(n,"EndPosX"),ty=I(n,"EndPosY");
                Reservar(Math.Min(x,tx),Math.Min(y,ty),Math.Max(x,tx),Math.Max(y,ty),1,false,null);
            }else throw new ArgumentException("Grupo desconhecido");
        }
    }
    public int Area(int x,int y,int r){
        int a=0;
        for(int j=y-r;j<=y+r;j++)for(int i=x-r;i<=x+r;i++)
            if(Dentro(i,j)&&Livre(i+256*j))a++;
        return a;
    }
    // Retângulo dentro do sorteio original, com o ponto inicial incluído.
    // As duas convenções de limite (inclusivo e exclusivo) ficam em solo livre.
    public int[] Retangulo(int x,int y){
        int k=x+256*y;
        if(!acesso[k]||!Livre(k)||veto[k])return null;
        int area=Area(x,y,3);
        if(area>36||(area>32 && Area(x,y,1)==9))return null;
        int[] melhor=null;
        int nota=0;
        for(int a=x-3;a<=x;a++)for(int b=y-3;b<=y;b++)
        for(int c=x;c<=x+3;c++)for(int d=y;d<=y+3;d++){
            if(a<1||b<1||c>254||d>254||c-a<1||d-b<1)continue;
            int score=10*(c-a)*(d-b)-Math.Abs(a+c-2*x)-Math.Abs(b+d-2*y);
            if(score<=nota)continue;
            bool ok=true;
            for(int i=a;i<=c && ok;i++)for(int j=b;j<=d;j++){
                int v=i+j*256;
                if(!Livre(v)||!acesso[v]||veto[v]){ok=false;break;}
            }
            if(ok){melhor=new[]{a,b,c,d,area};nota=score;}
        }
        return melhor;
    }
    public int[] Sugerir(int x,int y,int alcance){
        int pos=x+256*y,antes=Area(x,y,3),miolo=Area(x,y,1);
        if(terreno[3+pos]!=0 && terreno[3+pos]!=4)return null;
        if(Livre(pos) && (!acesso[pos] || (antes>33 || (miolo==9 && antes>=29))))return null;
        // Em centro bloqueado, partir das casas livres mais próximas dentro do sorteio original.
        int limite=Math.Min(alcance,Livre(pos)?7:12);
        var fila=new Queue<int>();
        seq++;
        for(int r=0;r<=Math.Min(3,limite)&&fila.Count==0;r++){
            for(int j=y-r;j<=y+r;j++)for(int i=x-r;i<=x+r;i++){
                int k=i+256*j;
                if(!Dentro(i,j)||!acesso[k]||!Livre(k))continue;
                visitado[k]=seq;caminho[k]=Math.Abs(i-x)+Math.Abs(j-y);fila.Enqueue(k);
            }
        }
        int melhor=-1,nota=int.MinValue;
        ocupado[pos]--;
        while(fila.Count>0){
            int k=fila.Dequeue(),a=k&255,b=k>>8;
            if(caminho[k]<limite+2)foreach(int d in Passos){
                int v=k+d;
                if(!Vizinho(k,v)||visitado[v]==seq||!acesso[v]||!Livre(v)||
                    Math.Abs((v&255)-x)>limite||Math.Abs((v>>8)-y)>limite)continue;
                visitado[v]=seq;caminho[v]=caminho[k]+1;fila.Enqueue(v);
            }
            if(k==pos||veto[k]||(grupo[k]&&!grupo[pos])||a<3||b<3||a>252||b>252||ocupado[k]>0)continue;
            int centro=Area(a,b,1),livres=Area(a,b,3);
            if(Livre(pos) && (centro<9 || livres<antes+3))continue;
            if(!Livre(pos) && (centro<7 || livres<antes))continue;
            int viz=0;
            for(int j=b-3;j<=b+3;j++)for(int i=a-3;i<=a+3;i++){
                int dist=Math.Max(Math.Abs(a-i),Math.Abs(b-j));
                viz+=ocupado[i+256*j]*(dist<2?100:(dist==2?5:1));
            }
            if(viz>=100)continue;
            int valor=(grupo[k]?-30:0)+centro*70+Math.Min(45,livres)*6-caminho[k]*4-viz*3;
            if(valor>nota){nota=valor;melhor=k;}
        }
        if(melhor<0){ocupado[pos]++;return null;}
        ocupado[melhor]++;
        int nx=melhor&255,ny=melhor>>8;
        return new[]{nx,ny,antes,Area(nx,ny,3),miolo,Area(nx,ny,1),terreno[3+pos]};
    }
}
}
