.pragma library

const USB_CLASS_NAMES = {
    0x01: "Audio",
    0x02: "CDC/Comm",
    0x03: "HID",
    0x05: "Physical",
    0x06: "Image",
    0x07: "Printer",
    0x08: "Mass Storage",
    0x09: "Hub",
    0x0A: "CDC Data",
    0x0B: "SmartCard",
    0x0E: "Video",
    0x10: "Audio/Video",
    0x11: "Billboard",
    0xDC: "Diagnostic",
    0xE0: "Wireless",
    0xEF: "Misc",
    0xFE: "App-Specific",
    0xFF: "Vendor-Specific"
};

function _stringToBytes(str) {
    const bytes = [];
    for (let i = 0; i < str.length; ++i) {
        const cp = str.charCodeAt(i);
        if (cp <= 0xFF) {
            bytes.push(cp);
        } else if (cp <= 0x7FF) {
            bytes.push(0xC0 | (cp >> 6), 0x80 | (cp & 0x3F));
        } else {
            bytes.push(0xE0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3F), 0x80 | (cp & 0x3F));
        }
    }
    return bytes;
}

function _u16le(bytes, off) {
    return bytes[off] | (bytes[off + 1] << 8);
}

function _hex2(n) {
    const h = (n & 0xFF).toString(16);
    return h.length < 2 ? ("0" + h) : h;
}

function _formatBcd(bcd) {
    const major = ((bcd >> 12) & 0xF) * 10 + ((bcd >> 8) & 0xF);
    return major + "." + ((bcd >> 4) & 0xF) + (bcd & 0xF);
}

function _formatGuidLe(bytes, off) {
    if (off + 16 > bytes.length) {
        return "";
    }
    let tail = "";
    for (let i = 10; i < 16; ++i) {
        tail += _hex2(bytes[off + i]);
    }
    return _hex2(bytes[off + 3]) + _hex2(bytes[off + 2]) + _hex2(bytes[off + 1]) + _hex2(bytes[off])
        + "-" + _hex2(bytes[off + 5]) + _hex2(bytes[off + 4])
        + "-" + _hex2(bytes[off + 7]) + _hex2(bytes[off + 6])
        + "-" + _hex2(bytes[off + 8]) + _hex2(bytes[off + 9])
        + "-" + tail;
}

function _addCount(mapObj, orderList, key) {
    if (!(key in mapObj)) {
        mapObj[key] = 0;
        orderList.push(key);
    }
    mapObj[key] += 1;
}

function _formatCountMap(mapObj, orderList) {
    return orderList.map(k => mapObj[k] > 1 ? (mapObj[k] + "× " + k) : k).join(", ");
}

function isBinarySysfsAttribute(key, value) {
    const k = String(key || "").toLowerCase();
    if (k === "descriptors" || k === "bos_descriptors") {
        return true;
    }
    const str = String(value || "");
    for (let i = 0; i < str.length; ++i) {
        const c = str.charCodeAt(i);
        if (c === 0xFFFD || (c < 0x20 && c !== 0x09 && c !== 0x0A && c !== 0x0D) || c === 0x7F) {
            return true;
        }
    }
    return false;
}

function decodeUsbDescriptors(bytes) {
    if (!bytes || bytes.length < 2) {
        return "";
    }
    const sections = [];
    const seenIfaceNums = {};
    const ifaceCounts = {}, ifaceOrder = [];
    const epCounts = {}, epOrder = [];
    const epNames = ["Control", "Isochronous", "Bulk", "Interrupt"];
    let isUsb3 = false;
    let altSettingCount = 0;
    let i = 0;

    while (i + 2 <= bytes.length) {
        const blen = bytes[i];
        const btype = bytes[i + 1];
        if (blen < 2) {
            break;
        }
        const avail = Math.min(blen, bytes.length - i);
        if (btype === 0x01 && avail >= 18) {
            const bcdUsb = _u16le(bytes, i + 2);
            isUsb3 = bcdUsb >= 0x0300;
            const ep0 = isUsb3 ? (1 << bytes[i + 7]) : bytes[i + 7];
            sections.push("Device USB " + _formatBcd(bcdUsb) + " (EP0 " + ep0 + "B, rev " + _formatBcd(_u16le(bytes, i + 12)) + ")");
        } else if (btype === 0x02 && avail >= 9) {
            const numIf = bytes[i + 4];
            const attrs = bytes[i + 7];
            const maxPow = bytes[i + 8] * (isUsb3 ? 8 : 2);
            const flags = [(attrs & 0x40) ? "Self-powered" : "Bus-powered"];
            if (attrs & 0x20) {
                flags.push("Remote Wakeup");
            }
            sections.push("Config: " + numIf + (numIf === 1 ? " interface" : " interfaces") + ", " + flags.join(" + ") + ", " + maxPow + "mA");
        } else if (btype === 0x04 && avail >= 7) {
            const ifNum = bytes[i + 2];
            if (bytes[i + 3] > 0) {
                altSettingCount += 1;
            }
            if (!(ifNum in seenIfaceNums)) {
                seenIfaceNums[ifNum] = true;
                const cls = bytes[i + 5];
                _addCount(ifaceCounts, ifaceOrder, USB_CLASS_NAMES[cls] || ("Class 0x" + _hex2(cls)));
            }
        } else if (btype === 0x05 && avail >= 4) {
            _addCount(epCounts, epOrder, epNames[bytes[i + 3] & 0x03]);
        }
        if (i + blen > bytes.length) {
            break;
        }
        i += blen;
    }

    if (ifaceOrder.length > 0) {
        sections.push("Interfaces: " + _formatCountMap(ifaceCounts, ifaceOrder)
            + (altSettingCount > 0 ? (" (" + altSettingCount + " alt settings)") : ""));
    }
    if (epOrder.length > 0) {
        sections.push("Endpoints: " + _formatCountMap(epCounts, epOrder));
    }
    return sections.join(" · ");
}

