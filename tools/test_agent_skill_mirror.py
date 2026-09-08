"""Exercise mirror generation through its public command, without touching real skills."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("sync_agent_skills.py")


class SkillMirrorTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="agent_skill_mirror_")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.source = self.root / "canonical"
        self.mirror = self.root / "generated"
        self.source.mkdir()
        self.put(self.source, "example/SKILL.md", b"---\nname: example\ndescription: Fixture\n---\nUse 97 frames.\n")
        self.put(self.source, "example/references/contract.md", b"Keep the current owner.\n")
        self.put(self.source, "example/agents/openai.yaml", b"interface:\n  display_name: Example\n")
        self.put(self.source, "example/scripts/helper.py", b"if True:\n    print('ok')\n")
        self.put(self.source, "example/assets/sample.bin", bytes(range(256)))

    @staticmethod
    def put(root, relative, data):
        path = root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def run_command(self, *arguments, source=None, mirror=None):
        return subprocess.run(
            [sys.executable, "-B", str(SCRIPT), "--source-root", str(source or self.source),
             "--mirror-root", str(mirror or self.mirror), *arguments],
            capture_output=True, text=True, encoding="utf-8", timeout=20,
        )

    def generate(self):
        result = self.run_command("--write")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_missing_mirror_fails_without_writing(self):
        result = self.run_command("--check")
        self.assertEqual(result.returncode, 1)
        self.assertFalse(self.mirror.exists())

    def test_generates_entrypoint_metadata_reference_script_and_binary(self):
        self.generate()
        for original in self.source.rglob("*"):
            if original.is_file():
                self.assertEqual(original.read_bytes(), (self.mirror / original.relative_to(self.source)).read_bytes())
        self.assertEqual(self.run_command("--check").returncode, 0)

    def test_bom_and_line_endings_are_equivalent(self):
        self.generate()
        path = self.mirror / "example/SKILL.md"
        path.write_bytes(b"\xef\xbb\xbf" + path.read_bytes().replace(b"\n", b"\r\n"))
        self.assertEqual(self.run_command("--check").returncode, 0)

    def test_old_instruction_is_rejected_and_regeneration_repairs_it(self):
        self.generate()
        path = self.mirror / "example/SKILL.md"
        path.write_bytes(path.read_bytes().replace(b"97", b"49"))
        self.assertEqual(self.run_command("--check").returncode, 1)
        self.generate()
        self.assertEqual(self.run_command("--check").returncode, 0)
        self.assertIn(b"97", path.read_bytes())

    def test_reference_and_metadata_drift_are_rejected(self):
        self.generate()
        for relative in ["example/references/contract.md", "example/agents/openai.yaml"]:
            with self.subTest(relative=relative):
                path = self.mirror / relative
                path.write_bytes(b"Different contract\n")
                self.assertEqual(self.run_command("--check").returncode, 1)
                self.generate()

    def test_script_indentation_and_binary_bytes_are_not_normalized_away(self):
        self.generate()
        for relative, data in [
            ("example/scripts/helper.py", b"if True:\nprint('ok')\n"),
            ("example/assets/sample.bin", b"\xef\xbb\xbf" + bytes(range(256))),
        ]:
            with self.subTest(relative=relative):
                self.put(self.mirror, relative, data)
                self.assertEqual(self.run_command("--check").returncode, 1)
                self.generate()

    def test_extra_file_blocks_write_without_deleting_or_updating(self):
        self.generate()
        self.put(self.mirror, "example/local.md", b"unreviewed work")
        before = {p: p.read_bytes() for p in self.mirror.rglob("*") if p.is_file()}
        self.put(self.source, "example/new.md", b"new canonical reference")
        self.assertEqual(self.run_command("--write").returncode, 1)
        self.assertEqual(before, {p: p.read_bytes() for p in self.mirror.rglob("*") if p.is_file()})

    def test_python_cache_is_not_copied_or_reported_as_drift(self):
        self.put(self.source, "example/__pycache__/helper.pyc", b"cache")
        self.generate()
        self.assertFalse((self.mirror / "example/__pycache__").exists())
        self.put(self.mirror, "example/__pycache__/helper.pyc", b"local cache")
        self.assertEqual(self.run_command("--check").returncode, 0)

    def test_empty_source_and_overlapping_roots_fail(self):
        empty = self.root / "empty"
        empty.mkdir()
        self.assertEqual(self.run_command("--write", source=empty).returncode, 2)
        self.assertEqual(self.run_command("--write", mirror=self.source).returncode, 2)
        self.assertEqual(self.run_command("--write", mirror=self.source / "nested").returncode, 2)

    def test_unchanged_write_preserves_modification_times(self):
        self.generate()
        before = {p: p.stat().st_mtime_ns for p in self.mirror.rglob("*") if p.is_file()}
        self.generate()
        self.assertEqual(before, {p: p.stat().st_mtime_ns for p in before})


if __name__ == "__main__":
    unittest.main()
