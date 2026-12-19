## Docker Build Optimizations (2026-07-11)

### General
- Expanded `.dockerignore` to exclude build artifacts and cache directories, reducing context size.

### `Dockerfile.jupyter`
- **Consolidated package installs**: Merged multiple `npm install` commands into a single `RUN` layer.
- **Improved cache utilization**: Introduced explicit cache mounts for `pip`, `uv`, and `npm` to preserve dependencies between builds.
- **Optimized Python dependency install**: Unified `torch`, `torchvision`, and `torchaudio` installation via `uv` with proper cache handling.
- **Merged global npm installs**: Combined all global `npm install` commands to reduce layer count and improve readability.

### `Dockerfile.hermes`
- **Removed duplicate `playwright install`**: Consolidated installation into a single step.
- **Enhanced cache structure**: Added cache mount for `/root/.cache/pip` to persist pip packages across builds.
- **Maintained cache mounts** for `npm`, `apt`, and temporary directories, preserving previous optimizations.

### `Dockerfile.openclaw`
- **Fixed file permissions**: Adjusted permissions on `/home/linuxbrew/.linuxbrew` to resolve Homebrew prefix warnings and enable proper cache mounting.
- **Added brew cache mount**: Introduced a cache mount for Homebrew’s `var/cache` directory to avoid repeated bottle downloads.
- **Improved pip cache usage**: Added a cache mount for pip packages during the configuration step.
- **Dropped build‑time network diagnostics**: Removed `openclaw doctor` from the build phase to eliminate unnecessary network calls.

### `.dockerignore`
- Expanded to exclude additional temporary files, IDE configuration, and version‑control metadata, further shrinking build context.

These changes collectively reduce Docker image build times, lower final image sizes, and improve cache friendliness while preserving all existing functionality.