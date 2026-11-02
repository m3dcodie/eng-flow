import pytest

from __PKG__.agent import DEFAULT_MODEL, build_options


def test_build_options_defaults(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("__ENV_PREFIX___MODEL", raising=False)
    options = build_options()
    assert options.model == DEFAULT_MODEL
    assert "Bash" not in options.allowed_tools
