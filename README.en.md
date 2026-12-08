<div align="center">

<img src="assets/banner.png" alt="Orquestador + Labcron Router LLM" width="100%">

# Orchestrator + Labcron Router LLM

### A team of AIs working for you, with Claude as project lead.

**You ask for the result in plain language. Claude breaks it down, hands it to several AIs that work at the same time, checks what they deliver and gives it back finished.**
On top of that, the **Labcron Router LLM** pools free quotas from dozens of providers, and the Windows installer sets everything up with the **Labcron** icon on your Desktop.

![Platforms](https://img.shields.io/badge/Windows%20%7C%20macOS%20%7C%20Linux-374151)
![Free tokens](https://img.shields.io/badge/1%2C000M%2B-free%20tokens%2Fmonth-16a34a)
![Claude Code](https://img.shields.io/badge/Claude%20Code-skill-7c3aed)

[![Download for Windows](https://img.shields.io/badge/⬇_Download_for_Windows-Labcron--Setup.exe-16a34a?style=for-the-badge&logo=windows)](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe)

[**Install**](#installation) · [What's included](#whats-included-all-in-one) · [Orchestrators](#orquestadores) · [Skills](#skills) · [Strata](#strata) · [REA](#rea) · [How it works](#how-it-works) · [Español](README.md)

</div>

---

## The problem → the solution

Working with a single AI has three familiar brakes:

- **The quota runs out.** Right when you need it most, you are left waiting.
- **One AI does everything.** It moves step by step, alone, and takes a while.
- **You spend expensive tokens on routine work.** Everyday tasks don't need the most powerful model.

Labcron fixes this: **Claude thinks, splits work and validates**, tasks run across several AIs in parallel, and the router adds free quota from dozens of providers. You just ask and approve.

| Without Labcron | With Labcron |
|---|---|
| One AI does everything, step by step | **Several AIs work at once**, each in its own copy of the project |
| The quota runs out and you wait | **You never run out:** if one provider hits its limit, the router moves to another free quota |
| You spend Claude's expensive tokens on routine work | **Claude only thinks and reviews.** The heavy lifting is done by free or cheaper agents |
| You have to review everything yourself | **Claude validates every delivery** before merging: tests, changes and reports |
| Fear that the AI breaks something or publishes without permission | **Safe by design:** agents can't push or publish, and reviews run read-only |

## What's included (all in one)

| 🤖 **Orchestrator** | 🔀 **Labcron Router LLM** |
|---|---|
| Claude as the lead that splits, assigns and validates. | Over 1,000 million free tokens per month, and it grows with every key your team adds. |
| Several AIs in parallel, each in its own copy. | 46 providers and 438 free models. |
| A finished result, not loose pieces. | A single OpenAI-compatible `/v1`, with your keys encrypted. |
| 🧠 **Local models (Strata)** | 🎨 **Marketing skills** |
| Runs models on your GPU, no quota or internet. | Posts and ads for Facebook and Instagram. |
| Great for tests and small tasks. | Vertical videos for TikTok, Reels and Stories. |
| Turned on from the panel when you need it. | Verified, SEO-ready news for your site and socials. |

<!-- CAPTURA: docs/img/panel-modelos.png -->



<a id="orquestadores"></a>
## 🧭 Two orchestrators: Claude and Codex

Pick who leads the team: both split work across several agents in parallel and live on the same machine without touching each other.

| | Claude (orquestar-agentes) | Codex (orquestar-codex / orq-code) |
|---|---|---|
| **Who leads** | Claude (Claude Code) thinks, splits, validates and merges | Codex thinks, splits, validates and merges |
| **How to use it** | `orquestar-agentes` skill with `/orquestar-agentes ...` in Claude Code | `orquestar-codex` skill (orq-code) with `$orquestar-codex ...` in Codex |
| **Agents it assigns** | agy, OpenCode, Gemini CLI, Labcron and more | agy, OpenCode, Gemini CLI and Labcron LLM |
| **Best if...** | You have a Claude plan (Pro or higher) | You have a ChatGPT plan / prefer Codex as lead |

- **The Windows installer sets up both** (`orquestar-agentes` and `orq-code`), ready to use.
- **They coexist without touching each other:** each has its own config; you can use both on the same machine.
- **Same working model:** the lead thinks, splits, validates and merges; agents work in parallel, each in its own copy, and **nothing is published without your approval**.

Examples: `/orquestar-agentes Agrega el login con Google y sus pruebas` · `$orquestar-codex Corrige el error del carrito y agrega su prueba`

<a id="skills"></a>
## 🎨 Skills: marketing and 500+ more

Create marketing pieces with your project's brand line and use the panel catalog to install more.

- **Posts and ads** (Facebook and Instagram): from a reference to on-brand pieces in Figma, exported as PNG with caption and UTM.
- **Vertical videos** (TikTok, Reels and Stories): a 15-20 s script, animated scenes and an MP4 montage with per-channel copy.
- **Verified, SEO-ready news**: searches reliable sources, confirms each fact with official sources and leaves the text ready for your site and socials, with a cover image.
- **Nothing is published without your approval:** Claude decides and validates; agents search, write and prepare.
- **Panel catalog:** «+500 skills, comandos y agentes» (332 skills, 99 commands and 72 agents ready to install on your agents from the panel's Skills page).

Example: `/orquestar-agentes Prepara 3 anuncios para Instagram de mi tienda con su UTM`

**How to enable it**
1. Install the skills: `bash ~/.claude/skills/orquestar-agentes/scripts/instalar-skills.sh` (the installer already copies them).
2. For posts or videos, create `docs/marketing/linea-grafica.md` in your project from the skill template and fill in your brand.
3. For more skills, open the panel's **Skills** page and install the ones you need.


<a id="strata"></a>
## 🧠 Local models with Strata

AI on your own GPU: no quota, no internet, private. **Qwen4-35B-A3B (35B, MoE) works as one more agent on the team that Claude orchestrates** (the `local` agent).

- **Runs Qwen4-35B-A3B (35B, MoE) on graphics cards from 6 GB**: **Compact, Balanced or Ultra** pack, and the panel marks the one recommended for your PC and whether it fits.
- **No quota or connection:** models run on your PC; the first download is 23 to 40 GB (first time only).
- **Private:** what you ask stays on your machine.
- **Installs without admin rights**, picks a drive with enough room for you, and turns on from the panel (Local models), with a start button and a **Strata monitor** to watch it work.
- **The orchestrator uses it as the `local` agent** for small tasks and tests, straight from your graphics card (no router). Honest: slower than the cloud and handles one task at a time.
- **Windows x64 only** (for now).

Example: `/orquestar-agentes resume este README` (with the `local` agent enabled in the orchestrator priority).

**How to enable it**
1. Open the panel at **Local models** and download/start Strata (pick a pack; the first download is 23 to 40 GB).
2. In **Orchestrator → Agent priority** enable the `local` agent and pick the reasoning (Low recommended).
3. Ask for a small task; for speed or large tasks, use the cloud agents.

<a id="rea"></a>
## 🔬 REA · Reverse engineering (optional)

Analyze binaries and applications with your AI agents, including `.asar` packages.

- **Analyzes binaries and applications** (including `.asar`) from the panel's `/rea` page or as tools for your agents.
- **~270 tools** for reverse engineering available to agents when the module is on.
- **Off by default:** it only serves local requests and stops when you turn it off.
- **Built separately:** `npm run rea:build` (requires Node `^22.23.4 || ^24.22.1 || >=26.12.1`). Not included in Docker or the desktop app.
- **Adds ~270 tools to the context** of every connected agent, which is why it's optional.

> **Warning:** Use it with apps and binaries you own or have permission to analyze. REA is by [morluto](https://github.com/morluto/rea), MIT license.

Example: `/orquestar-agentes analiza el .asar de mi app y dime qué hace su proceso principal`

**How to enable it**
1. In the router folder, build the included copy: `cd ~/labcron-llmapi` then `npm run rea:build`.
2. Open `/rea` in the panel and turn on the MCP switch (local only).
3. Ask for an analysis; turn it off when you're done to free agent context.

## How it works

```mermaid
flowchart LR
    A[You ask for the result] --> B[Claude splits and assigns]
    B --> C[Agents in parallel<br/>agy, OpenCode, Codex...]
    C --> D[Models from:<br/>Labcron Router LLM · 46 free providers<br/>Strata · your GPU<br/>your plan · Google/ChatGPT]
    D --> E[Claude reviews and merges]
    E --> F[Finished result]
```

1. **You ask for the result** with `/orquestar-agentes`.
2. **Claude splits** the work into tasks and picks the agent for each one.
3. **The AIs work in parallel**, each in its own copy, with their own plan, the Labcron Router LLM or Strata.
4. **Claude reviews and merges** what they deliver and tells you when it's ready.

<!-- CAPTURA: docs/img/orquestador-en-accion.png -->

## Installation

### Windows from scratch

No coding required. If this is your first time:

1. **Download** [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe).
2. **Open it with a double-click.** It does not ask for administrator permissions.
   > [!NOTE]
   > The installer is not digitally signed yet, so Windows may show "Windows protected your PC": click **More info → Run anyway**. This is normal for new, unsigned programs.
3. **Choose Instalar** (Install) and follow the "Paso N de 11" (step N of 11) progress (✓ done, ↓ installing, ↑ new version, ✗ missing and what to do).
4. **Find the Labcron icon** on your Desktop and in the Start menu. Double-click it: it starts the router and opens the panel in your browser.
5. **Create your account** in the panel and add your keys (next section).

To update, run [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) again: it updates what you already had.

<details>
<summary>Prefer the terminal?</summary>

Open **PowerShell** and paste:

```powershell
irm https://raw.githubusercontent.com/Labcron-x/orquestador-labcron/main/instalar.ps1 | iex
```

Prefer double-click? Download [`Instalar-Labcron.cmd`](Instalar-Labcron.cmd) together with [`instalar.ps1`](instalar.ps1) into the same folder and run the `.cmd`.

</details>

> Something failed? Choose **Reparar** (Repair) in [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) or run `Instalar-Labcron.cmd -Reparar`. You can rerun the installer anytime: it fills the gaps and updates the rest.

To remove it: choose **Desinstalar Labcron** (Uninstall Labcron) in [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) or run `Instalar-Labcron.cmd -Desinstalar` and type `SI`. Your account, keys and database are backed up in `Labcron-respaldo-<fecha>` in your user folder.

### I already use Claude Code

Two commands in your terminal:

```bash
git clone https://github.com/Labcron-x/orquestador-labcron.git ~/.claude/skills/orquestar-agentes
bash ~/.claude/skills/orquestar-agentes/instalar.sh
```

### Activate Labcron Router LLM

The installer leaves the router running at http://localhost:3001. Only the account part is left:

1. In the panel, **create your local account** and under **Keys** add free provider keys (Groq, Cerebras, Google AI Studio, OpenRouter, Mistral, NVIDIA...).

   > 👥 **Working as a team?** Each person can add their own key for the same provider: the panel adds up the
   > quota of all of them and spreads requests across them. More people, more tokens for everyone. Use only keys from
   > each member's own account: providers don't allow several free accounts for the same person.

2. **Copy the unified key** and save it:
   ```bash
   bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh clave <key>
   ```
3. **Check** that it responds:
   ```bash
   bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh prueba
   ```

Did Claude's quota run out mid-conversation? In the panel, **Orquestador → Seguir con Labcron** continues the same chat with free models, keeping the whole history.

### ✅ Check that it works

In Claude Code, ask for something small:

```
/orquestar-agentes Crea un archivo saludo.txt que diga "Hola desde Labcron"
```

You should see Claude split the task, an agent do it, and the `saludo.txt` file created at the end.

## Usage examples

Ask in plain language inside Claude Code:

- **Code:** `/orquestar-agentes Agrega el login con Google y sus pruebas` → feature implemented and tested.
- **Review:** `/orquestar-agentes Revisa el último cambio del carrito` → findings with file and line, touching nothing.
- **Web:** `/orquestar-agentes Revisa en móvil que el inicio no tenga errores de consola` → screenshots and network errors.
- **Document:** `/orquestar-agentes Arma un Excel de ventas por mes y un resumen en Word` → two files ready.
- **Marketing:** `/orquestar-agentes Prepara 3 anuncios para Instagram de mi tienda con su UTM` → assets and copy per channel.
- **Research:** `/orquestar-agentes Compara tres pasarelas de pago para mi país` → a sourced comparison.

## Included agents

| Agent | Strong at | Cost |
|---|---|---|
| **agy** (Antigravity) | Code, UI and browser | Your Google account (free) |
| **OpenCode** | Open commands, tests, documents and research | Free with `opencode/*` models |
| **Gemini CLI** | Long context, agy replacement | Free with a Google account |
| **Labcron** | Backup when the others run out of quota | Free with provider keys |
| **Codex** | Complex tasks, hard debugging and delicate reviews | Your ChatGPT plan |
| **Strata** (`local`) | Tests and small tasks with no quota or internet | Free, on your GPU |

## Security and control

- **Nothing is published without your approval.** Agents prepare; you decide what goes out.
- **No push:** each agent works in its own copy with push blocked, and Claude reviews the diff before merging.
- **Read-only mode:** reviews and research run truly read-only; if anything changes, the summary flags it.
- **Your password never reaches the AI:** you sign in yourself in the window Claude opens, using a separate profile that is wiped when it closes.
- **Encrypted keys:** the router stores keys with AES-256-GCM and your programs only see a unified key.

## FAQ

<details>
<summary>Is it free?</summary>

The orchestrator and its skills are free. Claude Code requires your Claude plan. The router pools the free quota of the providers you add keys for. Codex uses your ChatGPT plan; you can continue with free models from the panel.
</details>

<details>
<summary>Do I need a paid Claude plan?</summary>

Yes: Claude Code needs a Claude plan (Pro or higher) or an Anthropic API key. If the quota runs out mid-conversation, **Seguir con Labcron** continues it with free models; with an API key, **Claude primero** uses Claude while you have balance and then switches to free.
</details>

<details>
<summary>What happens if the quota runs out?</summary>

The router switches provider when one runs out; if all reach their limit, it waits for the quota reset or you add keys for more providers. For a Claude conversation, use **Seguir con Labcron**.
</details>

<details>
<summary>Does it work offline?</summary>

For working with no quota or connection you have **Strata**'s local models, running on your GPU. The rest of the agents and providers need internet.
</details>

<details>
<summary>What about my data?</summary>

The router is local and for a single person: your keys stay encrypted on your PC and requests go straight to the providers you enabled. Check each provider's terms, because some free tiers use data for training.
</details>

<details>
<summary>Does it work on Mac or Linux?</summary>

Yes. On Windows use Git Bash; on macOS and Linux, bash. The graphical installer ([`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe)) and `Instalar-Labcron.cmd` are Windows-only, but everything else installs with `instalar.sh`.
</details>

<details>
<summary>Can I add another agent?</summary>

Yes. Create an adapter in `agentes/<name>.sh` by copying an existing one. Details are in [ORQUESTACION.md](ORQUESTACION.md).
</details>

<details>
<summary>Do I need to code to install it?</summary>

No. On Windows, just download [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) and open it with a double-click; the installer shows what's missing at each step.
</details>

## Advanced documentation

- **Commands:** a single `orq.sh` entry point to start a session, launch, merge and ask. Full table in [ORQUESTACION.md](ORQUESTACION.md).
- **Customize:** which agent does each job, models and permissions in `~/.config/orquestar-agentes/config`. Details in [ORQUESTACION.md](ORQUESTACION.md).
- **Structure:** `SKILL.md`, `ORQUESTACION.md`, `agentes/`, `scripts/`, `plantillas/`, `guias/` and `skills/`. Details in [ORQUESTACION.md](ORQUESTACION.md).
- **Usage (telemetry):** tokens, costs and time per agent with `scripts/consumo.sh`. Details in [ORQUESTACION.md](ORQUESTACION.md).
- **Token savings:** one-call startup, short context and disabled connectors. Details in [ORQUESTACION.md](ORQUESTACION.md).

Guides and repos:

- [ORQUESTACION.md](ORQUESTACION.md) — reference for agents, models, scripts and task types.
- [guias/labcron-llm.md](guias/labcron-llm.md) — the full router guide.
- [skills/README.md](skills/README.md) — the team's marketing skills.
- [Router repository](https://github.com/Labcron-x/labcron-llmapi) — installation, API and maintenance.

## Credits and license

The orchestrator is based on `claude-orquestador`. Read-only mode, usage tracking and background work come from [orquestar-codex](https://github.com/Labcron-x/orquestar-codex), inspired in part by [delegate-skills](https://github.com/amElnagdy/delegate-skills) (MIT, Ahmed Mohammed).


### Contributing

Every change goes through a PR to `main` and is validated by CI on GitHub Actions (secrets, scripts, tests and structure). See [CONTRIBUIR.md](CONTRIBUIR.md).
