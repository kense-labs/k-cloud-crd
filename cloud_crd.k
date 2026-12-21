namespace cloud_crd;
import std;
import net;
import .internal.crd_val;
import .internal.crd_http;
struct Definition {
    name: u8[..253] = "", kind: u8[..63] = "", scope: u8[..16] = "", storage: u8[..63] = "", served: i64 = 0,
    uid:  u8[..128] = "", version: u8[..255] = "", established: bool = false,
}
inline fn crd_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; } if rc == 409 { return "conflict, refresh snapshot"; } if rc > 0 { return "service refused"; }
    if rc == -3 { return "timeout, refetch before retry"; } if rc == -4 { return "invalid declaration"; }
    if rc == -5 { return "invalid versions or schema"; } if rc == -6 { return "snapshot or reply mismatch"; }
    if rc == -7 { return "names rejected or terminating"; } return "transport or size error";
}
fn label(s: const u8[:]) -> bool {
    let n = s.len;
    if n == 0 || n > 63 || s[0] == 45 || s[n - 1] == 45 { return false; }
    for c in s { if !(c >= 97 && c <= 122) && !(c >= 48 && c <= 57) && c != 45 { return false; } } return true;
}
fn decode(p: crd_val::Pool&, text: const u8[:]) -> i64 {
    if text.len == 0 || text.len > 1048576 { return -1; }
    var level = 0; var quoted = false; var escape = false;
    for c in text {
        if c == 0 { return -1; }
        if quoted { if escape { escape = false; } else if c == 92 { escape = true; } else if c == 34 { quoted = false; } else if c < 32 { return -1; } }
        else if c == 34 { quoted = true; } else if c == 123 || c == 91 { level += 1; if level > 64 { return -1; } }
        else if c == 125 || c == 93 { level -= 1; if level < 0 { return -1; } }
    }
    if level != 0 || quoted { return -1; }
    let root, err = crd_val::parse_json(p, text); return root;
}
fn inspect(p: const crd_val::Pool&, root: i64, out: Definition&) -> i64 {
    if root < 0 || crd_val::obj_get_str(p, root, "apiVersion") != "apiextensions.k8s.io/v1" || crd_val::obj_get_str(p, root, "kind") != "CustomResourceDefinition" { return -4; }
    let meta = crd_val::obj_get(p, root, "metadata"); let spec = crd_val::obj_get(p, root, "spec");
    let name = crd_val::obj_get_str(p, meta, "name"); let group = crd_val::obj_get_str(p, spec, "group");
    let names = crd_val::obj_get(p, spec, "names"); let plural = crd_val::obj_get_str(p, names, "plural");
    let kind = crd_val::obj_get_str(p, names, "kind"); let scope = crd_val::obj_get_str(p, spec, "scope");
    if name.len > 253 || !label(plural) || name.len != plural.len + 1 + group.len || name[0..plural.len] != plural || name[plural.len] != 46 || name[plural.len + 1..] != group || !contains(group, 46) || ends_with(group, ".") || crd_val::obj_has(p, meta, "namespace") { return -4; }
    for part in split(group, 46) { if !label(part) { return -4; } }
    if kind.len == 0 || kind.len > 63 || !ascii::is_alpha(kind[0]) || (scope != "Namespaced" && scope != "Cluster") { return -4; }
    for c in kind { if !ascii::is_alnum(c) { return -4; } }
    let versions = crd_val::obj_get(p, spec, "versions"); let count = crd_val::arr_len(p, versions);
    if count < 1 || count > 64 { return -5; }
    var storage = str(""); var served = 0;
    for i in count {
        let v = crd_val::arr_get(p, versions, i); let id = crd_val::obj_get_str(p, v, "name");
        if !label(id) { return -5; }
        for j in i { if crd_val::obj_get_str(p, crd_val::arr_get(p, versions, j), "name") == id { return -5; } }
        let a = crd_val::obj_get(p, v, "served"); let b = crd_val::obj_get(p, v, "storage");
        if a < 0 || b < 0 || p.vals[a].kind != crd_val::KIND_BOOL || p.vals[b].kind != crd_val::KIND_BOOL { return -5; }
        if p.vals[a].bval { served += 1; }
        if p.vals[b].bval { if storage.len > 0 { return -5; } storage.append(id); }
        let schema = crd_val::obj_get(p, crd_val::obj_get(p, v, "schema"), "openAPIV3Schema");
        if crd_val::obj_get_str(p, schema, "type") != "object" { return -5; }
    }
    if storage.len == 0 || served == 0 { return -5; }
    let uid = crd_val::obj_get_str(p, meta, "uid"); let rv = crd_val::obj_get_str(p, meta, "resourceVersion");
    if uid.len > 128 || rv.len > 255 || contains(uid, 0) || contains(rv, 0) { return -6; }
    if crd_val::obj_get_str(p, meta, "deletionTimestamp").len > 0 { return -7; }
    let status = crd_val::obj_get(p, root, "status"); let conditions = crd_val::obj_get(p, status, "conditions");
    var ready = false; var seen = false;
    let n = crd_val::arr_len(p, conditions); if n > 64 { return -6; }
    for i in n {
        let cond = crd_val::arr_get(p, conditions, i); let t = crd_val::obj_get_str(p, cond, "type"); let flag = crd_val::obj_get_str(p, cond, "status");
        if (t == "NamesAccepted" && flag == "False") || (t == "Terminating" && flag == "True") { return -7; }
        if t == "Established" { if seen { return -6; } seen = true; ready = flag == "True"; }
    }
    out = Definition { name, kind, scope, storage, served, uid, rv, ready }; return 0;
}
fn read_definition(text: const u8[:], out: Definition&) -> i64 {
    var p = crd_val::Pool { .. }; let root = decode(p, text); return inspect(p, root, out);
}
// Caller supplies a fresh GET snapshot, or empty bytes after a confirmed 404.
// Consume the connected socket even on validation failure or a no-op.
fn reconcile(fd: i64, host: const u8[:], desired: const u8[:], current: const u8[:], ms: i32, out: Definition&, changed: bool&) -> i64 {
    if fd <= 0 { return -1; }
    var sent = false; defer { if !sent { net::close(fd); } }
    if host.len == 0 || ms <= 0 { return -1; }
    var p = crd_val::Pool { .. }; let root = decode(p, desired); var goal = Definition { .. };
    let rc = inspect(p, root, goal); if rc != 0 { return rc; }
    if goal.uid.len != 0 || goal.version.len != 0 || crd_val::obj_has(p, root, "status") { return -4; }
    let spec = crd_val::obj_get(p, root, "spec");
    var path = str("/apis/apiextensions.k8s.io/v1/customresourcedefinitions"); var body = str("");
    let create = current.len == 0; var old = Definition { .. };
    if create { body.append(desired); }
    else {
        let before = decode(p, current); let valid = inspect(p, before, old); if valid != 0 { return valid; }
        if old.name[..] != goal.name[..] || old.uid.len == 0 || old.version.len == 0 || old.scope[..] != goal.scope[..] || old.kind[..] != goal.kind[..] { return -6; }
        if crd_val::included(p, spec, crd_val::obj_get(p, before, "spec")) { out = old; changed = false; return 0; }
        path.append("/"); path.append(goal.name);
        let meta = crd_val::new_obj(p); crd_val::obj_set_str(p, meta, "resourceVersion", old.version);
        let patch = crd_val::new_obj(p); crd_val::obj_set(p, patch, "metadata", meta); crd_val::obj_set(p, patch, "spec", spec);
        crd_val::to_json(p, patch, body);
        let check = decode(p, body); if !crd_val::included(p, spec, crd_val::obj_get(p, check, "spec")) { return -4; }
    }
    var reply = str(""); sent = true;
    let code = crd_http::send(fd, create, body, host, path, 1048576, ms, reply);
    if code != 200 && code != 201 { return if code > 0 && code < 300 { -6 } else { code }; }
    let after = decode(p, reply); var result = Definition { .. };
    let accepted = inspect(p, after, result); if accepted == -7 { return -7; }
    if accepted != 0 || result.name[..] != goal.name[..] || result.uid.len == 0 || result.version.len == 0 { return -6; }
    if !create && (old.uid[..] != result.uid[..] || result.version[..] == old.version[..]) { return -6; }
    if !crd_val::included(p, spec, crd_val::obj_get(p, after, "spec")) { return -6; }
    out = result; changed = true; return 0;
}
