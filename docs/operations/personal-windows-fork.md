# Personal Windows Fork

This fork is owned by `user-416`. It keeps the official repository as `upstream`, develops custom
features on separate branches, and builds Windows packages without using the official npm, relay,
signing, or deployment credentials.

## Clone and configure

Use PowerShell on Windows 11 x64:

```powershell
New-Item -ItemType Directory -Path C:\src -Force
git clone https://github.com/user-416/t3code.git C:\src\t3code-personal
Set-Location C:\src\t3code-personal
git remote add upstream https://github.com/pingdotgg/t3code.git
git config --local core.autocrlf false
git config --local core.longpaths true
```

The repository currently requires the Node version in `package.json`, Vite+, pnpm through Vite+,
Visual Studio Build Tools with Desktop development with C++, the Windows SDK, Spectre-mitigated
MSVC libraries, and Rust's `x86_64-pc-windows-msvc` target.

Install Vite+ from its official bootstrap script:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
irm https://vite.plus/ps1 | iex
```

Install Visual Studio Build Tools through Visual Studio Installer. The Spectre component ID used by
the release workflow is `Microsoft.VisualStudio.Component.VC.Runtimes.x86.x64.Spectre` (the VS 2022
catalog has no `VC.Tools.x86.x64.Spectre` id; the installer silently ignores unknown ids).

Install Rust, then run the repository bootstrap:

```powershell
winget install --id Rustlang.Rustup -e
rustup target add x86_64-pc-windows-msvc
.\scripts\setup-personal-windows.ps1
```

## Develop and build

Launch an isolated desktop development instance:

```powershell
.\scripts\setup-personal-windows.ps1 -Mode Dev -DevInstance personal-windows
```

The development runner stores state in the checkout's gitignored `.t3` directory. It does not use
the normal packaged application's writable state.

Create an unsigned local NSIS package:

```powershell
.\scripts\setup-personal-windows.ps1 -Mode Build
Get-ChildItem .\release
```

The local package omits the Linux `node-pty` binary needed by the packaged WSL backend. Use the
**Personal Windows Desktop** GitHub workflow for a package that includes it.

## Sync custom work with upstream

Keep `main` free of personal commits:

```powershell
git fetch upstream --prune --tags
git switch main
git merge --ff-only upstream/main
git push origin main
git switch <personal-branch>
git rebase main
git push --force-with-lease
```

Only use `--force-with-lease` on a personal feature branch. Never force-push `main`.

## Personal releases and limitations

Run **Personal Windows Desktop** from the fork's Actions page. Enter a SemVer such as
`0.1.0-personal.1`. Leave **publish** disabled for the first build. The workflow always creates a
downloadable Actions artifact; enabling **publish** also creates a GitHub Release containing the
installer, updater manifest, and blockmap.

The packaged updater is configured for `user-416/t3code`, so it does not read official T3 Code
releases. The fork is public, allowing update checks without embedding a GitHub token.

The personal package currently retains the official desktop application identity and packaged data
directories. Installing it can replace or share state with the official application. Give the fork a
separate app ID, executable, protocol, and data directories before installing both side by side.

The workflow intentionally does not publish the official `t3` npm package. The bundled local server
works, but the **Update server** action for remote installations cannot install a matching personal
version. Disable that action in personal builds or migrate the CLI to an npm package owned by
`user-416` before distributing the fork.

Windows signing is also disabled. SmartScreen warnings are expected until Azure Trusted Signing is
configured with credentials owned by `user-416`.
