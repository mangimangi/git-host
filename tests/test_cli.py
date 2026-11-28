"""The command line: --version and --help."""

import git_host
from tests.conftest import ROOT


class TestVersion:
    def test_prints_the_version_file_next_to_the_script(self, capsys):
        assert git_host.main(["--version"]) == 0
        assert capsys.readouterr().out.strip() == \
            (ROOT / "VERSION").read_text().strip()

    def test_unknown_without_a_version_file(self, monkeypatch, tmp_path,
                                            capsys):
        monkeypatch.setattr(git_host, "HERE", tmp_path)
        assert git_host.main(["--version"]) == 0
        assert capsys.readouterr().out.strip() == "unknown"


class TestHelp:
    def test_help_exits_0_and_describes_the_tool(self, capsys):
        assert git_host.main(["--help"]) == 0
        out = capsys.readouterr().out
        assert out.startswith("usage: git-host")
        assert "--version" in out
        assert "exit codes:" in out

    def test_no_command_prints_help_to_stderr_and_exits_2(self, capsys):
        assert git_host.main([]) == 2
        assert capsys.readouterr().err.startswith("usage: git-host")

    def test_bad_option_exits_2(self, capsys):
        assert git_host.main(["--frobnicate"]) == 2
        assert "unrecognized arguments" in capsys.readouterr().err
