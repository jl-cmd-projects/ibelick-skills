"""Validate the Claude Code and Codex plugin layout and approved skill set."""

from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLUGIN = ROOT / "plugins" / "ibelick-skills"
APPROVED_SKILLS = frozenset(
    {
        "extract-taste",
        "create-canvas",
        "device-frames",
        "baseline-ui",
    }
)


class PluginLayoutTest(unittest.TestCase):
    def test_claude_marketplace_manifest(self) -> None:
        market = json.loads((ROOT / ".claude-plugin" / "marketplace.json").read_text(encoding="utf-8"))
        self.assertEqual(market["name"], "ibelick-skills")
        self.assertTrue(market["owner"]["name"])
        self.assertEqual(len(market["plugins"]), 1)
        entry = market["plugins"][0]
        self.assertEqual(entry["name"], "ibelick-skills")
        self.assertEqual(entry["source"], "./plugins/ibelick-skills")
        self.assertTrue((ROOT / entry["source"]).is_dir())

    def test_codex_marketplace_manifest(self) -> None:
        market = json.loads((ROOT / ".agents" / "plugins" / "marketplace.json").read_text(encoding="utf-8"))
        self.assertEqual(market["name"], "ibelick-skills")
        self.assertEqual(len(market["plugins"]), 1)
        entry = market["plugins"][0]
        self.assertEqual(entry["name"], "ibelick-skills")
        self.assertEqual(entry["source"], {"source": "local", "path": "./plugins/ibelick-skills"})
        self.assertIn("CODEX", entry["policy"]["products"])

    def test_claude_plugin_manifest(self) -> None:
        manifest = json.loads((PLUGIN / ".claude-plugin" / "plugin.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["name"], "ibelick-skills")
        self.assertEqual(manifest["license"], "MIT")

    def test_codex_plugin_manifest(self) -> None:
        manifest = json.loads((PLUGIN / ".codex-plugin" / "plugin.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["name"], "ibelick-skills")
        self.assertEqual(manifest["skills"], "./skills/")
        self.assertTrue((PLUGIN / manifest["interface"]["composerIcon"]).is_file())
        self.assertTrue((PLUGIN / manifest["interface"]["logo"]).is_file())

    def test_only_approved_skills_are_shipped(self) -> None:
        skills_dir = PLUGIN / "skills"
        shipped = {entry.name for entry in skills_dir.iterdir() if entry.is_dir()}
        self.assertEqual(shipped, APPROVED_SKILLS)
        for skill_name in APPROVED_SKILLS:
            skill_md = skills_dir / skill_name / "SKILL.md"
            self.assertTrue(skill_md.is_file(), f"missing {skill_md}")
            text = skill_md.read_text(encoding="utf-8")
            match = re.search(r"^name:\s*(.+)$", text, re.MULTILINE)
            self.assertIsNotNone(match, f"missing name frontmatter in {skill_md}")
            assert match is not None
            self.assertEqual(match.group(1).strip().strip("'\""), skill_name)

    def test_upstream_license_is_preserved(self) -> None:
        root_license = (ROOT / "LICENSE").read_text(encoding="utf-8")
        plugin_license = (PLUGIN / "LICENSE").read_text(encoding="utf-8")
        self.assertIn("Julien Thibeaut", root_license)
        self.assertEqual(root_license, plugin_license)


if __name__ == "__main__":
    unittest.main()