function decodeBosDescriptors(bytes) {
    if (!bytes || bytes.length < 5 || bytes[1] !== 0x0F) {
        return "";
    }
    const numCaps = bytes[4];
    const caps = [];
    let i = bytes[0];

    while (i + 3 <= bytes.length) {
        const blen = bytes[i];
        if (blen < 3) {
            break;
        }
        const avail = Math.min(blen, bytes.length - i);
        if (bytes[i + 1] === 0x10) {
            const capType = bytes[i + 2];
            if (capType === 0x02 && avail >= 7) {
                const attrs = bytes[i + 3] | (bytes[i + 4] << 8) | (bytes[i + 5] << 16) | (bytes[i + 6] << 24);
                const feats = [];
                if (attrs & 0x02) feats.push("LPM");
                if (attrs & 0x04) feats.push("BESL");
                caps.push("USB 2.0 Extension (" + (feats.length > 0 ? feats.join(" + ") : "no LPM") + ")");
            } else if (capType === 0x03 && avail >= 10) {
                const mask = _u16le(bytes, i + 4);
                const speeds = [[0x01, "1.5M"], [0x02, "12M"], [0x04, "480M"], [0x08, "5 Gbps"]]
                    .filter(pair => mask & pair[0]).map(pair => pair[1]);
                caps.push("SuperSpeed (" + (speeds.length > 0 ? speeds.join("/") : "USB 3")
                    + ", U1 " + bytes[i + 7] + "µs, U2 " + _u16le(bytes, i + 8) + "µs)");
            } else if (capType === 0x04 && avail >= 20) {
                caps.push("Container ID " + _formatGuidLe(bytes, i + 4));
            } else if (capType === 0x05 && avail >= 20) {
                const guid = _formatGuidLe(bytes, i + 4);
                if (guid === "3408b638-09a9-47a0-8bfd-a0768815b665") {
                    caps.push("WebUSB" + (avail >= 22 ? (" v" + _formatBcd(_u16le(bytes, i + 20))) : ""));
                } else if (guid === "d8dd60df-4589-4cc7-9cd2-659d9e648a9f") {
                    caps.push("Microsoft OS 2.0");
                } else {
                    caps.push("Platform (" + guid + ")");
                }
            } else if (capType === 0x0A && avail >= 12) {
                caps.push("SuperSpeedPlus (USB 3.2 10/20 Gbps)");
            } else if (capType === 0x0D) {
                caps.push("USB-C Billboard");
            } else {
                caps.push("Capability 0x" + _hex2(capType));
            }
        }
        if (i + blen > bytes.length) {
            break;
        }
        i += blen;
    }

    const header = "BOS (" + numCaps + (numCaps === 1 ? " capability)" : " capabilities)");
    return caps.length > 0 ? (header + ": " + caps.join(" · ")) : header;
}

function formatRawSysfsValue(key, value) {
    const str = String(value === undefined || value === null ? "" : value);
    if (!isBinarySysfsAttribute(key, str)) {
        return str.replace(/\r?\n/g, " ");
    }
    const bytes = _stringToBytes(str);
    const k = String(key || "").toLowerCase();
    const decoded = k === "descriptors"
        ? decodeUsbDescriptors(bytes)
        : (k === "bos_descriptors" ? decodeBosDescriptors(bytes) : "");
    if (decoded.length > 0) {
        return decoded;
    }
    const limit = 24;
    const hexParts = bytes.slice(0, limit).map(_hex2);
    return "<binary, " + bytes.length + " bytes> " + hexParts.join(" ") + (bytes.length > limit ? " …" : "");
}
