# k-cloud-crd

English | [简体中文](README.zh-CN.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE) [![K >= 0.8.5](https://img.shields.io/badge/K-%3E%3D0.8.5-0f766e.svg)](https://github.com/kense-labs/klang) [![Version](https://img.shields.io/badge/version-v0.2.1-1d4ed8.svg)](CHANGELOG.md) [![E2E Coverage](https://img.shields.io/badge/E2E%20Coverage-100.00%25-16a34a.svg)](tests/e2e.k) [![TLC Verified](https://img.shields.io/badge/TLC%201.7.4-PASS%20x2-16a34a.svg)](verification/README.md)

**K0986** · Pure-K **自定义资源模型** library (`开发与运维 / 云平台与编排`) for the [Kense K Language Ecosystem](https://github.com/kense-labs/kense/tree/main/ecosystem).

## Overview

解析 v1 CRD JSON 的名称、组、作用域、版本、对象型根模式与注册条件。要求 1 至 64 个唯一版本、一个存储版本且至少一个可服务版本。调用方提供已确认的缺失状态或新鲜快照、已连接套接字，按所声明的 spec 字段比较并创建或带 resourceVersion 合并更新。版本数组整体替换，声明外的对象字段不参与差异比较。成功写入与 Established 状态分别报告。未做完整 OpenAPI 校验、版本迁移、TLS、认证、冲突重试或真实集群注册。

## Architecture

- **Public Facade**: [`cloud_crd.k`](cloud_crd.k) (`namespace cloud_crd;`) exposes stable domain types, diagnostics, and primary APIs.
- **Isolated Internals**: [`internal/`](internal/) (`crd_http.k, crd_val.k`) encapsulates core algorithms and invariants in package-scoped namespaces for collision-free multi-package imports.
- **Zero Native/FFI Dependencies**: 100% pure K (`>=0.8.5`), offline-lockable via `k.kcl` + `k.lock`.

## Installation & Usage

Install via the K package manager (`k >= 0.8.5`) with SemVer range resolution:

```sh
k add kense-labs/k-cloud-crd --version "^0.2.1"
k lock
k audit
```

Import the root module in your K source file:

```k
import cloud_crd;
```

See [`tests/e2e.k`](tests/e2e.k) for complete runnable end-to-end examples covering normal flows, error diagnostics, and isolated replay.

## Verification & Quality Gates

| Gate | Status | Evidence |
| --- | --- | --- |
| Pure-K Purity | **PASS** (zero FFI / foreign code) | [`cloud_crd.k`](cloud_crd.k) |
| End-to-End Tests | **PASS** (**100.00%** `.k` line coverage via `clang --coverage` + `llvm-cov`) | [`tests/e2e.k`](tests/e2e.k) |
| Formal Verification | **PASS x2** (286 bounded observations, TLC 1.7.4 `Prefix` & `Full`, `able-to-fail`, `escape-hatches: 0`) | [`verification/README.md`](verification/README.md) |
| Mutation Testing | **KILLED** (single-site source mutant caught with recorded counterexample) | [`verification/contract.json`](verification/contract.json) |
| Package & SemVer | **PASS** (`k lock`, `k audit`, `k build`, `k publish --dry-run`, consumer install verified) | [`k.kcl`](k.kcl) · [`CHANGELOG.md`](CHANGELOG.md) |

Run all checks locally:

```sh
k task ci
```

Verification domain: 两个版本的 16 种开关、四种名称及作用域组合、四种模式或版本冲突，再用 TCP 回环核对六种 HTTP 状态与五种响应体。端到端覆盖无变更、服务拒绝、超时、更新、身份变化、旧版本和关闭连接。未覆盖任意嵌套、并发写入、所有服务端默认值与网络分片。

## Versioning & Documentation

This package follows [SemVer 2.0.0](https://semver.org/) and the [K Ecosystem Versioning Policy](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md).

- [CHANGELOG](CHANGELOG.md) · [Architecture & Design](DESIGN.md) · [API Specification](API.md) · [Acceptance Criteria](ACCEPTANCE.md)

## License

Licensed under the [MIT License](LICENSE).
