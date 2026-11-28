# Security policy

- Use official Blender distributions and a standard Windows user account for Blender. Keep **Auto Run Python Scripts** and **Allow Online Access** off for project work.
- Review generated scripts before running them. Use OS isolation for potentially unsafe scripts and `.blend` files. Keep the isolation environment offline and give it access only to the files it needs.
- Keep credentials, SSH keys, personal files, and unrelated projects outside the execution environment. Use `work/` for local inputs and outputs. Only expose the specific input and output locations required by the job.
- Review remote scripts and obtain explicit approval for download or execution. Obtain explicit approval before exposing a service or port. Keep Blender automation free of telemetry.
- Verify isolation and file access before running potentially unsafe inputs. See the [security model](docs/security-model.md) for the Phase 2 checks.

Report security issues privately to the project maintainer. Share a minimal description and omit credentials, personal paths, and confidential input or output files. Keep reports with sensitive details out of public issues and pull requests.
