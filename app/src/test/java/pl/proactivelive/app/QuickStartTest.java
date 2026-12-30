package pl.proactivelive.app;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

import org.junit.Test;
import org.w3c.dom.Element;
import org.w3c.dom.NodeList;

import java.io.File;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

import javax.xml.parsers.DocumentBuilderFactory;

public final class QuickStartTest {
    private static final File RES = new File("src/main/res");

    private static Element root(File file) throws Exception {
        DocumentBuilderFactory factory = DocumentBuilderFactory.newInstance();
        factory.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
        return factory.newDocumentBuilder().parse(file).getDocumentElement();
    }

    private static Map<String, String> strings(File file) throws Exception {
        Map<String, String> values = new HashMap<>();
        NodeList nodes = root(file).getElementsByTagName("string");
        for (int i = 0; i < nodes.getLength(); i++) {
            Element entry = (Element) nodes.item(i);
            String name = entry.getAttribute("name");
            String text = entry.getTextContent();
            assertFalse(file + ": " + name, text.isBlank());
            assertNull(file + ": " + name, values.put(name, text));
        }
        return values;
    }

    @Test
    public void shortcutTargetsTheCurrentApplicationVariant() throws Exception {
        File res = BuildConfig.DEBUG ? new File("src/debug/res") : RES;
        Element intent = (Element) root(new File(res, "xml/shortcuts.xml")).getElementsByTagName("intent").item(0);
        assertEquals("android.intent.action.VIEW", intent.getAttribute("android:action"));
        assertEquals(ShortcutActivity.class.getName(), intent.getAttribute("android:targetClass"));
        // Android zapamiętuje odwołanie @string w targetPackage jako liczbę, a nie nazwę pakietu.
        assertEquals(BuildConfig.APPLICATION_ID, intent.getAttribute("android:targetPackage"));
    }

    @Test
    public void shortcutCanWaitForTheSystemToPrepareTheResult() throws Exception {
        NodeList activities = root(new File("src/main/AndroidManifest.xml")).getElementsByTagName("activity");
        for (int i = 0; i < activities.getLength(); i++) {
            Element activity = (Element) activities.item(i);
            if (!".ShortcutActivity".equals(activity.getAttribute("android:name"))) continue;
            assertFalse(activity.getAttribute("android:theme").endsWith("Theme.NoDisplay"));
            assertEquals("true", activity.getAttribute("android:noHistory"));
            return;
        }
        throw new AssertionError("Brak aktywności tworzenia skrótu");
    }

    @Test
    public void widgetHasOneLabelledButtonAndNeedsNoPolling() throws Exception {
        Element button = root(new File(RES, "layout/conversation_widget.xml"));
        assertEquals("Button", button.getTagName());
        assertEquals("@+id/widget_start", button.getAttribute("android:id"));
        assertEquals("@string/start_call", button.getAttribute("android:text"));
        assertFalse(button.hasAttribute("android:contentDescription"));
        for (String folder : new String[]{"xml", "xml-v31"}) {
            Element provider = root(new File(RES, folder + "/conversation_widget.xml"));
            assertEquals("@layout/conversation_widget", provider.getAttribute("android:initialLayout"));
            assertEquals("home_screen", provider.getAttribute("android:widgetCategory"));
            assertEquals("0", provider.getAttribute("android:updatePeriodMillis"));
        }
    }

    @Test
    public void polishButtonNamesDoNotRepeatTheRoleAnnouncedByTalkBack() throws Exception {
        Map<String, String> labels = strings(new File(RES, "values-pl/strings.xml"));
        labels.putAll(strings(new File(RES, "values-pl/quick_start.xml")));
        for (String key : new String[]{"start_call", "shortcut_pin", "widget_pin", "quick_tap", "settings",
                "start_without_history", "help_report_problem", "help_report_description", "help_report_mail",
                "help_report_include_logs", "cancel", "switch_to_front", "switch_to_back"}) {
            assertNotNull(key, labels.get(key));
            assertFalse(key, labels.get(key).toLowerCase(Locale.ROOT).contains("przycisk"));
            assertFalse(key, labels.get(key).toLowerCase(Locale.ROOT).contains("przełącznik"));
        }
        assertEquals("Przełącz na aparat przedni", labels.get("switch_to_front"));
        assertEquals("Przełącz na aparat tylny", labels.get("switch_to_back"));
        assertEquals("Rozmawiasz z TEST.", String.format(Locale.ROOT, labels.get("talking_to"), "TEST"));
    }

