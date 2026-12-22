.pragma library

.import "cli.js" as Cli
.import "descriptors.js" as Descriptors
.import "topology.js" as Topology

const BOTTLENECK_LABELS = {
    fine: "No Bottleneck",
    cableLimit: "Limited by Cable",
    chargerLimit: "Limited by Charger",
    deviceLimit: "Limited by Device",
    negotiationUnknown: "Wattage Unknown",
    noCharger: "No Charger Detected"
};

const BATTERY_STATUS_LABELS = {
    charging: "Charging",
    discharging: "Discharging",
    notCharging: "Not Charging",
    full: "Full"
};

const CABLE_TYPE_LABELS = {
    active: "Active Cable",
    passive: "Passive Cable",
    vpd: "VCONN-Powered Device (VPD)"
};

const USB_REMOVABLE_LABELS = {
    fixed: "Built-in",
    removable: "Removable"
};

const POWER_ROLE_LABELS = {
    sink: "Power: Receiving (Sink)",
    source: "Power: Supplying Out (Source)"
};

const DATA_ROLE_LABELS = {
    host: "Data: Host Mode",
    device: "Data: Device Mode"
};

const PORT_TYPE_LABELS = {
    dual: "Port: Dual-Role (In & Out)",
    drp: "Port: Dual-Role (In & Out)",
    source: "Port: Output Only",
    dfp: "Port: Output Only",
    sink: "Port: Input Only",
    ufp: "Port: Input Only"
};

const POWER_OP_MODES = {
    usb_power_delivery: "Protocol: USB Power Delivery (PD)",
    "default": "Power Mode: Standard USB",
    "1.5a": "Power Mode: USB-C 1.5A",
    "3.0a": "Power Mode: USB-C 3.0A",
    "bc1.2": "Power Mode: USB Battery Charging 1.2"
};

const PDO_TYPE_LABELS = {
    PPS: "PPS · Variable",
    AVS: "AVS · Variable",
    FIXED: "Fixed"
};

const USB_SUPPLY_TYPES = {
    PD: "USB-PD",
    PD_PPS: "USB-PD PPS",
    PD_DRP: "USB-PD Dual-Role",
    C: "USB-C"
};

// Re-export CLI & Descriptor functions for single-import convenience
function buildShellCommand(cliPath, args) { return Cli.buildShellCommand(cliPath, args); }
function buildProbeCommand(cliPath) { return Cli.buildProbeCommand(cliPath); }
function buildUdevWatchCommand(scriptPath, quietMs) { return Cli.buildUdevWatchCommand(scriptPath, quietMs); }
function parseProbeOutput(probeStdout) { return Cli.parseProbeOutput(probeStdout); }
function evaluateCliResult(exitCode, stdoutText, stderrText) { return Cli.evaluateCliResult(exitCode, stdoutText, stderrText); }
function formatRawSysfsValue(key, value) { return Descriptors.formatRawSysfsValue(key, value); }

function formatDecimal(num) {
    return Math.floor(num) === num ? String(num) : num.toFixed(1).replace(/\.0$/, "");
}

function formatSpeedMbps(speedMbps) {
    if (!speedMbps || speedMbps <= 0) {
        return "";
    }
    return speedMbps >= 1000
        ? (formatDecimal(speedMbps / 1000) + " Gbps")
        : (String(speedMbps) + " Mbps");
}

function formatUsbRemovable(code) {
    return USB_REMOVABLE_LABELS[String(code || "").toLowerCase()] || "";
}

function bottleneckLabel(code) {
    return BOTTLENECK_LABELS[String(code || "")] || "";
}

function batteryStatusLabel(code) {
    return BATTERY_STATUS_LABELS[String(code || "")] || "Unknown Status";
}

function cableTypeLabel(typeCode) {
    const k = String(typeCode || "").toLowerCase();
    return CABLE_TYPE_LABELS[k] || (typeCode ? String(typeCode) : "Unknown Type");
}

function _lookupOrPrefix(mapObj, rawVal, fallbackPrefix, replaceUnderscore) {
    const raw = String(rawVal || "").trim();
    if (!raw) {
        return "";
    }
    return mapObj[raw.toLowerCase()]
        || (fallbackPrefix + (replaceUnderscore ? raw.replace(/_/g, " ") : raw));
}

function formatPowerRole(role) {
    return _lookupOrPrefix(POWER_ROLE_LABELS, role, "Power Role: ", false);
}

function formatDataRole(role) {
    return _lookupOrPrefix(DATA_ROLE_LABELS, role, "Data Role: ", false);
}

