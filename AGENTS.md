# Project instructions for agents

- Work in English and complete one development phase at a time. Use a separate conversation for each phase.
- Use official Blender builds, `bpy`, and Blender's bundled Python. Prefer native features and keep Blender-specific code separate from Windows launchers.
- Keep scripts modular and review generated code before execution. Use OS isolation for potentially unsafe code and restrict network access for Blender automation. Run Blender as a standard user.
- Get explicit approval before downloading or executing remote scripts, exposing services or ports, or publishing or pushing to GitHub. Review remote scripts before requesting approval to execute them.
- Keep credentials, SSH keys, and unrelated projects outside the scope of automation. Keep credentials and confidential information out of documentation and Git.
- Propose any external dependency with its purpose, official source, license, security implications, and alternatives. Leave installation to an explicit user decision. The initial design uses project-authored skills and local Blender tooling, with third-party Blender MCP servers, add-ons, and external 3D generation deferred. Keep automation telemetry-free.
- Explain PowerShell commands before asking the user to run them. Verify reported results before marking a step complete and record assumptions separately from verified facts.
- Close each phase by updating [development status](docs/development-status.md), recording decisions and open issues, preparing a local commit, and writing a handoff for the next conversation.

In plan mode, analyze without running project code. In development mode, create and review code. In execution mode, run approved code within the configured security boundary. In learning mode, explain Blender concepts and how to reproduce results manually.
