import asyncio

from src.sidecar.watcher import TranscriptWatcher


def test_clean_line_removes_ansi_sequences() -> None:
    watcher = TranscriptWatcher("unused.log")

    assert watcher.clean_line("\x1b[31merror\x1b[0m  ") == "error"


def test_is_noise_filters_transcript_metadata() -> None:
    watcher = TranscriptWatcher("unused.log")

    assert watcher.is_noise("Transcript started, output file is foo.log")
    assert watcher.is_noise("Process ID: 1234")
    assert not watcher.is_noise("Get-Process")


def test_check_for_updates_reads_only_new_lines(tmp_path) -> None:
    path = tmp_path / "session.log"
    path.write_text("Transcript started\nGet-Process\n", encoding="utf-8")
    watcher = TranscriptWatcher(str(path))

    first = asyncio.run(watcher.check_for_updates())
    second = asyncio.run(watcher.check_for_updates())

    path.write_text("Transcript started\nGet-Process\nGet-Service\n", encoding="utf-8")
    third = asyncio.run(watcher.check_for_updates())

    assert first == ["Get-Process"]
    assert second == []
    assert third == ["Get-Service"]
