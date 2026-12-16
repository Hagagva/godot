# Godot AI Assistant

This repository already provides GitHub Actions workflows for Android builds
(`.github/workflows/android_builds.yml`) and Web export templates
(`.github/workflows/web_builds.yml`). Run those workflows with
`workflow_dispatch` to build the existing targets; this add-on does not replace
them or make the Godot editor run in a browser.

## Editor add-on

Open `misc/ai_assistant` as a Godot project to try the add-on. To use it in
another project, copy `addons/godot_ai_assistant` into that project's
`addons/` directory, open the project in the editor, and enable
**Godot AI Assistant** in **Project > Project Settings > Plugins**.

The dock supports GitHub Models, OpenAI, and Gemini. Select a provider and paste
its API key into the masked **API key** field in the dock. The key stays in
memory only and is cleared when Godot closes. Alternatively, set the
corresponding environment variable before starting Godot:

| Provider | Environment variable |
| --- | --- |
| GitHub Models | `GODOT_AI_GITHUB_MODELS_API_KEY` |
| OpenAI | `GODOT_AI_OPENAI_API_KEY` |
| Gemini | `GODOT_AI_GEMINI_API_KEY` |

Model names are editable in the dock. The assistant sends the prompt only by
default. It sends selected script text only when **Include selected script
text** is enabled; it never applies generated code to the project. API keys are
not saved in project or editor settings.

## AI pull request review

The `AI pull request review` workflow runs on pull requests created in the same
repository and updates a single AI review comment. It intentionally skips
pull requests from forks so repository secrets are never exposed to untrusted
pull request code. By default it uses GitHub Models with `openai/gpt-4.1-mini`.
Set these repository variables to select a different provider or model:

| Variable | Values |
| --- | --- |
| `AI_PROVIDER` | `github_models`, `openai`, or `gemini` |
| `AI_MODEL` | A model available to the selected provider |

For OpenAI or Gemini, add the matching repository secret. GitHub Models uses
the workflow's `GITHUB_TOKEN` with `models: read` permission:

| Provider | Secret |
| --- | --- |
| OpenAI | `OPENAI_API_KEY` |
| Gemini | `GEMINI_API_KEY` |

The workflow requests only read access to repository contents and model
inference, plus permission to comment on pull requests. Review diffs are sent
to the configured provider. AI output is advisory and must be checked by a
human.