function formatPortType(portType) {
    return _lookupOrPrefix(PORT_TYPE_LABELS, portType, "Port Type: ", false);
}

function formatPowerOpMode(mode) {
    return _lookupOrPrefix(POWER_OP_MODES, mode, "Power Mode: ", true);
}

function formatPdoType(pdoType) {
    const raw = String(pdoType || "Fixed").trim();
    return PDO_TYPE_LABELS[raw.toUpperCase()] || raw;
}

function formatUsbSupplyType(usbType) {
    const raw = String(usbType || "").trim();
    return raw ? (USB_SUPPLY_TYPES[raw.toUpperCase()] || raw.replace(/_/g, " ")) : "";
}

function formatPdoVoltage(pdo) {
    if (!pdo) {
        return "";
    }
    const minV = (pdo.voltageMV || 0) / 1000;
    return (pdo.maxVoltageMV && pdo.maxVoltageMV > pdo.voltageMV)
        ? (formatDecimal(minV) + "–" + formatDecimal(pdo.maxVoltageMV / 1000) + " V")
        : (formatDecimal(minV) + " V");
}

function formatPdoCurrent(pdo) {
    return pdo ? (((pdo.currentMA || 0) / 1000).toFixed(2).replace(/\.?0+$/, "") + " A") : "";
}

function formatPdoPower(pdo) {
    return pdo ? (formatDecimal((pdo.powerMW || 0) / 1000) + " W") : "";
}

function formatLivePowerSupply(psy) {
    if (!psy || !psy.online) {
        return "";
    }
    const parts = [];
    if (typeof psy.voltageNowUV === "number" && psy.voltageNowUV > 0) {
        parts.push((psy.voltageNowUV / 1000000).toFixed(2) + " V");
    }
    if (typeof psy.currentNowUA === "number" && psy.currentNowUA > 0) {
        parts.push((psy.currentNowUA / 1000000).toFixed(2) + " A");
    }
    if (typeof psy.negotiatedPowerMW === "number" && psy.negotiatedPowerMW > 0) {
        parts.push(Math.round(psy.negotiatedPowerMW / 1000) + " W");
    }
    const contract = parts.join(" · ");
    const protocol = formatUsbSupplyType(psy.selectedUsbType);
    if (!protocol) {
        return contract;
    }
    return contract ? (contract + " (" + protocol + ")") : protocol;
}

function computeDeviceKey(item, index) {
    if (item.category === "typec" && item.typec && item.typec.port !== undefined) {
        return "typec:port-" + item.typec.port;
    }
    if (item.usb) {
        return "usb:" + (item.usb.bus || 0) + "-" + (item.usb.device || 0)
            + "-" + (item.usb.vendorId || "") + ":" + (item.usb.productId || "");
    }
    return "dev:" + (item.category || "unknown") + ":" + index + ":" + (item.headline || "");
}

function isDeviceConnected(item) {
    return (item.category === "typec" && item.typec) ? Boolean(item.typec.connected) : true;
}

function isHubDevice(item) {
    return item.category === "hub" || Boolean(item.usb && item.usb.isHub);
}

function isSpeedDowngraded(item) {
    if (!item || !item.usb || isHubDevice(item)) {
        return false;
    }
    const ver = parseFloat(String(item.usb.version || "0"));
    const speed = Number(item.usb.speed || 0);
    if (isNaN(ver) || ver < 3.0 || speed <= 0 || speed > 480) {
        return false;
    }
    const ifaces = Array.isArray(item.usb.interfaces) ? item.usb.interfaces : [];
    return !ifaces.some(f => String((f && f.class) || "").toLowerCase().indexOf("billboard") !== -1);
}

function speedDowngradeMessage(item) {
    if (!isSpeedDowngraded(item)) {
        return "";
    }
    return "Running at USB 2.0 speed (" + Number(item.usb.speed || 480)
        + " Mbps) — device supports USB " + String(item.usb.version || "3.x")
        + ". Check for a USB 2.0 charge-only cable or hub.";
}

function hasDeviceWarning(item) {
    if ((item.charging && item.charging.isWarning) || isSpeedDowngraded(item)) {
        return true;
    }
    const notes = (item.cable && Array.isArray(item.cable.trustNotes)) ? item.cable.trustNotes : [];
    return notes.some(n => n && n.severity === "unusual");
}

function getNegotiatedWatts(item) {
    if (item.charging && typeof item.charging.negotiatedW === "number") {
        return item.charging.negotiatedW;
    }
    const psy = item.typec && item.typec.powerSupply;
    if (psy && psy.online && item.typec.powerRole === "sink" && typeof psy.negotiatedPowerMW === "number") {
        return Math.round(psy.negotiatedPowerMW / 1000);
    }
    return -1;
}

