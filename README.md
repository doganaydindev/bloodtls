# bloodtls

Fast parallel **TLS & HTTP security posture scanner** with a **native desktop UI**, written in the [Blood](https://blood-lang.org) programming language (`v0.0.26`).

- **827 KB** stripped CLI binary · **0.77 ms** cold startup · **4.3 MB** peak RSS scanning 4 hosts concurrently
- **1.99 MB** native desktop GUI (`pkg/ui` + `wgpu-native`, zero Electron / Chromium / WebView)
- **True concurrent scanning**: bounded worker pool with shared per-host DNS and parallel TLS + HTTP probes
- **TLS 1.3 + honest TLS 1.2 fallback**: raw RFC 5246 `ClientHello` probe & `ServerHello` parser for legacy servers
- **Actionable grading & CI output**: documented **A+ through F** posture score, remediation tips, **table** (with `--timings`), **JSON**, and **SARIF 2.1.0** (GitHub Code Scanning ready)

![bloodtls launch demo](docs/bloodtls-demo.gif)

> **[Watch the full 1080p launch video with audio (MP4)](docs/bloodtls-demo.mp4)** · [Audio/Video Credits](docs/VIDEO_CREDITS.md)

<details>
<summary>Desktop UI Screenshot (native <code>pkg/ui</code> + <code>wgpu-native</code>)</summary>

![bloodtls Desktop UI](docs/ui-final.png)

</details>

---

## Quick Install

### Linux & macOS

```sh
curl -fsSL https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.sh | sh
```

Installs `bloodtls` and `bloodtls-gui` to `~/.local/bin`, verifies the SHA-256 checksum against `checksums.txt`, and registers the app icon & launcher (Linux desktop menu / macOS `~/Applications/bloodtls.app`).

Uninstall:

```sh
curl -fsSL https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.sh | sh -s -- --uninstall
```

### Windows (PowerShell)

```powershell
irm https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.ps1 | iex
```

Uninstall:

```powershell
$env:BLOODTLS_UNINSTALL="1"; irm https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.ps1 | iex
```

---

## Platform Support

| Platform | CLI (`bloodtls`) | Desktop UI (`bloodtls-gui`) | Status |
| --- | --- | --- | --- |
| **Linux x86_64** (Wayland / X11 + Vulkan) | Yes | Yes (icons + `.desktop`) | **Verified locally** (Ubuntu 26.10) |
| **macOS aarch64** (Apple Silicon, Metal + Cocoa) | Yes | Yes (`bloodtls.app` + `.icns`) | **CI-built** (`release.yml`, not locally tested) |
| **Windows x86_64** (Direct3D 12 + Win32) | Yes | Yes (Start Menu + `.ico`) | **CI-built** (`release.yml`, best-effort; not locally tested) |

Blood `0.0.26`'s `pkg/ui` includes native backends for Linux (Wayland/wgpu-native), macOS (Metal/Cocoa), and Windows (Direct3D 12/Win32). Release archives and `checksums.txt` are built automatically on `v*` tags via `.github/workflows/release.yml`.

---

## CLI Usage

```bash
# Scan one or more hosts (colored table output)
bloodtls example.com github.com cloudflare.com expired.badssl.com

# Show per-phase DNS / TCP / TLS 1.3 / TLS 1.2 / HTTP timings per host
bloodtls --timings example.com github.com cloudflare.com expired.badssl.com

# Read targets from a file with custom concurrency and timeout
bloodtls -f hosts.example.txt -c 16 -t 5

# Structured JSON output
bloodtls --json example.com github.com

# SARIF 2.1.0 output (ready for GitHub Code Scanning)
bloodtls --sarif -f hosts.example.txt > bloodtls.sarif
```

### Sample Output (`--timings`)

```text
GRADE  HOST                        TLS            CERT    HTTP          MISSING HEADERS
-----  --------------------------  -------------  ------  ------------  -------------------------------
[C ]   example.com                 TLS 1.3        55d     200 (168ms)   HSTS, CSP, X-Content-Type-Options, X-Frame-Options, Referrer-Policy, Permissions-Policy
       cipher=CipherSuite.Aes128GcmSha256 group=Group.X25519 alpn=h2 chain=3 score=60/100
       timings: dns=1ms tcp=73ms tls13=76ms tls12=0ms http=168ms total=168ms
[A+]   github.com                  TLS 1.3        88d     200 (163ms)   Permissions-Policy
       cipher=CipherSuite.Aes128GcmSha256 group=Group.X25519 alpn=h2 chain=3 score=98/100
       timings: dns=14ms tcp=72ms tls13=73ms tls12=0ms http=163ms total=178ms
[B ]   cloudflare.com              TLS 1.3        34d     301 (46ms)    CSP, X-Content-Type-Options, X-Frame-Options, Referrer-Policy, Permissions-Policy
       cipher=CipherSuite.Aes128GcmSha256 group=Group.X25519 alpn=h2 chain=2 score=75/100
       timings: dns=14ms tcp=14ms tls13=14ms tls12=0ms http=46ms total=60ms
[C ]   expired.badssl.com          TLS 1.2 only   -       ERR           TLS 1.3 not supported (server negotiated TLS 1.2; cert verification skipped)
       cipher=TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256 (TLS 1.3 not supported) score=65/100
       timings: dns=14ms tcp=163ms tls13=290ms tls12=490ms http=980ms total=994ms

Scanned 4 host(s) in 995 ms
```

---

## Performance & Resource Footprint

Measured on Ubuntu 26.10 x86_64 (median of 3 runs):

### Scan Speed

| Workload | Median Wall Time | Notes |
| --- | --- | --- |
| 3 TLS 1.3 hosts (`example.com`, `github.com`, `cloudflare.com`) | **178 ms** | Bounded worker pool; single DNS lookup + concurrent TLS & HTTP probes per host |
| 4 demo hosts (adding `expired.badssl.com`, TLS 1.2 fallback) | **995 ms** (745–995 ms typical) | Matches slowest single host (`expired.badssl.com` at 994 ms) with 0–1 ms pool overhead |
| Single host (`cloudflare.com`) | **46–49 ms** | Stops reading HTTP immediately after response headers (`\\r\\n\\r\\n`) |

> **Honest benchmark note vs. other tools:** On the 4-host set, `bloodtls` runs in the same ~1 s class as `tlsx` (~0.92 s, TLS handshake only) while also fetching and auditing HTTP security headers. `testssl.sh` performs dozens of deep cipher/vulnerability checks and takes >60 s on a single host; `bloodtls` intentionally targets fast posture triage and CI gating rather than exhaustive vulnerability enumeration.

### Binary Size & Memory (Before vs. After)

Dropping unused `pkg/http` and `tls.io` dependencies and compiling with `--release --opt z --lto full` + `strip --strip-all`:

| Metric | Default `--release` | Optimized (`--opt z --lto full` + strip) | Change |
| --- | --- | --- | --- |
| **CLI binary (`bloodtls`)** | 1.92 MB (1,924,272 B) | **827 KB** (846,232 B) | **-56.0%** |
| **GUI binary (`bloodtls-gui`)** | 3.14 MB (3,139,288 B) | **1.99 MB** (2,086,616 B) | **-33.5%** |
| **CLI cold startup (`--version`)** | — | **0.77 ms** (median of 3) | — |
| **CLI idle RSS (`--version`)** | 2.5 MB | **2.3 MB** (2,316 KB) | -7.4% |
| **CLI peak RSS (4-host scan)** | 4.1 MB | **4.3 MB** (4,372 KB) | — |
| **GUI idle RSS (Wayland + Vulkan)** | — | **119.6 MB** (119,592 KB, 7 threads) | Includes `wgpu-native` GPU surface |

---

## Grading Rules (A+ to F)

Starting from **100**:

- **TLS Protocol:** TLS 1.3 (+0), TLS 1.2 only (-20), Legacy TLS < 1.2 (-45, capped at F), TLS Failed (-100, F).
- **Certificate Expiry:** Expired (F), < 14 days (-20), < 30 days (-10).
- **HTTP Security Headers:**
  - `Strict-Transport-Security` (HSTS): -15 if missing, -5 if `max-age < 15552000` (180 days)
  - `Content-Security-Policy` (CSP): -10
  - `X-Content-Type-Options`: -5
  - `X-Frame-Options`: -5
  - `Referrer-Policy`: -3
  - `Permissions-Policy`: -2
  - HTTPS fetch failure: -15 (unless already F)
- **Grade bands:** `A+` (>= 95), `A` (>= 88), `B` (>= 75), `C` (>= 60), `D` (>= 45), `F` (< 45 or hard fail).

---

## Building from Source

Requires **Blood `0.0.26`** (pinned in `workspace.blood`) and **Clang >= 16**.

```bash
# Install Blood 0.0.26
curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version 0.0.26
export PATH="$HOME/.blood/bin:$PATH"

# Run tests
blood test

# Build size-optimized CLI
blood build bloodtls.main --release --opt z --lto full -o bloodtls
strip --strip-all bloodtls
```

### Native Desktop UI (`bloodtls-gui`)

- **Linux:** Install Wayland/X11 + `wgpu-native` v29.0.1.1 deps once, then build and optionally install desktop menu integration:
  ```bash
  ./scripts/install-linux-ui-deps.sh
  blood build bloodtls_gui.main --release --opt z --lto full -o gui/bloodtls-gui
  strip --strip-all gui/bloodtls-gui
  ./scripts/install-desktop.sh
  ```
- **macOS:** Build `gui/bloodtls-gui` and bundle `bloodtls.app` with `./scripts/package-macos.sh`.
- **Windows:** Build with `blood build bloodtls_gui.main --release --opt z --lto full -o gui/bloodtls-gui.exe`.

---

## License

MIT — see [LICENSE](LICENSE).

