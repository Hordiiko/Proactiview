import re
import sys
from pathlib import Path


# Domyślne kodowanie CP1252 na Windows w GitHub Actions nie obsługuje wszystkich polskich liter.
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

ROOT = Path(__file__).resolve().parents[2]
errors = []


def require(text, marker, description):
    if marker not in text:
        errors.append(description)


android_path = ROOT / "app/src/main/java/pl/proactivelive/app/MainActivity.java"
android = android_path.read_text(encoding="utf-8")
for marker, description in (
    ("setContentDescription", "Android controls must expose content descriptions."),
    ("setNavigationContentDescription", "Android navigation must expose an accessible label."),
    ("setAccessibilityDelegate", "Android conversation controls must keep custom accessibility actions."),
    ("AccessibilityNodeInfo.AccessibilityAction", "Android custom actions must remain named for TalkBack."),
    ("reportError.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE)",
     "TalkBack powinien ogłaszać błędy wysyłania zgłoszeń odpowiedzi."),
    ("reportError.setText(R.string.report_error)", "Po błędzie zgłoszenia musi pojawić się komunikat."),
    ("error.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE)",
     "TalkBack powinien ogłaszać błędy formularza Zgłoś problem."),
):
    require(android, marker, description)

for editor in re.finditer(r"new\s+EditText\s*\(", android):
    line = android.count("\n", 0, editor.start()) + 1
    binding = re.search(r"(\w+)\s*=\s*$", android[android.rfind("\n", 0, editor.start()) + 1:editor.start()])
    if not binding:
        errors.append(f"MainActivity.java:{line} — nie można ustalić nazwy pola edycji.")
        continue
    name = binding.group(1)
    # Podpowiedź dla jednego pola nie może zaliczyć kontroli innego pola.
    body = android[editor.end():].split("\n    }", 1)[0]
    hint = re.search(rf"\b{name}\.setHint\s*\(", body)
    label = re.search(rf"\.setLabelFor\(\s*{name}\.getId\(\)\s*\)", body)
    delegate = re.search(rf"\b{name}\.setAccessibilityDelegate\((.*?)\n\s*}}\);", body, re.S)
    if not (hint or label or (delegate and ".setHintText(" in delegate.group(1))):
        errors.append(f"MainActivity.java:{line} — pole {name} nie ma dostępnej nazwy.")

key_editor = android.partition("private EditText addKeyEditor(")[2].partition("\n    }")[0]
require(key_editor, "info.setText(title)", "Wypełnione pole klucza API musi mieć nazwę dla TalkBacka.")
require(key_editor, "caption.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO)",
        "Podpis pola klucza API nie powinien powtarzać się osobno w TalkBacku.")

apple_path = ROOT / "Apple/Sources/App/RootView.swift"
apple = apple_path.read_text(encoding="utf-8")
for marker, description in (
    (".accessibilityLabel(", "Apple controls must expose explicit accessibility labels where needed."),
    (".accessibilityAction(named:", "Apple conversation rows must keep named VoiceOver actions."),
):
    require(apple, marker, description)

key_field = apple.partition("struct ProviderKeyField: View")[2].partition("\n}")[0]
require(key_field, ".accessibilityLabel(Text(title))", "VoiceOver musi otrzymać nazwę pola klucza API.")

if 'Menu(L("history.selected_menu"))' in apple:
    errors.append(
        "The selected-conversations toolbar control must not use a nested Menu that VoiceOver announces as button twice."
    )

windows_files = sorted((ROOT / "PC").glob("*.cs"))
windows = "\n".join(path.read_text(encoding="utf-8-sig") for path in windows_files)
for marker, description in (
    ("AutomationProperties.SetName", "Windows controls must expose automation names."),
    ("AutomationProperties.SetLiveSetting", "Windows status updates must remain live regions."),
    ("AutomationProperties.SetHeadingLevel", "Windows views must retain semantic heading levels."),
    ("AutomationProperties.SetAcceleratorKey", "Windows call controls must expose keyboard shortcuts."),
):
    require(windows, marker, description)

for path in windows_files:
    source = path.read_text(encoding="utf-8-sig")
    if re.search(r"new\s+(?:TextBox|ComboBox)\b", source) and "AutomationProperties.SetName" not in source:
        errors.append(f"{path.relative_to(ROOT)} creates an editable control without an automation name.")

if errors:
    print("Accessibility contract validation failed:")
    print("\n".join(f"- {error}" for error in errors))
    sys.exit(1)

print("Kontrola dostępności Androida, Apple i Windows zakończona pomyślnie.")
