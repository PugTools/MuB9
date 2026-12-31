using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;

// Somente para os dois ZIPs identificados abaixo. Copia os blocos compactados
// sem recomprimir o cliente nem carregar os 2 GB na memoria.
public static class B9Eclipse
{
    const string Original = "F46B438C05FAA91FA89F4A3DF7EFF1C481C1BD74392C1B1430C15B608513DFF2";
    const string Patch = "DDF405481572C1B2C3F583C3852962C8BDF572D4125FFB99BC868DCBB3B8A0BD";
    const string Final = "2CB41FC99F7AF804057E9C38A1145D48C2A3EEB88A93842443C5805EE2704877";

    static void Check(bool valid, string message)
    {
        if (!valid) throw new InvalidDataException(message);
    }
    static void Verify(Stream s, string expected)
    {
        s.Position = 0;
        using (var sha = SHA256.Create())
            Check(BitConverter.ToString(sha.ComputeHash(s)).Replace("-", "") == expected,
                  "SHA256 divergente. Esperado " + expected);
        s.Position = 0;
    }
    static void CopyToOffset(Stream src, Stream dst, long end, byte[] buf)
    {
        Check(end >= src.Position, "Ordem dos registros");
        while (src.Position < end)
        {
            int n = src.Read(buf, 0, (int)Math.Min(buf.Length, end - src.Position));
            if (n == 0) throw new EndOfStreamException();
            dst.Write(buf, 0, n);
        }
    }
    static void Offset(byte[] b, int p, long pos)
    {
        Buffer.BlockCopy(BitConverter.GetBytes(checked((uint)pos)), 0, b, p, 4);
    }
    static byte[] Header(BinaryReader r, string path)
    {
        var h = r.ReadBytes(30);
        Check(BitConverter.ToUInt32(h, 0) == 0x04034b50 &&
              (BitConverter.ToUInt16(h, 6) & 9) == 0 &&
              BitConverter.ToUInt16(h, 8) == 8 &&
              BitConverter.ToUInt16(h, 28) == 0, "Formato ZIP inesperado");
        var name = r.ReadBytes(BitConverter.ToUInt16(h, 26));
        Check(Encoding.ASCII.GetString(name).Replace('\\', '/') == path, "Entrada " + path);
        Array.Resize(ref h, 30 + name.Length);
        Buffer.BlockCopy(name, 0, h, 30, name.Length);
        return h;
    }
    public static string Build(string original, string patch, string output)
    {
        using (var a = new BinaryReader(File.OpenRead(original)))
        using (var b = new BinaryReader(File.OpenRead(patch)))
        {
            var src = a.BaseStream;
            Verify(b.BaseStream, Patch);
            Verify(src, Original);
            src.Position = src.Length - 22;
            var end = a.ReadBytes(22);
            Check(BitConverter.ToUInt32(end, 0) == 0x06054b50, "Fim do ZIP");
            long dir = BitConverter.ToUInt32(end, 16);
            src.Position = dir;
            var cd = a.ReadBytes((int)BitConverter.ToUInt32(end, 12));
            src.Position = 0;
            var buf = new byte[1024 * 1024];
            using (var dst = new FileStream(output, FileMode.CreateNew, FileAccess.ReadWrite, FileShare.None))
            {
                int count = 0, changed = 0;
                long shift = 0;
                for (int p = 0; p < cd.Length; count++)
                {
                    Check(BitConverter.ToUInt32(cd, p) == 0x02014b50, "Diretorio central");
                    long pos = BitConverter.ToUInt32(cd, p + 42);
                    Offset(cd, p + 42, pos + shift);
                    int len = BitConverter.ToUInt16(cd, p + 28);
                    string name = Encoding.ASCII.GetString(cd, p + 46, len).Replace('\\', '/');
                    string next = "Data/Interface/lo_back_s5_im0" + (changed + 1) + ".OZJ";
                    if (changed < 6 && name == "MU B9/" + next)
                    {
                        CopyToOffset(src, dst, pos, buf);
                        var old = Header(a, name);
                        var update = Header(b, next);
                        src.Position += BitConverter.ToUInt32(old, 18);
                        // Data, hora, CRC e tamanhos. Preserva o caminho do cliente.
                        Buffer.BlockCopy(update, 10, old, 10, 16);
                        Buffer.BlockCopy(update, 10, cd, p + 12, 16);
                        dst.Write(old, 0, old.Length);
                        CopyToOffset(b.BaseStream, dst, b.BaseStream.Position + BitConverter.ToUInt32(update, 18), buf);
                        shift = dst.Position - src.Position;
                        changed++;
                    }
                    p += 46 + len + BitConverter.ToUInt16(cd, p + 30) + BitConverter.ToUInt16(cd, p + 32);
                }
                Check(count == 35294 && changed == 6, "Contagem de entradas");
                CopyToOffset(src, dst, dir, buf);
                Offset(end, 16, dst.Position);
                dst.Write(cd, 0, cd.Length);
                dst.Write(end, 0, end.Length);
                Verify(dst, Final);
                return Final;
            }
        }
    }
}