function isActivelyChargingPort(item) {
    if (item.charging) {
        return true;
    }
    if (item.typec && item.typec.connected && item.typec.powerRole === "sink") {
        return Boolean((item.powerDelivery && item.powerDelivery.isCharger)
            || (item.typec.powerSupply && item.typec.powerSupply.online));
    }
    return false;
}

function extractSpeedBadge(item) {
    if (item.category === "typec") {
        if (!item.cable) {
            return "";
        }
        const hasUsb4 = Boolean(item.cable.activeCable && item.cable.activeCable.usb4Supported);
        const speedStr = String(item.cable.speed || "");
        const match = speedStr.match(/\(([^)]+)\)/);
        if (speedStr.indexOf("USB4") !== -1 || hasUsb4) {
            return match ? ("USB4 · " + match[1]) : "USB4";
        }
        if (speedStr.indexOf("USB 2.0") !== -1 && match) {
            return "USB 2.0 · " + match[1];
        }
        return match ? match[1] : speedStr;
    }
    if (item.usb && typeof item.usb.speed === "number" && item.usb.speed > 0) {
        return isSpeedDowngraded(item)
            ? (item.usb.speed + " Mbps (USB 2.0 Limit)")
            : formatSpeedMbps(item.usb.speed);
    }
    return "";
}

function extractPowerBadge(item) {
    const negW = getNegotiatedWatts(item);
    if (negW >= 0) {
        const batStatus = (item.charging && item.charging.battery && item.charging.battery.status)
            ? String(item.charging.battery.status)
            : "";
        return negW + (batStatus === "charging" ? " W Charging" : " W Power In");
    }
    if (item.cable && typeof item.cable.maxWatts === "number" && item.cable.maxWatts > 0) {
        return item.cable.maxWatts + " W Cable Max";
    }
    return "";
}

function _buildUsbDriversText(usbObj) {
    const ifaces = (usbObj && Array.isArray(usbObj.interfaces)) ? usbObj.interfaces : [];
    const items = [];
    for (let i = 0; i < ifaces.length; ++i) {
        const iface = ifaces[i];
        if (!iface) continue;
        const cls = String(iface.class || "");
        const drv = String(iface.driver || "");
        const combined = drv ? (cls + " (" + drv + ")") : cls;
        if (combined && items.indexOf(combined) === -1) {
            items.push(combined);
        }
    }
    return items.join(", ");
}

function _buildRolePills(typecObj, usbRemovableLabel, partnerProductType, standaloneLiveSupply) {
    const pills = [];
    if (usbRemovableLabel) {
        pills.push({ text: usbRemovableLabel, tone: usbRemovableLabel === "Removable" ? "accent" : "neutral" });
    }
    if (typecObj) {
        const pr = formatPowerRole(typecObj.powerRole);
        if (pr) pills.push({ text: pr, tone: typecObj.powerRole === "sink" ? "positive" : "neutral" });
        const dr = formatDataRole(typecObj.dataRole);
        if (dr) pills.push({ text: dr, tone: "neutral" });
        const pm = formatPowerOpMode(typecObj.powerOpMode);
        if (pm) pills.push({ text: pm, tone: "neutral" });
        const pt = formatPortType(typecObj.portType);
        if (pt) pills.push({ text: pt, tone: "neutral" });
    }
    if (partnerProductType) {
        pills.push({ text: "Connected Partner: " + partnerProductType, tone: "accent" });
    }
    if (standaloneLiveSupply) {
        pills.push({ text: "Live Supply: " + standaloneLiveSupply, tone: "accent" });
    }
    return pills;
}

function _buildUsbSpecRows(usbObj, usbDriversText) {
    if (!usbObj) {
        return [];
    }
    const stdVal = usbObj.version
        ? ("USB " + usbObj.version + ((typeof usbObj.maxPowerMA === "number" && usbObj.maxPowerMA > 0) ? (" · " + usbObj.maxPowerMA + "mA") : ""))
        : "";
    const idVal = usbObj.vendorId
        ? (String(usbObj.vendorId).replace(/^0x/, "") + ":" + String(usbObj.productId || "").replace(/^0x/, "")
           + " (Bus " + (usbObj.bus || 0) + ", Device " + (usbObj.device || 0) + ")")
        : "";
    return [
        { label: "Negotiated Speed", value: usbObj.speedLabel ? String(usbObj.speedLabel) : "", bold: true },
        { label: "USB Standard", value: stdVal, noWrap: true },
        { label: "USB ID & Address", value: idVal, mono: true, noWrap: true },
        { label: "Serial Number", value: usbObj.serial ? String(usbObj.serial) : "", mono: true, wrapAnywhere: true },
        { label: "Interface & Driver", value: usbDriversText }
    ].filter(r => r.value.length > 0);
}

