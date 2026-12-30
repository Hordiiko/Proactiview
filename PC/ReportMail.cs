using System.IO;
using System.Runtime.InteropServices;

namespace Proactiview;

internal static class ReportMail
{
    // Struktury z Windows SDK, um/MAPI.h. Okno jest modalne, więc po powrocie
    // klient zdążył przejąć załącznik i można usunąć jego lokalną kopię.
    private const uint MapiDialog = 0x8;
    private const uint MapiLogonUi = 0x1;
    private const uint MapiTo = 1;
    private const uint UserAbort = 1;

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    internal struct Recipient
    {
        public uint Reserved, RecipientClass;
        public string Name, Address;
        public uint EntryIdSize;
        public nint EntryId;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    internal struct Attachment
    {
        public uint Reserved, Flags, Position;
        public string Path, Name;
        public nint FileType;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    internal struct Message
    {
        public uint Reserved;
        public string Subject, Body;
        public nint MessageType, DateReceived, ConversationId;
        public uint Flags;
        public nint Originator;
        public uint RecipientCount;
        public nint Recipients;
        public uint AttachmentCount;
        public nint Attachments;
    }

    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    [DllImport("mapi32.dll", ExactSpelling = true)]
    private static extern uint MAPISendMailW(nuint session, nint owner, in Message message, uint flags, uint reserved);

    internal delegate uint Composer(nuint session, nint owner, in Message message, uint flags, uint reserved);

    internal enum Outcome { Completed, Cancelled, Failed }

    public static Outcome Compose(nint owner, string address, string subject, string body, string? path,
        Composer? composer = null)
    {
        using var recipient = new Native<Recipient>(new Recipient
        {
            RecipientClass = MapiTo, Name = address, Address = "SMTP:" + address
        });
        using var attachment = path is null ? null : new Native<Attachment>(new Attachment
        {
            Position = uint.MaxValue, Path = path, Name = Path.GetFileName(path)
        });
        var message = new Message
        {
            Subject = subject, Body = body,
            RecipientCount = 1, Recipients = recipient.Pointer,
            AttachmentCount = attachment is null ? 0u : 1u, Attachments = attachment?.Pointer ?? 0
        };
        // Brak tego znacznika oznaczałby wysłanie bez przeglądu przez użytkownika.
        var result = (composer ?? MAPISendMailW)(0, owner, in message, MapiDialog | MapiLogonUi, 0);
        return result switch
        {
            0 => Outcome.Completed,
            UserAbort => Outcome.Cancelled,
            _ => Outcome.Failed
        };
    }

    private sealed class Native<T> : IDisposable where T : struct
    {
        public nint Pointer { get; } = Marshal.AllocHGlobal(Marshal.SizeOf<T>());
        public Native(T value)
        {
            try { Marshal.StructureToPtr(value, Pointer, false); }
            catch { Marshal.FreeHGlobal(Pointer); throw; }
        }

        public void Dispose()
        {
            Marshal.DestroyStructure<T>(Pointer);
            Marshal.FreeHGlobal(Pointer);
        }
    }
}
