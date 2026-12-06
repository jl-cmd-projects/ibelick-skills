# ibelick-skills

Curated Claude Code and Codex plugin auto-synced nightly from [ibelick/skills](https://github.com/ibelick/skills) by Julien Thibeaut.

## Included skills

This marketplace ships four approved skills from upstream `ibelick/skills`:

- `extract-taste` — Turn a site, image, video, or app into a live canvas of its taste in real code.
- `create-canvas` — Build a freeform canvas to explore, compare, and iterate on ideas.
- `device-frames` — Frame screenshots, videos, and live mockups in device hardware.
- `baseline-ui` — Clean up spacing, hierarchy, typography, and layout.

## Install

### Claude Code

```bash
claude plugin marketplace add jl-cmd-projects/ibelick-skills
claude plugin install ibelick-skills@ibelick-skills
```

### Codex

```bash
codex plugin marketplace add jl-cmd-projects/ibelick-skills
codex plugin add ibelick-skills@ibelick-skills
```

## Nightly sync

`.github/workflows/upstream-sync.yml` runs nightly and via `workflow_dispatch`. It fetches `ibelick/skills@main`, copies `LICENSE` and the four approved skill folders into `plugins/ibelick-skills/skills/`, preserves this repository's plugin manifests and workflow files, validates the built tree with `.github/upstream-sync/sync-ibelick.test.sh` and `tests/test_plugin_layout.py`, and pushes a commit when any approved skill or license file changes.

## Attribution and License

All skills and the [MIT License](LICENSE) are authored by [Julien Thibeaut](https://github.com/ibelick) in [ibelick/skills](https://github.com/ibelick/skills).
