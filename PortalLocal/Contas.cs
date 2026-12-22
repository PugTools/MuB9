using System;
using System.Data;
using System.Data.SqlClient;
using System.IO;

public static class Contas
{
    private const string Conexao =
        "Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;" +
        "Connect Timeout=4;Enlist=False;Application Name=MUDevs Portal Local";

    private const string VerificarDestino = @"
        SELECT CASE WHEN DB_NAME() = N'MuOnline'
          AND SERVERPROPERTY('InstanceName') IS NULL
          AND CONVERT(nvarchar(40), CONNECTIONPROPERTY('net_transport')) = N'Shared memory'
          AND OBJECT_ID(N'dbo.MEMB_INFO', N'U') IS NOT NULL
          AND HAS_PERMS_BY_NAME(N'dbo.MEMB_INFO', N'OBJECT', N'SELECT') = 1
          AND HAS_PERMS_BY_NAME(N'dbo.MEMB_INFO', N'OBJECT', N'INSERT') = 1
          AND COL_LENGTH(N'dbo.MEMB_INFO', N'memb___id') = 10
          AND COL_LENGTH(N'dbo.MEMB_INFO', N'memb__pwd') = 10
          AND COL_LENGTH(N'dbo.MEMB_INFO', N'memb_name') = 10
          AND COL_LENGTH(N'dbo.MEMB_INFO', N'sno__numb') = 18
          AND COL_LENGTH(N'dbo.MEMB_INFO', N'bloc_code') = 1
          AND COL_LENGTH(N'dbo.MEMB_INFO', N'ctl1_code') = 1
        THEN 1 ELSE 0 END;";

    // A chave primaria e memb_guid. A comparacao usa a collation do login no banco.
    private const string VerificarLogin = @"
        SELECT CASE WHEN EXISTS (
            SELECT 1 FROM dbo.MEMB_INFO WITH (UPDLOCK, HOLDLOCK)
            WHERE memb___id = @login
        ) THEN 1 ELSE 0 END;";

    // A conta comum usa os padroes do pacote para AccountLevel e AccountExpireDate.
    private const string InserirConta = @"
        INSERT INTO dbo.MEMB_INFO
            (memb___id, memb__pwd, memb_name, sno__numb, bloc_code, ctl1_code)
        VALUES (@login, @senha, @login, @codigo, '0', '0');
        SELECT @@ROWCOUNT AS Inseridos;";

    private static bool ConfiguracaoCompativel()
    {
        string pasta = AppDomain.CurrentDomain.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        string raiz = Directory.GetParent(pasta).FullName;
        string ini = Path.Combine(raiz, "Server season 20.2-3", "JoinServer", "JoinServer.ini");
        bool secao = false, modo = false, dsn = false;
        foreach (string linha in File.ReadLines(ini))
        {
            string texto = linha.Trim();
            if (texto.StartsWith("[", StringComparison.Ordinal))
            {
                secao = texto.Equals("[JoinServerInfo]", StringComparison.OrdinalIgnoreCase);
                continue;
            }
            if (!secao || texto.StartsWith(";", StringComparison.Ordinal)) continue;
            int pos = texto.IndexOf('=');
            if (pos < 1) continue;
            string chave = texto.Substring(0, pos).Trim();
            string valor = texto.Substring(pos + 1).Trim();
            if (chave.Equals("MD5Encryption", StringComparison.OrdinalIgnoreCase))
            {
                if (modo || valor != "0") return false;
                modo = true;
            }
            if (chave.Equals("JoinServerODBC", StringComparison.OrdinalIgnoreCase))
            {
                if (dsn || !valor.Equals("MuOnline", StringComparison.OrdinalIgnoreCase)) return false;
                dsn = true;
            }
        }
        return modo && dsn;
    }

    private static SqlConnection Abrir()
    {
        if (!ConfiguracaoCompativel()) throw new InvalidOperationException();
        var banco = new SqlConnection(Conexao);
        try
        {
            banco.Open();
            using (var consulta = new SqlCommand(VerificarDestino, banco))
            {
                consulta.CommandTimeout = 5;
                if ((int)consulta.ExecuteScalar() != 1) throw new InvalidOperationException();
            }
            return banco;
        }
        catch
        {
            banco.Dispose();
            throw;
        }
    }

    public static bool Disponivel()
    {
        try
        {
            using (var banco = Abrir()) { return true; }
        }
        catch { return false; }
    }

    public static bool TemConta()
    {
        const string sql = "SELECT CASE WHEN EXISTS (SELECT 1 FROM dbo.MEMB_INFO) THEN 1 ELSE 0 END;";
        try
        {
            using (var banco = Abrir())
            using (var consulta = new SqlCommand(sql, banco))
            {
                consulta.CommandTimeout = 5;
                return (int)consulta.ExecuteScalar() == 1;
            }
        }
        catch { return false; }
    }

    private static bool Valido(string valor, int minimo, int maximo, bool soDigitos)
    {
        if (valor == null || valor.Length < minimo || valor.Length > maximo) return false;
        foreach (char c in valor)
        {
            if (c >= '0' && c <= '9') continue;
            if (!soDigitos && ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z'))) continue;
            return false;
        }
        return true;
    }

    public static string Registrar(string login, string senha, string codigo)
    {
        if (!Valido(login, 4, 10, false) || !Valido(senha, 6, 10, false) ||
            !Valido(codigo, 7, 7, true)) return "invalido";
        try
        {
            using (var banco = Abrir())
            using (var transacao = banco.BeginTransaction(IsolationLevel.Serializable))
            {
                using (var consulta = new SqlCommand(VerificarLogin, banco, transacao))
                {
                    consulta.CommandTimeout = 5;
                    consulta.Parameters.Add("@login", SqlDbType.VarChar, 10).Value = login;
                    if ((int)consulta.ExecuteScalar() == 1)
                    {
                        transacao.Rollback();
                        return "duplicado";
                    }
                }
                using (var comando = new SqlCommand(InserirConta, banco, transacao))
                {
                    comando.CommandTimeout = 5;
                    comando.Parameters.Add("@login", SqlDbType.VarChar, 10).Value = login;
                    comando.Parameters.Add("@senha", SqlDbType.VarChar, 10).Value = senha;
                    comando.Parameters.Add("@codigo", SqlDbType.Char, 18).Value = codigo;
                    if ((int)comando.ExecuteScalar() != 1) throw new InvalidOperationException();
                }
                transacao.Commit();
                return "ok";
            }
        }
        catch { return "indisponivel"; }
    }
}
