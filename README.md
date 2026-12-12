# k-cloud-crd

K0986 · 自定义资源模型 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

解析 v1 CRD JSON 的名称、组、作用域、版本、对象型根模式与注册条件。要求 1 至 64 个唯一版本、一个存储版本且至少一个可服务版本。调用方提供已确认的缺失状态或新鲜快照、已连接套接字，按所声明的 spec 字段比较并创建或带 resourceVersion 合并更新。版本数组整体替换，声明外的对象字段不参与差异比较。成功写入与 Established 状态分别报告。未做完整 OpenAPI 校验、版本迁移、TLS、认证、冲突重试或真实集群注册。

## 使用与验证

在消费项目运行 `k add kense-labs/k-cloud-crd` 和 `k lock`，然后在源码中使用 `import cloud_crd;`。

[实现](cloud_crd.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

两个版本的 16 种开关、四种名称及作用域组合、四种模式或版本冲突，再用 TCP 回环核对六种 HTTP 状态与五种响应体。端到端覆盖无变更、服务拒绝、超时、更新、身份变化、旧版本和关闭连接。未覆盖任意嵌套、并发写入、所有服务端默认值与网络分片。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