function _buildSearchHaystack(item, speedBadge, powerBadge, hasWarning, isCharging) {
    const tokens = [item.headline, item.subtitle, item.category, speedBadge, powerBadge];
    if (hasWarning) tokens.push("warning issue bottleneck throttled slow");
    if (isCharging) tokens.push("charging charger power pd");
    if (item.charging) tokens.push(item.charging.summary, item.charging.detail, item.charging.bottleneck);
    if (item.cable) {
        tokens.push(item.cable.type, item.cable.speed, item.cable.vendorName, item.cable.vendorId, "cable emarker e-marker");
        if (item.cable.vdo && item.cable.vdo.eprCapable) tokens.push("epr 240w 48v");
        if (item.cable.activeCable && item.cable.activeCable.usb4Supported) tokens.push("usb4");
    }
    if (item.usb) {
        tokens.push(item.usb.vendorId, item.usb.productId, item.usb.serial, item.usb.speedLabel, item.usb.manufacturer, item.usb.product);
        const ifaces = Array.isArray(item.usb.interfaces) ? item.usb.interfaces : [];
        for (let i = 0; i < ifaces.length; ++i) {
            if (ifaces[i]) tokens.push(ifaces[i].class, ifaces[i].driver);
        }
    }
    return tokens.filter(Boolean).join(" ").toLowerCase();
}

// Single-pass normalizer: builds an immutable pre-computed view-model entry once per CLI scan
function normalizeDevice(item, index) {
    const typecObj = (item.typec && typeof item.typec === "object") ? item.typec : null;
    const usbObj = (item.usb && typeof item.usb === "object") ? item.usb : null;
    const cableObj = (item.cable && typeof item.cable === "object") ? item.cable : null;
    const pdObj = (item.powerDelivery && typeof item.powerDelivery === "object") ? item.powerDelivery : null;
    const chargingObj = (item.charging && typeof item.charging === "object") ? item.charging : null;

    const connected = isDeviceConnected(item);
    const isHub = isHubDevice(item);
    const isCharging = isActivelyChargingPort(item);
    const hasWarning = hasDeviceWarning(item);
    const negotiatedWatts = getNegotiatedWatts(item);
    const cableMaxWatts = (cableObj && typeof cableObj.maxWatts === "number") ? cableObj.maxWatts : 0;
    const speedBadge = extractSpeedBadge(item);
    const powerBadge = extractPowerBadge(item);
    const speedFallbackNote = speedDowngradeMessage(item);
    const usbRemovableLabel = usbObj ? formatUsbRemovable(usbObj.removable) : "";
    const standaloneLiveSupply = (!chargingObj && typecObj && typecObj.powerSupply)
        ? formatLivePowerSupply(typecObj.powerSupply)
        : "";
    const rawPartnerPt = (typecObj && typecObj.partner && typecObj.partner.identity)
        ? String(typecObj.partner.identity.productType || "").trim()
        : "";
    const partnerProductType = (rawPartnerPt && rawPartnerPt.toLowerCase() !== "undefined") ? rawPartnerPt : "";
    const usbDriversText = _buildUsbDriversText(usbObj);

    const rawMap = (typecObj && typecObj.raw && typeof typecObj.raw === "object")
        ? typecObj.raw
        : ((usbObj && usbObj.raw && typeof usbObj.raw === "object") ? usbObj.raw : null);
    const rawEntries = rawMap
        ? Object.keys(rawMap).sort().map(k => ({ key: k, value: Descriptors.formatRawSysfsValue(k, rawMap[k]) }))
        : [];

    const category = String(item.category || "usb");
    const subtitle = String(item.subtitle || "");

    return {
        deviceKey: computeDeviceKey(item, index),
        category: category,
        headline: String(item.headline || ""),
        subtitle: subtitle,
        iconName: String(item.icon || "drive-removable-media-usb"),
        connected: connected,
        isHub: isHub,
        isRootHub: false,
        isCharging: isCharging,
        hasWarning: hasWarning,
        negotiatedWatts: negotiatedWatts,
        cableMaxWatts: cableMaxWatts,
        speedBadge: speedBadge,
        powerBadge: powerBadge,
        speedFallbackNote: speedFallbackNote,
        rolePills: _buildRolePills(typecObj, usbRemovableLabel, partnerProductType, standaloneLiveSupply),
        usbSpecRows: _buildUsbSpecRows(usbObj, usbDriversText),
        rawEntries: rawEntries,
        signature: [connected ? "1" : "0", String(negotiatedWatts), speedBadge, subtitle, hasWarning ? "W" : ""].join("|"),
        searchHaystack: _buildSearchHaystack(item, speedBadge, powerBadge, hasWarning, isCharging),
        intents: {
            issues: hasWarning,
            power: isCharging
                || Boolean(pdObj && Array.isArray(pdObj.sourceCapabilities) && pdObj.sourceCapabilities.length > 0)
                || cableMaxWatts > 0,
            cables: Boolean(cableObj) || (category === "typec" && connected),
            data: Boolean(usbObj && !isHub) || Boolean(cableObj && String(cableObj.speed || "").indexOf("Gbps") !== -1)
        },
        typec: typecObj,
        usb: usbObj,
        cable: cableObj,
        powerDelivery: pdObj,
        charging: chargingObj,
        raw: item
    };
}

