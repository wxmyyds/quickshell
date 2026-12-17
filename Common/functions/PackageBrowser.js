.pragma library

function sorted(rows, by) {
    return rows.slice().sort((a, b) => {
        if (by === "name") {
            if (!!a.name !== !!b.name) return a.name ? -1 : 1;
            const order = a.name.localeCompare(b.name);
            if (order) return order;
        } else if (by === "time" && b.installedAt !== a.installedAt) {
            return b.installedAt - a.installedAt;
        }
        return a.packageName.localeCompare(b.packageName);
    });
}

function filter(rows, includeDependencies, text) {
    const query = text.trim().toLowerCase();
    return rows.filter(row => (includeDependencies || !row.isDependency)
        && (!query || row.name.toLowerCase().includes(query) || row.packageName.includes(query)));
}

function children(deps, path) {
    return deps.map(dep => ({requirement: dep.requirement, packageName: dep.packageName,
        cycle: path.includes(dep.packageName), path, open: false}));
}

// Only the visible branches are materialized. Keep siblings independent in a diamond graph.
function toggle(rows, index, deps) {
    const node = rows[index];
    if (!node.packageName || node.cycle) return rows;
    const next = Object.assign({}, node, {open: !node.open});
    let end = index + 1;
    while (end < rows.length && rows[end].path.length > node.path.length) ++end;
    const nested = next.open ? children(deps, node.path.concat(node.packageName)) : [];
    return rows.slice(0, index).concat(next, nested, rows.slice(end));
}
