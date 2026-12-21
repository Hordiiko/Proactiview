using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Documents;
using Microsoft.Win32;

namespace Proactiview;

internal sealed partial class MainWindow
{
    private void ShowWelcome(bool startAfterSave = false)
    {
        var content = Column();
        var title = strings["welcome_title"];
        var description = strings["welcome_description"];
        var heading = Heading(title);
        heading.Focusable = true;
        heading.Inlines.Add(new LineBreak());
        heading.Inlines.Add(new Run(description) { FontSize = 16, FontWeight = FontWeights.Normal });
        AutomationProperties.SetName(heading, $"{title}. {description}");
        content.Children.Add(heading);
        var provider = ProviderPicker();
        content.Children.Add(FieldLabel(strings["live_model"], provider));
        content.Children.Add(provider);
        var originalOpenAiKey = settings.KeyFor(true);
        var gemini = AddProviderKey(content, false, settings.ApiKey);
        var openAi = AddProviderKey(content, true, originalOpenAiKey);
        var save = Button("save", () =>
        {
            var useOpenAi = (string)provider.SelectedValue == OpenAiLiveProtocol.Provider;
            var geminiKey = NormalizeKey(gemini.Text);
            var openAiKey = NormalizeKey(openAi.Text);
            var primary = useOpenAi ? openAiKey : geminiKey;
            if (primary.Length == 0 || !IsKeyFormat(geminiKey) || !IsKeyFormat(openAiKey))
            {
                var invalidOpenAi = primary.Length == 0 ? useOpenAi : IsKeyFormat(geminiKey);
                SetStatus(strings.ForProvider(primary.Length == 0 ? "key_missing" : "key_invalid", invalidOpenAi));
                (invalidOpenAi ? openAi : gemini).Focus();
                return;
            }
            var draft = settings with
            {
                ApiKey = geminiKey,
                WindowsLiveProvider = useOpenAi ? OpenAiLiveProtocol.Provider : null,
                WelcomeCompleted = true
            };
            if (!SaveCredentials(draft, openAiKey, originalOpenAiKey)) return;
            ShowHome();
            if (startAfterSave) StartConversation();
        });
        var actions = new WrapPanel();
        actions.Children.Add(save);
        content.Children.Add(actions);
        AddBackupActions(content, welcome: true);
        Display(Scroll(content), startAfterSave ? provider : heading, null);

    }

    private void AddBackupActions(StackPanel content, bool welcome)
    {
        if (!welcome)
        {
            content.Children.Add(Heading(strings["backup_heading"], false));
            content.Children.Add(new TextBlock { Text = strings["backup_notice"], TextWrapping = TextWrapping.Wrap });
        }
        content.Children.Add(Button("backup_import", () => _ = TransferBackupAsync(export: false, welcome)));
        if (welcome) return;

        var includeKey = new CheckBox
        {
            Content = strings["backup_include_api_key"], IsChecked = true, MinHeight = 32,
            VerticalContentAlignment = VerticalAlignment.Center
        };
        AutomationProperties.SetName(includeKey, (string)includeKey.Content);
        content.Children.Add(includeKey);
        var export = Button("backup_export", () =>
            _ = TransferBackupAsync(export: true, welcome: false, includeApiKey: includeKey.IsChecked == true));
        content.Children.Add(export);
    }

    private async Task TransferBackupAsync(bool export, bool welcome, bool includeApiKey = true)
    {
        if (transferringBackup) return;
        const string filter = "Proactiview (*.json)|*.json";
        FileDialog picker = export
            ? new SaveFileDialog { Filter = filter, DefaultExt = ".json", FileName = "Proactiview-backup.json" }
            : new OpenFileDialog { Filter = filter };
        picker.Title = strings[export ? "backup_export" : "backup_import"];
        transferringBackup = true;
        try
        {
            if (picker.ShowDialog(this) != true) return;
            if (!export && confirmSettingsExit?.Invoke() == false) return;
            IsEnabled = false;
            if (export)
            {
                await Task.Run(() => store.Export(picker.FileName, includeApiKey));
                Announce("backup_exported");
            }
            else
            {
                settings = await Task.Run(() => store.Import(picker.FileName));
                strings = new Strings(settings.Language);
                if (welcome) ShowInitialPage();
                else ShowSettings();
                Announce("backup_imported");
            }
        }
        catch (Exception ex) when (LocalStore.IsStorageError(ex) || ex is ArgumentException)
        {
            Announce(export ? "backup_export_error" : "backup_import_error");
        }
        finally
        {
            IsEnabled = true;
            transferringBackup = false;
        }
    }
}
