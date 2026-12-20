# k-cloud-crd

K0986 · 自定义资源模型 · **v0.2.0** · K `>=0.8.5` · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

解析 v1 CRD JSON 的名称、组、作用域、版本、对象型根模式与注册条件。要求 1 至 64 个唯一版本、一个存储版本且至少一个可服务版本。调用方提供已确认的缺失状态或新鲜快照、已连接套接字，按所声明的 spec 字段比较并创建或带 resourceVersion 合并更新。版本数组整体替换，声明外的对象字段不参与差异比较。成功写入与 Established 状态分别报告。未做完整 OpenAPI 校验、版本迁移、TLS、认证、冲突重试或真实集群注册。

## 架构与安装

根门面 [`cloud_crd.k`](cloud_crd.k) 暴露公开类型与 API，核心实现隔离在 [`internal/`](internal/) 目录。

在消费项目运行以下命令安装并锁定兼容版本，随后在源码中 `import cloud_crd;`：

```sh
k add kense-labs/k-cloud-crd --version "^0.2.0"
k lock
k audit
```

## 本地验证与版本演进

[实现](cloud_crd.k) · [端到端测试](tests/e2e.k) · [形式化验证与反例](verification/README.md) · [变更日志](CHANGELOG.md)

```sh
k task ci
# 或分步执行：
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
k publish --dry-run
```

验证域：两个版本的 16 种开关、四种名称及作用域组合、四种模式或版本冲突，再用 TCP 回环核对六种 HTTP 状态与五种响应体。端到端覆盖无变更、服务拒绝、超时、更新、身份变化、旧版本和关闭连接。未覆盖任意嵌套、并发写入、所有服务端默认值与网络分片。

[设计](DESIGN.md)、[接口草案](API.md)与[验收规划](ACCEPTANCE.md)保留立项约定；版本演进遵循 [SemVer 2.0.0](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。