function matchesEntryIntent(entry, intentFilter) {
    const mode = String(intentFilter || "all").toLowerCase();
    if (!mode || mode === "all") {
        return true;
    }
    return (entry.intents && mode in entry.intents) ? Boolean(entry.intents[mode]) : true;
}

function matchesEntryQuery(entry, queryParts) {
    if (!queryParts || queryParts.length === 0) {
        return true;
    }
    const hay = entry.searchHaystack || "";
    for (let i = 0; i < queryParts.length; ++i) {
        if (hay.indexOf(queryParts[i]) === -1) {
            return false;
        }
    }
    return true;
}

function parseSearchParts(rawQuery) {
    const q = String(rawQuery || "").trim().toLowerCase();
    if (!q || q.indexOf("/") === 0) {
        return [];
    }
    return q.split(/\s+/).filter(Boolean);
}

function buildUsbTree(entries) {
    return Topology.buildUsbTree(entries, formatSpeedMbps);
}

function formatDeviceReport(item) {
    if (!item || typeof item !== "object") {
        return "";
    }
    const raw = item.raw && typeof item.raw === "object" ? item.raw : item;
    const title = String(raw.headline || "USB Connection");
    const sub = String(raw.subtitle || "");
    const lines = [sub ? (title + " — " + sub) : title];

    const badges = [extractPowerBadge(raw), extractSpeedBadge(raw)].filter(Boolean);
    if (badges.length > 0) {
        lines.push("Status: " + badges.join(" | "));
    }
    if (raw.charging) {
        const verdict = bottleneckLabel(raw.charging.bottleneck);
        lines.push("Charging: " + String(raw.charging.summary || "") + (verdict ? (" [" + verdict + "]") : ""));
        if (raw.charging.detail) {
            lines.push("  " + String(raw.charging.detail));
        }
    }
    if (isSpeedDowngraded(raw)) {
        lines.push("Warning: " + speedDowngradeMessage(raw));
    }
    if (raw.typec) {
        const roles = [
            formatPowerRole(raw.typec.powerRole),
            formatDataRole(raw.typec.dataRole),
            formatPowerOpMode(raw.typec.powerOpMode)
        ].filter(Boolean);
        if (roles.length > 0) {
            lines.push("Roles: " + roles.join(" · "));
        }
    }
    if (raw.cable) {
        const cParts = [cableTypeLabel(raw.cable.type)];
        if (typeof raw.cable.maxWatts === "number" && raw.cable.maxWatts > 0) {
            cParts.push("Up to " + raw.cable.maxWatts + " W");
        }
        if (raw.cable.speed) cParts.push(String(raw.cable.speed));
        if (raw.cable.pdRevision) cParts.push("USB-PD " + String(raw.cable.pdRevision));
        lines.push("Cable E-Marker: " + cParts.join(" · "));
        const notes = Array.isArray(raw.cable.trustNotes) ? raw.cable.trustNotes : [];
        for (let i = 0; i < notes.length; ++i) {
            if (notes[i] && notes[i].title) {
                lines.push("  Note: " + String(notes[i].title));
            }
        }
    }
    if (raw.usb) {
        const vid = String(raw.usb.vendorId || "").replace(/^0x/, "");
        const pid = String(raw.usb.productId || "").replace(/^0x/, "");
        lines.push("USB Device: " + vid + ":" + pid
            + " · USB " + String(raw.usb.version || "")
            + (raw.usb.speedLabel ? (" · " + String(raw.usb.speedLabel)) : ""));
    }
    return lines.join("\n");
}
