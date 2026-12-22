.pragma library

const PATH_PREFIX = "PATH=\"$PATH:$HOME/.local/bin:$HOME/bin:/usr/local/bin\" ";

function quoteSingle(str) {
    return "'" + String(str).replace(/'/g, "'\\''") + "'";
}

function quoteExecutable(cliPath) {
    const trimmed = String(cliPath || "").trim() || "whatcable-linux";
    if (trimmed === "~") {
        return "\"$HOME\"";
    }
    if (trimmed.indexOf("~/") === 0) {
        return "\"$HOME\"/" + quoteSingle(trimmed.slice(2));
    }
    return quoteSingle(trimmed);
}

function buildShellCommand(cliPath, args) {
    const parts = [quoteExecutable(cliPath)];
    if (args && args.length) {
        for (let i = 0; i < args.length; ++i) {
            parts.push(quoteSingle(args[i]));
        }
    }
    return PATH_PREFIX + parts.join(" ");
}

function buildProbeCommand(cliPath) {
    const exe = quoteExecutable(cliPath);
    return PATH_PREFIX + exe + " --help; printf '\\n---WC_VER---\\n'; " + PATH_PREFIX + exe + " --version 2>/dev/null || true";
}

function buildUdevWatchCommand(scriptPath, quietMs) {
    const clamped = Math.max(100, Math.min(3000, Number(quietMs) || 400));
    const maxWait = Math.max(clamped * 4, 2000);
    return "exec python3 " + quoteSingle(scriptPath) + " --quiet-ms " + clamped + " --max-wait-ms " + maxWait;
}

function isCommandNotFound(exitCode, stderrText) {
    if (exitCode === 127) {
        return true;
    }
    const err = String(stderrText || "").toLowerCase();
    return err.indexOf("command not found") !== -1
        || (err.indexOf("not found") !== -1 && exitCode !== 0)
        || err.indexOf("no such file or directory") !== -1;
}

function detectJsonCompatibility(parsed) {
    if (!Array.isArray(parsed)) {
        return { valid: false, flavor: "invalid", error: "CLI output is not a valid JSON array." };
    }
    let flavor = "unknown";
    for (let i = 0; i < parsed.length; ++i) {
        const item = parsed[i];
        if (!item || typeof item !== "object" || Array.isArray(item)) {
            return { valid: false, flavor: "invalid", error: "CLI JSON output contains an invalid device entry." };
        }
        if (typeof item.category !== "string" || typeof item.headline !== "string") {
            return { valid: false, flavor: "invalid", error: "CLI JSON output is missing required 'category' or 'headline' fields." };
        }
        if (item.typec && typeof item.typec === "object") {
            flavor = (typeof item.typec.pd === "string") ? "vzaliva" : "legacy";
        } else if (flavor === "unknown" && item.cable && typeof item.cable === "object") {
            flavor = ("trustNotes" in item.cable || "pdRevision" in item.cable) ? "vzaliva" : "legacy";
        } else if (flavor === "unknown" && item.powerDelivery && typeof item.powerDelivery === "object") {
            flavor = ("isCharger" in item.powerDelivery) ? "vzaliva" : "legacy";
        } else if (flavor === "unknown" && item.charging && typeof item.charging === "object") {
            flavor = ("bottleneck" in item.charging) ? "vzaliva" : "legacy";
        }
    }
    return { valid: true, flavor: flavor, error: "" };
}

function parseProbeOutput(probeStdout) {
    const parts = String(probeStdout || "").split("---WC_VER---");
    const helpPart = String(parts[0] || "");
    const version = String(parts[1] || "").trim().split("\n")[0].trim();
    let isLegacy = null;
    if (helpPart.length > 0) {
        if (helpPart.indexOf("WHATCABLE_SYSFS_ROOT") !== -1) {
            isLegacy = false;
        } else if (helpPart.indexOf("WhatCable") !== -1 || helpPart.indexOf("--watch") !== -1) {
            isLegacy = true;
        }
    }
    return { helpText: helpPart, version: version, isLegacy: isLegacy };
}

function evaluateCliResult(exitCode, stdoutText, stderrText) {
    const err = String(stderrText || "").trim();
    if (isCommandNotFound(exitCode, err)) {
        return {
            ok: false,
            missing: true,
            error: err || "Could not find the 'whatcable-linux' executable in PATH.",
            devices: null,
            flavor: "invalid"
        };
    }
    if (exitCode !== 0) {
        return {
            ok: false,
            missing: false,
            error: "CLI exited with code " + exitCode + (err ? (": " + err) : "."),
            devices: null,
            flavor: "invalid"
        };
    }
    let parsed = null;
    try {
        parsed = JSON.parse(String(stdoutText || "").trim());
    } catch (e) {
        return {
            ok: false,
            missing: false,
            error: "Failed to parse CLI JSON output: " + String(e),
            devices: null,
            flavor: "invalid"
        };
    }
    const compat = detectJsonCompatibility(parsed);
    if (!compat.valid) {
        return { ok: false, missing: false, error: compat.error, devices: null, flavor: "invalid" };
    }
    return { ok: true, missing: false, error: "", devices: parsed, flavor: compat.flavor };
}
