import std;
import cloud_crd from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
import net;
fn version(name: const u8[:], served: bool, storage: bool, schema: bool) -> u8[>..] {
    return str("{\"name\":\"", name, "\",\"served\":", if served { "true" } else { "false" }, ",\"storage\":", if storage { "true" } else { "false" }, ",\"schema\":{\"openAPIV3Schema\":{\"type\":\"", if schema { "object" } else { "array" }, "\"}}}");
}
fn definition(versions: const u8[:], mode: i64, suffix: const u8[:]) -> u8[>..] {
    return str("{\"apiVersion\":\"apiextensions.k8s.io/v1\",\"kind\":\"CustomResourceDefinition\",\"metadata\":{\"name\":\"", if mode == 1 { "bad" } else { "addons.k3s.cattle.io" }, "\"", suffix, "},\"spec\":{\"group\":\"k3s.cattle.io\",\"names\":{\"plural\":\"addons\",\"kind\":\"Addon\"},\"scope\":\"", if mode == 2 { "Node" } else if mode == 3 { "Cluster" } else { "Namespaced" }, "\",\"versions\":[", versions, "]}}");
}
fn main() {
    var k = 0;
    for mask in 16 { for mode in 4 { for bad in 4 {
        let first = version("v1", mask % 2 == 1, (mask & 4) != 0, bad != 1);
        let second = version(if bad == 2 { "v1" } else { "v2" }, (mask & 2) != 0, (mask & 8) != 0, bad != 3);
        let d = definition(str(first, ",", second), mode, ""); var result = cloud_crd::Definition { name: "keep", served: 9, .. };
        let rc = cloud_crd::read_definition(d, result);
        let valid = (mode == 0 || mode == 3) && bad == 0 && mask >= 5 && mask <= 11 && mask != 8;
        let ok = if valid { result.name[..] == "addons.k3s.cattle.io" && result.served == (if mask % 4 == 3 { 2 } else { 1 }) && result.storage[..] == (if mask < 8 { "v1" } else { "v2" }) && result.scope[..] == (if mode == 3 { "Cluster" } else { "Namespaced" }) && !result.established } else { result.name[..] == "keep" && result.served == 9 && rc == (if mode == 1 || mode == 2 { -4 } else { -5 }) };
        law(k, valid, rc == 0, ok); k += 1;
    } } }
    let l = net::listen_tcp("127.0.0.1", 0); assert(l > 0); defer net::close(l);
    let v = version("v1", true, true, true); let desired = definition(v, 0, "");
    for status in [201, 200, 202, 403, 409, 500] { for mode in 5 {
        let fd = net::connect_tcp("127.0.0.1", net::local_port(l), 1000); assert(fd > 0);
        let peer = net::accept(l, 1000); assert(peer > 0); defer net::close(peer);
        let doc = definition(v, if mode == 2 { 3 } else { 0 }, if mode == 1 { "" } else { ",\"uid\":\"x\",\"resourceVersion\":\"1\"" });
        var reply = str(doc[..doc.len - 1]);
        if mode >= 3 { reply.append(str(",\"status\":{\"conditions\":[{\"type\":\"", if mode == 3 { "Established" } else { "Terminating" }, "\",\"status\":\"True\"}]}")); }
        reply.push(125);
        assert(net::write_all(peer, str("HTTP/1.1 ", status, " Reply\r\nContent-Length: ", reply.len, "\r\n\r\n", reply)));
        var result = cloud_crd::Definition { name: "before", .. }; var changed = false;
        let rc = cloud_crd::reconcile(fd, "loopback", desired, "", 1000, result, changed);
        let want = (status == 200 || status == 201) && (mode == 0 || mode == 3);
        let expect = if status >= 400 { status } else if status == 202 { -6 } else if mode == 4 { -7 } else if want { 0 } else { -6 };
        let post = if want { result.uid[..] == "x" && result.established == (mode == 3) } else { result.name[..] == "before" && result.uid.len == 0 };
        law(k, want, rc == 0, post && rc == expect && changed == want); k += 1;
    } }
}
