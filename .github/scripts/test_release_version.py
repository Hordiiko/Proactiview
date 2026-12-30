import unittest
from unittest.mock import patch

import release_version as versions


class ReleaseVersionTests(unittest.TestCase):
    def test_only_approved_version_and_exact_build(self):
        for tag in ("v5.3.4.5", None):
            versions.validate_request("5.3.4", 5, tag, "5.3.4")
        for tag in ("v5.3.5", "v5.3.4.1", "v5.3.4.0", "v5.3.4.65535", "v5.3.4.5-test", "v5.3"):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                versions.validate_request("5.3.4", 5, tag, "")
        with self.assertRaises(ValueError):
            versions.validate_request("5.3.4", 5, None, "1.0.0")

    def test_first_build_of_new_version(self):
        versions.check_start("6.0.0", 1)
        versions.validate_request("6.0.0", 1, "v6.0.0", "")
        versions.validate_request("6.0.0", 2, "v6.0.0.2", "")
        with self.assertRaises(ValueError):
            versions.check_start("6.0.0", 5)

    def test_check_start_uses_first_commit_not_current_build(self):
        for initial in (1, 5):
            first = f"def proactiviewReleaseBuild = (value ?: '{initial}').toInteger()"
            with patch.object(versions.subprocess, "check_output",
                              side_effect=["false", "abc", "6.0.0", first]):
                if initial == 1:
                    versions.check_approval_history("6.0.0")
                else:
                    with self.assertRaises(ValueError):
                        versions.check_approval_history("6.0.0")

    def test_each_platform_must_match(self):
        version, build = versions.check_sources()
        self.assertGreater(build, 0)
        read = versions.Path.read_text
        for path in (versions.APPROVAL, "app/build.gradle", "Apple/project.yml", "PC/Installer.iss"):
            def edited(file, **kwargs):
                text = read(file, **kwargs)
                return text.replace(version, "999.0.0") if file == versions.ROOT / path else text
            with self.subTest(path=path), patch.object(versions.Path, "read_text", edited):
                with self.assertRaises(ValueError):
                    versions.check_sources()
        with patch.object(versions.ET, "parse") as windows:
            windows.return_value.findtext.return_value = f"{version}.{build + 1}"
            with self.assertRaises(ValueError):
                versions.check_sources()


if __name__ == "__main__":
    unittest.main()
