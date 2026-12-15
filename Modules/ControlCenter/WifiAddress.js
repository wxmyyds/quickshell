// Validate both families before handing a complete change set to NetworkManager.
function validIp(value, v6) {
    if (!v6) {
        const parts = value.split(".");
        return parts.length === 4 && parts.every(p => /^(0|[1-9][0-9]{0,2})$/.test(p) && Number(p) <= 255);
    }
    let input = value;
    if (input.includes(".")) {
        const colon = input.lastIndexOf(":");
        if (colon < 0 || !validIp(input.slice(colon + 1), false)) return false;
        input = input.slice(0, colon + 1) + "0:0";
    }
    const halves = input.split("::");
    if (halves.length > 2 || !input.length) return false;
    const groups = halves.map(h => h ? h.split(":") : []).reduce((a,b) => a.concat(b), []);
    return (halves.length === 2 ? groups.length < 8 : groups.length === 8)
        && groups.every(p => /^[0-9a-f]{1,4}$/i.test(p));
}

function entries(text) {
    return text.trim().split(/[\s,]+/).filter(Boolean);
}

function validAddresses(text, v6) {
    return entries(text).every(item => {
        const parts = item.split("/");
        return parts.length === 2 && validIp(parts[0], v6) && /^\d{1,3}$/.test(parts[1]) && Number(parts[1]) <= (v6 ? 128 : 32);
    });
}
