import std;
import cloud_crd from "..";
import net;
fn doc(rv: const u8[:], uid: const u8[:], version: const u8[:], condition: const u8[:]) -> u8[>..] {
    var meta = str(""); if rv.len > 0 { meta.append(str(",\"uid\":\"", uid, "\",\"resourceVersion\":\"", rv, "\"")); }
    var status = str(""); if condition.len > 0 { status.append(str(",\"status\":{\"conditions\":[{\"type\":\"", condition, "\",\"status\":\"", if condition == "NamesAccepted" { "False" } else { "True" }, "\"}]}")); }
    return str("{\"apiVersion\":\"apiextensions.k8s.io/v1\",\"kind\":\"CustomResourceDefinition\",\"metadata\":{\"name\":\"helmcharts.helm.cattle.io\"", meta, "},\"spec\":{\"group\":\"helm.cattle.io\",\"names\":{\"plural\":\"helmcharts\",\"kind\":\"HelmChart\"},\"scope\":\"Namespaced\",\"versions\":[{\"name\":\"", version, "\",\"served\":true,\"storage\":true,\"schema\":{\"openAPIV3Schema\":{\"type\":\"object\"}}}]}", status, "}");
}
fn exercise(l: i64, mode: i64) {
    let fd = net::connect_tcp("127.0.0.1", net::local_port(l), 1000); assert(fd > 0);
    let peer = net::accept(l, 1000); assert(peer > 0 && net::set_timeout(peer, 1000, 1000)); defer net::close(peer);
    let current = if mode == 0 { str("") } else { doc("7", "old", "v1", "Established") };
    let desired = doc("", "", if mode < 2 { "v1" } else { "v2" }, "");
    let code = if mode == 0 { 201 } else if mode == 3 { 409 } else if mode == 4 { 403 } else { 200 };
    let reply = doc(if mode == 6 { "7" } else { "8" }, if mode == 7 { "other" } else { "old" }, if mode == 0 || mode == 8 { "v1" } else { "v2" }, if mode == 0 { "" } else if mode == 9 { "NamesAccepted" } else { "Established" });
    if mode != 1 && mode != 5 { assert(net::write_all(peer, str("HTTP/1.1 ", code, " Reply\r\nContent-Length: ", reply.len, "\r\n\r\n", reply))); }
    var state = cloud_crd::Definition { version: "keep", .. }; var changed = false;
    let rc = cloud_crd::reconcile(fd, "localhost", desired, current, if mode == 5 { 20 as i32 } else { 1000 as i32 }, state, changed);
    let expected = [0, 0, 0, 409, 403, -3, -6, -6, -6, -7];
    assert(rc == expected[mode] && changed == (mode == 0 || mode == 2));
    if rc != 0 { assert(state.version[..] == "keep" && state.name.len == 0); }
    else { assert(state.established == (mode != 0) && state.version[..] == (if mode == 1 { "7" } else { "8" }) && state.storage[..] == (if mode == 2 { "v2" } else { "v1" })); }
    var req = str(""); loop { let n = net::read(peer, req, 1024); assert(n >= 0); if n == 0 { break; } }
    if mode == 1 { assert(req.len == 0); }
    else if mode == 0 { assert(starts_with(req, "POST /apis/apiextensions.k8s.io/v1/customresourcedefinitions HTTP/1.1") && ends_with(req, desired)); }
    else { assert(starts_with(req, "PATCH /apis/apiextensions.k8s.io/v1/customresourcedefinitions/helmcharts.helm.cattle.io HTTP/1.1") && find(req, "\"resourceVersion\":\"7\"") >= 0 && find(req, "\"name\":\"v2\"") >= 0); }
}
fn main() {
    let l = net::listen_tcp("127.0.0.1", 0); assert(l > 0); defer net::close(l);
    for i in 10 { exercise(l, i); }
    var out = cloud_crd::Definition { .. }; let good = doc("1", "uid", "v1", "Established");
    assert(cloud_crd::read_definition(good, out) == 0 && out.established);
    assert(cloud_crd::read_definition(str("{\"kind\":null,", good[1..]), out) == -4 && out.established);
    assert(cloud_crd::crd_diagnostic(409) == "conflict, refresh snapshot"); print("E2E OK");
}
