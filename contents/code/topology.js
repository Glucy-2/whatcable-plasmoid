.pragma library

function _compareDevpath(a, b) {
    const pa = String(a || "").split(".");
    const pb = String(b || "").split(".");
    const len = Math.max(pa.length, pb.length);
    for (let i = 0; i < len; ++i) {
        const sa = i < pa.length ? pa[i] : "";
        const sb = i < pb.length ? pb[i] : "";
        const na = sa ? parseInt(sa, 10) : -1;
        const nb = sb ? parseInt(sb, 10) : -1;
        if (!isNaN(na) && !isNaN(nb) && na !== nb) {
            return na - nb;
        }
        if (sa !== sb) {
            return sa < sb ? -1 : 1;
        }
    }
    return 0;
}

function buildUsbTree(entries, formatSpeedFn) {
    if (!entries || entries.length === 0) {
        return { rows: [], rootHubEntries: {} };
    }

    const orderedRows = [];
    const rootHubEntries = {};
    const usbNodes = [];
    const nodeById = {};
    const busOrder = [];
    const busStats = {};

    for (let i = 0; i < entries.length; ++i) {
        const entry = entries[i].entry;
        const row = entries[i].row;
        const usb = entry.usb;
        const bus = usb && typeof usb.bus === "number" ? usb.bus : 0;

        if (!usb || bus <= 0) {
            row.treeDepth = 0;
            row.treeGuides = "";
            row.treePortTag = "";
            orderedRows.push(row);
            continue;
        }

        const devpath = String((usb.raw && usb.raw.devpath) || usb.devpath || "").trim();
        const validPath = devpath.length > 0 && devpath !== "0";
        const nodeId = validPath ? (bus + ":" + devpath) : "";

        if (!(bus in busStats)) {
            busOrder.push(bus);
            busStats[bus] = { hubs: 0, devices: 0, maxSpeed: 0, roots: [] };
        }
        if (entry.isHub) {
            busStats[bus].hubs += 1;
        } else {
            busStats[bus].devices += 1;
        }
        if (typeof usb.speed === "number" && usb.speed > busStats[bus].maxSpeed) {
            busStats[bus].maxSpeed = usb.speed;
        }

        const node = {
            row: row,
            bus: bus,
            devpath: devpath,
            nodeId: nodeId,
            portTag: validPath ? (bus + "-" + devpath) : ("Bus " + bus),
            children: []
        };
        usbNodes.push(node);
        if (nodeId && !(nodeId in nodeById)) {
            nodeById[nodeId] = node;
        }
    }

    for (let i = 0; i < usbNodes.length; ++i) {
        const node = usbNodes[i];
        let attached = false;
        let prefix = node.devpath;
        while (node.nodeId && prefix.indexOf(".") !== -1) {
            prefix = prefix.slice(0, prefix.lastIndexOf("."));
            const parent = nodeById[node.bus + ":" + prefix];
            if (parent && parent !== node) {
                parent.children.push(node);
                attached = true;
                break;
            }
        }
        if (!attached) {
            busStats[node.bus].roots.push(node);
        }
    }

    function visitNode(node, ancestorPrefix, isLast) {
        const guides = ancestorPrefix + (isLast ? "L" : "T");
        node.row.treeDepth = guides.length;
        node.row.treeGuides = guides;
        node.row.treePortTag = node.portTag;
        orderedRows.push(node.row);
        if (node.children.length > 1) {
            node.children.sort((a, b) => _compareDevpath(a.devpath, b.devpath));
        }
        const nextPrefix = ancestorPrefix + (isLast ? " " : "|");
        for (let c = 0; c < node.children.length; ++c) {
            visitNode(node.children[c], nextPrefix, c === node.children.length - 1);
        }
    }

    busOrder.sort((a, b) => a - b);
    for (let b = 0; b < busOrder.length; ++b) {
        const bus = busOrder[b];
        const st = busStats[bus];
        const summaryParts = [];
        if (st.hubs > 0) summaryParts.push(st.hubs + (st.hubs === 1 ? " hub" : " hubs"));
        if (st.devices > 0) summaryParts.push(st.devices + (st.devices === 1 ? " device" : " devices"));

        const key = "roothub:bus-" + bus;
        const headline = "USB Bus " + bus + " · Root Hub";
        const subtitle = summaryParts.join(" · ");
        const speedBadge = formatSpeedFn(st.maxSpeed);

        rootHubEntries[key] = {
            deviceKey: key,
            category: "roothub",
            headline: headline,
            subtitle: subtitle,
            iconName: "network-wired",
            connected: true,
            isHub: true,
            isRootHub: true,
            isCharging: false,
            hasWarning: false,
            negotiatedWatts: -1,
            cableMaxWatts: 0,
            speedBadge: speedBadge,
            powerBadge: "",
            speedFallbackNote: "",
            rolePills: [],
            usbSpecRows: [],
            rawEntries: [],
            typec: null,
            usb: null,
            cable: null,
            powerDelivery: null,
            charging: null,
            raw: {}
        };

        orderedRows.push({
            deviceKey: key,
            entryRev: 0,
            category: "roothub",
            headline: headline,
            hasWarning: false,
            justChanged: false,
            treeDepth: 0,
            treeGuides: "",
            treePortTag: "usb" + bus,
            speedBadge: speedBadge,
            powerBadge: ""
        });

        if (st.roots.length > 1) {
            st.roots.sort((a, b) => _compareDevpath(a.devpath, b.devpath));
        }
        for (let r = 0; r < st.roots.length; ++r) {
            visitNode(st.roots[r], "", r === st.roots.length - 1);
        }
    }

    return { rows: orderedRows, rootHubEntries: rootHubEntries };
}
