# bloodtls

Fast parallel **TLS & HTTP security posture scanner** with a **native desktop UI**, written in the [Blood](https://blood-lang.org) programming language (`v0.0.26`).

`bloodtls` inspects TLS 1.3 handshakes (with a raw RFC 5246 TLS 1.2 ClientHello fallback for legacy servers), audits HTTP security headers, computes a documented **A+ through F** posture grade, and emits **terminal table**, **JSON**, or **SARIF 2.1.0** (GitHub Code Scanning ready) output.

---

## Highlights

- **Parallel scanning** via Blood's `std.tasks.par_map` with configurable concurrency (`-c`) and per-host timeout (`-t`).
- **TLS 1.3 inspection** (cipher suite, key-exchange group, ALPN, certificate chain length, leaf certificate days-to-expiry).
- **Honest TLS 1.2-only detection** via a minimal raw TLS 1.2 `ClientHello` probe & `ServerHello` parser — reports negotiated protocol and IANA cipher suite instead of failing opaquely with alert 40.
- **HTTP security header audit** checking `Strict-Transport-Security` (including `max-age` parsing), `Content-Security-Policy`, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, and `Permissions-Policy`, with actionable fix tips.
- **Multiple output formats**: ANSI-colored table, structured JSON, and **SARIF 2.1.0**.
- **Native Desktop UI (`gui/`)**: built directly on Blood's retained-mode `pkg/ui` + `ui.app` (Wayland/X11 + `wgpu-native` Vulkan + HarfBuzz/FreeType) — dark security-tool interface with host input, live scan progress bar, color-coded grade badges, and per-host remediation inspector.

---

## Requirements & Installation

### 1. Install Blood `0.0.26` (pinned in `workspace.blood`)

```bash
curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version 0.0.26
export PATH="$HOME/.blood/bin:$PATH"
```

You also need **Clang >= 16** on your `PATH`.

### 2. Build the CLI

```bash
blood pkg lock
blood build bloodtls.main --release -o bloodtls
```

### 3. Build & Run the Native Desktop UI (`bloodtls-gui`)

On Linux, Blood's `pkg/ui` compiles its native Wayland/X11 + Vulkan (`wgpu-native` v29) host via system `clang`. Install the system dependencies once with the included helper script:

```bash
./scripts/install-linux-ui-deps.sh
blood build bloodtls_gui.main --release -o bloodtls-gui
./bloodtls-gui
```

---

## CLI Usage

```bash
# Scan one or more hosts (colored table output)
./bloodtls example.com github.com cloudflare.com expired.badssl.com

# Read targets from a file with custom concurrency and timeout
./bloodtls -f hosts.example.txt -c 16 -t 5

# Structured JSON output
./bloodtls --json example.com github.com

# SARIF 2.1.0 output (ready for GitHub Code Scanning)
./bloodtls --sarif -f hosts.example.txt > bloodtls.sarif
```

### Sample Output

```text
GRADE  HOST                        TLS            CERT    HTTP          MISSING HEADERS
-----  --------------------------  -------------  ------  ------------  -------------------------------
[C ]   example.com                 TLS 1.3        55d     200 (167ms)   HSTS, CSP, X-Content-Type-Options, X-Frame-Options, Referrer-Policy, Permissions-Policy
       cipher=CipherSuite.Aes128GcmSha256 group=Group.X25519 alpn=h2 chain=3 score=60/100
[A+]   github.com                  TLS 1.3        88d     200 (595ms)   Permissions-Policy
       cipher=CipherSuite.Aes128GcmSha256 group=Group.X25519 alpn=h2 chain=3 score=98/100
[B ]   cloudflare.com              TLS 1.3        34d     301 (50ms)    CSP, X-Content-Type-Options, X-Frame-Options, Referrer-Policy, Permissions-Policy
       cipher=CipherSuite.Aes128GcmSha256 group=Group.X25519 alpn=h2 chain=2 score=75/100
[C ]   expired.badssl.com          TLS 1.2 only   -       ERR           TLS 1.3 not supported (server negotiated TLS 1.2; cert verification skipped)
       cipher=TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256 (TLS 1.3 not supported) score=65/100
[F ]   nonexistent.invalid         FAILED         -       ERR           DNS resolution failed
       error=DNS resolution failed score=0/100

Scanned 5 host(s) in 1039 ms
```

---

## Grading Rules

Every host starts at **100 points**. Deductions and hard caps map to a final grade:

| Grade | Score Range |
| :--- | :--- |
| **A+** | 95 – 100 |
| **A** | 85 – 94 |
| **B** | 75 – 84 |
| **C** | 60 – 74 |
| **D** | 45 – 59 |
| **F** | < 45, or TLS probe failed, or expired certificate, or TLS < 1.2 |

| Rule ID | Condition | Penalty | Severity |
| :--- | :--- | :---: | :--- |
| `BTLS001` | TLS 1.2 only (no TLS 1.3) | -20 | warning |
| `BTLS001` | Deprecated TLS (< 1.2) | -50 (caps at **F**) | error |
| `BTLS002` | TLS handshake / DNS / TCP failure | Score 0 (**F**) | error |
| `BTLS003` | Leaf certificate expired (`<= 0d`) | -60 (caps at **F**) | error |
| `BTLS004` | Leaf certificate expires in `< 14d` | -25 | error |
| `BTLS005` | Leaf certificate expires in `< 30d` | -10 | warning |
| `BTLS006` | HTTPS GET failed | -15 | warning |
| `BTLS101` | Missing `Strict-Transport-Security` (HSTS) | -15 | warning |
| `BTLS102` | HSTS `max-age < 15552000` (180 days) | -5 | note |
| `BTLS103` | Missing `Content-Security-Policy` (CSP) | -10 | warning |
| `BTLS104` | Missing `X-Content-Type-Options` | -5 | warning |
| `BTLS105` | Missing `X-Frame-Options` | -5 | warning |
| `BTLS106` | Missing `Referrer-Policy` | -3 | note |
| `BTLS107` | Missing `Permissions-Policy` | -2 | note |

---

## Benchmarks

Measured on **Ubuntu 26.10** (Intel TigerLake, live public internet, 3 consecutive runs):

### 4 Hosts (`example.com`, `github.com`, `cloudflare.com`, `expired.badssl.com`)

| Tool | Scope | Run 1 | Run 2 | Run 3 | Median |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **bloodtls** (Blood 0.0.26, `--release`) | TLS 1.3 + raw TLS 1.2 fallback + HTTPS GET header audit + grading | 1,243 ms | 1,070 ms | 1,001 ms | **1,070 ms** |
| **tlsx** (Go, `-tls-version -cipher -expired -c 8`) | TLS handshake only (no HTTP header audit) | 973 ms | 915 ms | 907 ms | **915 ms** |

### Single Host (`example.com`)

| Tool | Scope | Time |
| :--- | :--- | :---: |
| **bloodtls** | TLS 1.3 handshake + HTTPS GET security-header audit | **339 ms** |
| **testssl.sh** (`--fast --quiet`) | Exhaustive protocol, cipher, and vulnerability suite | > 60,000 ms (60s timeout) |

> **Honest note on scope:** `tlsx` only performs TLS handshakes (no HTTP GET), while `testssl.sh` performs dozens of deep protocol/cipher/vulnerability probes. `bloodtls` targets fast CI/CD and day-to-day posture checks combining TLS 1.3 + HTTP header hygiene.

---

## Testing

```bash
blood test
blood check
```

Includes unit tests and property-style sweeps covering URL/host normalization, HSTS `max-age` parsing, raw TLS 1.2 `ClientHello` framing & `ServerHello`/alert decoding, grading monotonicity & bounds, and JSON/SARIF 2.1.0 output generation.

---

## Limitations

- **Pre-alpha language & toolchain:** Blood is currently at `v0.0.26` and evolves rapidly; this repository pins `toolchain: "0.0.26"` in `workspace.blood`.
- **Unaudited TLS implementation:** Blood's standard `tls` package is explicitly marked unaudited by the Blood authors. Do not rely on `bloodtls` as a sole compliance or cryptographic verification authority.
- **TLS 1.2-only servers:** Blood's `tls` library speaks TLS 1.3 only. When a server rejects TLS 1.3, `bloodtls` sends a raw TLS 1.2 `ClientHello` to detect the negotiated version and cipher suite, without completing full TLS 1.2 certificate-chain verification.
- **Certificate metadata:** Blood's `tls.PeerInfo` exposes chain length and leaf `not_after`, but not yet certificate Subject/SAN fields.

---

## License

MIT License — Copyright (c) 2026 **Doğan Aydın**. See [LICENSE](LICENSE).
