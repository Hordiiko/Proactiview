using System.Globalization;
using System.Xml.Linq;

namespace Proactiview;

internal sealed class Strings
{
    public static readonly string[] Languages =
        [
            "af", "ak", "am", "ar", "as", "az", "be", "bg", "bn", "bs", "ca", "ceb", "cs", "cy", "da", "de",
            "el", "en", "es", "et", "eu", "fa", "fi", "fil", "fo", "fr", "fy", "ga", "gl", "gu", "ha", "he",
            "hi", "hr", "hu", "hy", "id", "is", "it", "ja", "ka", "kk", "km", "kn", "ko", "ku", "lt", "lv",
            "mi", "mk", "ml", "mn", "mr", "ms", "mt", "my", "nb", "ne", "nl", "om", "or", "pa", "pl", "ps",
            "pt", "pt-PT", "qu", "rm", "ro", "ru", "rw", "sd", "si", "sk", "sl", "so", "sq", "sr", "st",
            "sv", "sw", "ta", "te", "tg", "th", "tk", "tn", "tr", "uk", "ur", "uz", "vi", "wo", "yo",
            "zh-Hans", "zh-Hant"
        ];

    private readonly Dictionary<string, string> english = Read("en");
    private readonly Dictionary<string, string> current;
    public string Language { get; }
    public CultureInfo Culture { get; }

    public Strings(string? language)
    {
        var culture = CultureInfo.CurrentUICulture;
        var suggested = culture.TwoLetterISOLanguageName == "zh"
            ? culture.Name.StartsWith("zh-Hant", StringComparison.OrdinalIgnoreCase) || culture.Name is "zh-TW" or "zh-HK" or "zh-MO"
                ? "zh-Hant" : "zh-Hans"
            : NormalizeLanguage(culture.Name) ?? NormalizeLanguage(culture.TwoLetterISOLanguageName);
        Language = NormalizeLanguage(language) ?? suggested ?? "en";
        Culture = LanguageCulture(Language);
        current = Language == "en" ? english : Read(Language);
    }

    public static string? NormalizeLanguage(string? language) => language switch
    {
        "pt-BR" => "pt",
        "no" => "nb",
        "in" => "id",
        "iw" => "he",
        "en-US" or "en-GB" or "en-AU" or "en-IN" or "en-NG" or "en-SG" => "en",
        _ => Languages.Contains(language) ? language : null
    };

    public static CultureInfo LanguageCulture(string language) =>
        CultureInfo.GetCultureInfo(language == "pt" ? "pt-BR" : language);

    public string this[string key] => current.GetValueOrDefault(key) ?? english.GetValueOrDefault(key) ?? key;

    public string Format(string key, params object?[] values) => string.Format(Culture, this[key], values);

    public string ForProvider(string key, bool openAi)
    {
        return key == "key_field" ? this[key] + (openAi ? " (OpenAI)" : " (Gemini)") : this[key];
    }

    private static Dictionary<string, string> Read(string language)
    {
        using var stream = typeof(Strings).Assembly.GetManifestResourceStream($"Proactiview.Resources.{language}.xml")
            ?? throw new InvalidOperationException($"Missing language resource {language}.");
        return XDocument.Load(stream).Root!.Elements("string")
            .ToDictionary(item => (string)item.Attribute("name")!, item => item.Value);
    }
}
