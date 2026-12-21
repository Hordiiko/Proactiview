using System.Security.Cryptography;
using System.Text;

namespace Proactiview;

internal static class OpenAiCredential
{
    public static string Read(string? value)
    {
        if (value is null) return "";
        try
        {
            var clear = ProtectedData.Unprotect(Convert.FromBase64String(value), null, DataProtectionScope.CurrentUser);
            try { return Encoding.UTF8.GetString(clear); }
            finally { CryptographicOperations.ZeroMemory(clear); }
        }
        catch (Exception ex) when (ex is FormatException or CryptographicException) { return ""; }
    }

    public static string? Protect(string value)
    {
        if (value.Length == 0) return null;
        var clear = Encoding.UTF8.GetBytes(value);
        try { return Convert.ToBase64String(ProtectedData.Protect(clear, null, DataProtectionScope.CurrentUser)); }
        finally { CryptographicOperations.ZeroMemory(clear); }
    }
}