    @Test
    public void widgetOnlyAcceptsUpdatesFromTheSystemOrOurApp() throws Exception {
        NodeList receivers = root(new File("src/main/AndroidManifest.xml")).getElementsByTagName("receiver");
        for (int i = 0; i < receivers.getLength(); i++) {
            Element receiver = (Element) receivers.item(i);
            if (!".ConversationWidget".equals(receiver.getAttribute("android:name"))) continue;
            assertEquals("false", receiver.getAttribute("android:exported"));
            Element data = (Element) receiver.getElementsByTagName("meta-data").item(0);
            assertEquals("android.appwidget.provider", data.getAttribute("android:name"));
            assertEquals("@xml/conversation_widget", data.getAttribute("android:resource"));
            return;
        }
        throw new AssertionError("Brak odbiornika widżetu w manifeście");
    }

    @Test
    public void languagePickerMatchesAllTranslationsWithoutDuplicateAliases() throws Exception {
        Set<String> declared = new HashSet<>();
        NodeList locales = root(new File(RES, "xml/locales.xml")).getElementsByTagName("locale");
        for (int i = 0; i < locales.getLength(); i++) {
            String tag = ((Element) locales.item(i)).getAttribute("android:name");
            assertTrue(tag, declared.add(Locale.forLanguageTag(tag).toLanguageTag()));
        }
        File[] folders = RES.listFiles(dir -> dir.getName().startsWith("values")
                && new File(dir, "strings.xml").isFile());
        assertNotNull(folders);
        for (File folder : folders) {
            String tag = folder.getName().equals("values") ? "en" : folder.getName().substring("values-".length())
                    .replace("b+", "").replace('+', '-').replaceFirst("-r(?=[A-Z]{2}$)", "-");
            assertTrue(folder.toString(), declared.remove(Locale.forLanguageTag(tag).toLanguageTag()));
        }
        assertTrue(declared.toString(), declared.isEmpty());
    }

    @Test
    public void everyTranslationIncludesTheConversationAndAppNameInBothInstructions() throws Exception {
        File[] folders = RES.listFiles(dir -> dir.getName().startsWith("values")
                && new File(dir, "strings.xml").isFile());
        assertNotNull(folders);
        assertTrue(folders.length > 1);
        for (File folder : folders) {
            Map<String, String> labels = strings(new File(folder, "strings.xml"));
            for (String key : new String[]{"provider_action", "model_option"}) {
                String formatted = String.format(Locale.ROOT, labels.get(key), "FIRST", "SECOND");
                for (String value : new String[]{"FIRST", "SECOND"}) {
                    assertTrue(folder + ": " + key, formatted.contains(value));
                    assertEquals(formatted.indexOf(value), formatted.lastIndexOf(value));
                }
            }
            for (String key : new String[]{"call_connecting", "call_reconnecting", "report_sending"}) {
                assertFalse(folder + ": " + key, labels.get(key).contains("..."));
            }
            String template = labels.get("talking_to");
            assertNotNull(folder.toString(), template);
            String model = String.format(Locale.ROOT, template, "TEST_MODEL");
            assertTrue(folder.toString(), model.contains("TEST_MODEL"));
            assertEquals(model.indexOf("TEST_MODEL"), model.lastIndexOf("TEST_MODEL"));
            Map<String, String> values = strings(new File(folder, "quick_start.xml"));
            for (String key : new String[]{"quick_start", "widget_pin", "quick_tap"}) {
                assertNotNull(folder + ": " + key, values.get(key));
            }
            for (String key : new String[]{"widget_manual", "quick_tap_help"}) {
                String instruction = values.get(key);
                assertNotNull(folder + ": " + key, instruction);
                String result = String.format(Locale.ROOT, instruction, "TEST_CONVERSATION", "TEST_APP");
                assertTrue(folder + ": " + key, result.contains("TEST_APP"));
                assertTrue(folder + ": " + key, result.contains("TEST_CONVERSATION"));
                assertEquals(result.indexOf("TEST_CONVERSATION"), result.lastIndexOf("TEST_CONVERSATION"));
            }
        }
    }
}
