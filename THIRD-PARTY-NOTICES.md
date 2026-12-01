# Third-party notices

What the `apip-plugins` bundle installs into APIP images, and under which licenses. This list covers `apip-plugins` `1.0.1`, the version in the [README](README.md#plugins-in-the-set). A PR that changes the set updates this file too.

This repo itself is Apache-2.0 ([LICENSE](LICENSE)), copyright 2026 VeeCode.

## Installed by the bundle

| Component | Version | License | Copyright | Source |
| --- | --- | --- | --- | --- |
| `apip-plugin-mtls` (`apip-mtls-auth`, `apip-mtls-acl`) | `1.0.0.3-1` | Apache-2.0 | 2023 Björn Beskow, Callista Enterprise AB; 2024-2026 VeeCode | [repo](https://github.com/veecode-gateway/apip-plugin-mtls/tree/v1.0.0.3), [NOTICE](https://github.com/veecode-gateway/apip-plugin-mtls/blob/v1.0.0.3/NOTICE) |
| `apip-plugin-oidc` (`apip-oidc`, `apip-oidc-acl`) | `1.4.0.7-1` | Apache-2.0 | 2017-2024 Nokia, Revomatico and the kong-oidc contributors; 2022 Pravin Rahangdale; 2026 VeeCode | [repo](https://github.com/veecode-gateway/apip-plugin-oidc/tree/v1.4.0.7), [NOTICE](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.7/NOTICE) |
| `lua-resty-openidc` (library, for `apip-plugin-oidc`) | `1.8.0-1` | Apache-2.0 | 2017-2023 ZmartZone Holding B.V.; 2015-2017 Ping Identity Corporation | [repo](https://github.com/zmartzone/lua-resty-openidc/tree/v1.8.0), [LICENSE](https://github.com/zmartzone/lua-resty-openidc/blob/v1.8.0/LICENSE.txt) |

The plugin forks come from these upstreams, all Apache-2.0:

- `apip-plugin-mtls`: [callistaenterprise/kong-plugin-mtls-auth](https://github.com/callistaenterprise/kong-plugin-mtls-auth) @ `7007140b50ee` and [callistaenterprise/kong-plugin-mtls-acl](https://github.com/callistaenterprise/kong-plugin-mtls-acl) @ `c2ce6a13bf48`.
- `apip-plugin-oidc`: [revomatico/kong-oidc](https://github.com/revomatico/kong-oidc) @ `1b67d1ac1860` (from [nokia/kong-oidc](https://github.com/nokia/kong-oidc)) and [pravin-raha/kong-plugin-oidc-acl](https://github.com/pravin-raha/kong-plugin-oidc-acl) @ `115a8681b6b1`.

## Pinned, but installed by Kong

`apip-plugin-oidc` pins `lua-resty-jwt == 0.2.3-0`, the version Kong already ships, so the bundle installs nothing for it ([ROADMAP](ROADMAP.md#lua-resty-jwt)). Its notices are Kong's to carry:

| Component | Version | License | Copyright | Source |
| --- | --- | --- | --- | --- |
| `lua-resty-jwt` | `0.2.3-0` | Apache-2.0, with a NOTICE file | 2015-2019 lua-resty-jwt contributors | [repo](https://github.com/cdbattags/lua-resty-jwt/tree/v0.2.3), [NOTICE](https://github.com/cdbattags/lua-resty-jwt/blob/v0.2.3/NOTICE) |
| `lua-resty-hmac` (vendored in `lua-resty-jwt`) | `5f60e1a28b9f` | BSD-2-Clause (in its README; no license file) | 2012-2023 Thought Foundry Inc. | [repo](https://github.com/jkeys089/lua-resty-hmac/tree/5f60e1a28b9fdd7939f0e1738171f0ca5fe22978) |
